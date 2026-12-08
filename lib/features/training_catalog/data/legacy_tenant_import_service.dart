import 'dart:convert';
import 'dart:io' show GZipCodec;

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../data/local/app_database.dart';
import '../../../domain/phone_validation_service.dart';
import '../../../features/branches/domain/branch_constants.dart';

class LegacyTenantImportResult {
  const LegacyTenantImportResult({
    required this.alreadyImported,
    required this.sourceFingerprint,
    required this.counts,
    required this.warnings,
  });

  final bool alreadyImported;
  final String sourceFingerprint;
  final Map<String, int> counts;
  final List<String> warnings;
}

/// Imports a verified tenant export into the existing SQLite database. This is
/// a local, one-time migration: it never appends sync-outbox operations and
/// never connects to Supabase. Source batch IDs make each run idempotent.
class LegacyTenantImportService {
  LegacyTenantImportService(this.db, {Uuid? uuid})
    : _uuid = uuid ?? const Uuid();

  final AppDatabase db;
  final Uuid _uuid;

  Future<LegacyTenantImportResult> importCompressedJson(
    List<int> gzipBytes, {
    required String actorId,
  }) async {
    if (actorId.trim().isEmpty) {
      throw ArgumentError('An import actor is required.');
    }
    final actor =
        await (db.select(db.localStaffAccounts)..where(
              (row) => row.id.equals(actorId) & row.enabled.equals(true),
            ))
            .getSingleOrNull();
    if (actor == null || actor.role != 'owner') {
      throw StateError('An enabled owner account is required for data import.');
    }
    final decoded = jsonDecode(utf8.decode(GZipCodec().decode(gzipBytes)));
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != 'logic-fit-tenant-backup' ||
        decoded['backupType'] != 'tenant' ||
        decoded['version'] != 3) {
      throw const FormatException('Unsupported tenant backup format.');
    }
    final tables = decoded['tables'];
    if (tables is! Map<String, dynamic>) {
      throw const FormatException('Tenant backup has no table data.');
    }
    final expectedHash = (decoded['integrity'] as Map?)?['sha256']?.toString();
    if ((decoded['integrity'] as Map?)?['algorithm'] != 'sha256' ||
        expectedHash == null ||
        sha256.convert(utf8.encode(jsonEncode(tables))).toString() !=
            expectedHash) {
      throw const FormatException('Tenant backup integrity check failed.');
    }

    final tenantId =
        _value(decoded['tenant'] as Map?, 'tenant_id') ??
        _value(decoded['manifest'] as Map?, 'tenantId');
    if (tenantId == null) {
      throw const FormatException('Tenant identifier is missing.');
    }
    final sourceSystem = 'logic-fit-tenant-$tenantId';
    final batchId = _uuid.v5(
      Namespace.url.value,
      'legacy-import:$expectedHash',
    );
    final rows = <String, List<Map<String, dynamic>>>{
      for (final table in [
        'gym_branches',
        'members',
        'memberships',
        'membership_pricing',
        'membership_types',
        'membership_type_prices',
        'gym_membership_branch_access',
        'gym_payments',
        'gym_attendance',
        'membership_freezes',
        'gym_payment_transactions',
        'gym_muscles',
        'gym_foods',
        'gym_exercises',
      ])
        table: _rows(tables[table]),
    };

    _validateSourceBranches(rows, tenantId);
    _validateRelationships(rows);
    final paymentReconciliationMismatches = _countPaymentSummaryMismatches(
      rows,
    );
    final mainBranch = await (db.select(
      db.branches,
    )..where((row) => row.id.equals(BranchBootstrap.mainId))).getSingleOrNull();
    if (mainBranch == null || !mainBranch.isActive) {
      throw StateError('The local MAIN branch is not available.');
    }
    final existingBatch = await (db.select(
      db.legacyImportBatches,
    )..where((row) => row.sourceSystem.equals(sourceSystem))).getSingleOrNull();
    if (existingBatch != null) {
      if (existingBatch.sourceFingerprint == expectedHash) {
        return LegacyTenantImportResult(
          alreadyImported: true,
          sourceFingerprint: expectedHash,
          counts: _decodeCounts(existingBatch.recordCountsJson),
          warnings: const [],
        );
      }
      throw StateError(
        'This tenant already has an import from a different source snapshot.',
      );
    }

    final catalog = await _existingBusinessCatalog();
    final phoneWarnings = await _validatePhoneCollisions(rows['members']!);

    final importedAt = DateTime.now().toUtc();
    final counts = <String, int>{};
    final sourceToTarget = <String, String>{};

    await db.transaction(() async {
      await db
          .into(db.legacyImportBatches)
          .insert(
            LegacyImportBatchesCompanion.insert(
              id: batchId,
              sourceFingerprint: expectedHash,
              sourceSystem: sourceSystem,
              recordCountsJson: '{}',
              actorId: actorId,
              importedAt: importedAt,
            ),
          );

      String targetId(String entityType, Object? sourceId) {
        final raw = sourceId?.toString();
        if (raw == null || raw.isEmpty) {
          throw FormatException('A source $entityType row has no ID.');
        }
        return _uuid.v5(Namespace.url.value, '$sourceSystem:$entityType:$raw');
      }

      Future<void> map(String type, Object? sourceId, String target) async {
        final raw = sourceId!.toString();
        sourceToTarget['$type:$raw'] = target;
        await db
            .into(db.legacyImportMappings)
            .insert(
              LegacyImportMappingsCompanion.insert(
                sourceSystem: sourceSystem,
                entityType: type,
                sourceId: raw,
                targetId: target,
                batchId: batchId,
                importedAt: importedAt,
              ),
            );
      }

      final sourceMuscles = rows['gym_muscles']!;
      for (final row in sourceMuscles) {
        final id = targetId('muscle', row['id']);
        final created = _dateTime(row['created_at']) ?? importedAt;
        await db
            .into(db.trainingMuscles)
            .insert(
              TrainingMusclesCompanion.insert(
                id: id,
                nameAr: _required(row['name_ar'] ?? row['name']),
                nameEn: Value(_string(row['name'])),
                bodyPart: Value(_string(row['body_part'])),
                descriptionAr: Value(
                  _string(row['description_ar'] ?? row['description']),
                ),
                icon: Value(_string(row['icon'])),
                sourceId: Value(row['id'].toString()),
                createdAt: created,
                updatedAt: _dateTime(row['updated_at']) ?? created,
              ),
            );
        await map('muscle', row['id'], id);
      }
      counts['muscles'] = sourceMuscles.length;

      final sourceFoods = rows['gym_foods']!;
      for (final row in sourceFoods) {
        final id = targetId('food', row['id']);
        final created = _dateTime(row['created_at']) ?? importedAt;
        await db
            .into(db.trainingFoods)
            .insert(
              TrainingFoodsCompanion.insert(
                id: id,
                nameAr: _required(row['name_ar'] ?? row['name_en']),
                nameEn: Value(_string(row['name_en'])),
                category: Value(_string(row['category'])),
                servingSize: Value(_number(row['serving_size'])),
                servingUnit: Value(_string(row['serving_unit'])),
                calories: Value(_number(row['calories'])),
                protein: Value(_number(row['protein'])),
                carbs: Value(_number(row['carbs'])),
                fat: Value(_number(row['fat'])),
                fiber: Value(_number(row['fiber'])),
                sugar: Value(_number(row['sugar'])),
                sodium: Value(_number(row['sodium'])),
                sourceId: Value(row['id'].toString()),
                createdAt: created,
                updatedAt: _dateTime(row['updated_at']) ?? created,
              ),
            );
        await map('food', row['id'], id);
      }
      counts['foods'] = sourceFoods.length;

      final sourceExercises = rows['gym_exercises']!;
      var orphanedMuscleLinks = 0;
      for (final row in sourceExercises) {
        final id = targetId('exercise', row['id']);
        final sourceMuscleId = row['target_muscle_id']?.toString();
        var targetMuscleId = sourceMuscleId == null
            ? null
            : sourceToTarget['muscle:$sourceMuscleId'];
        if (sourceMuscleId != null && targetMuscleId == null) {
          orphanedMuscleLinks++;
        }
        final created = _dateTime(row['created_at']) ?? importedAt;
        await db
            .into(db.trainingExercises)
            .insert(
              TrainingExercisesCompanion.insert(
                id: id,
                nameAr: _required(row['name_ar'] ?? row['name']),
                nameEn: Value(_string(row['name'])),
                descriptionAr: Value(_string(row['description_ar'])),
                descriptionEn: Value(_string(row['description'])),
                category: Value(_string(row['category'])),
                difficulty: Value(_string(row['difficulty'])),
                equipment: Value(_string(row['equipment'])),
                movementPattern: Value(_string(row['movement_pattern'])),
                targetMuscleId: Value(targetMuscleId),
                secondaryMusclesJson: Value(
                  _rawJson(row['secondary_muscles_json']),
                ),
                instructionsArJson: Value(
                  _rawJson(row['instructions_ar_json']),
                ),
                instructionsEnJson: Value(_rawJson(row['instructions_json'])),
                tipsArJson: Value(_rawJson(row['tips_ar_json'])),
                tipsEnJson: Value(_rawJson(row['tips_json'])),
                commonMistakesArJson: Value(
                  _rawJson(row['common_mistakes_ar_json']),
                ),
                commonMistakesEnJson: Value(
                  _rawJson(row['common_mistakes_json']),
                ),
                setsRange: Value(_string(row['sets_range'])),
                repsRange: Value(_string(row['reps_range'])),
                restSeconds: Value(_integer(row['rest_seconds'])),
                tempo: Value(_string(row['tempo'])),
                videoUrl: Value(_string(row['video_url'])),
                icon: Value(_string(row['icon'])),
                isHighImpact: Value(_boolean(row['is_high_impact'])),
                sourceId: Value(row['id'].toString()),
                createdAt: created,
                updatedAt: _dateTime(row['updated_at']) ?? created,
              ),
            );
        await map('exercise', row['id'], id);
      }
      counts['exercises'] = sourceExercises.length;
      counts['orphaned_exercise_muscle_links'] = orphanedMuscleLinks;

      final targetPlans = catalog.plans;
      final targetTypes = catalog.types;
      final targetPriceIds = catalog.priceIds;
      final members = rows['members']!;
      final sourceMembers = <String, Map<String, dynamic>>{};
      var nextMemberCode = await _nextMemberCode();
      for (final row in members) {
        final sourceId = row['id'];
        final id = targetId('member', sourceId);
        sourceMembers[sourceId.toString()] = row;
        final code = 'TG-${nextMemberCode.toString().padLeft(6, '0')}';
        nextMemberCode++;
        final phone =
            _string(row['phone']) ?? _string(row['phone_normalized']) ?? '';
        final created =
            _dateTime(row['created_at']) ??
            _dateTime(row['registration_date']) ??
            importedAt;
        await db
            .into(db.members)
            .insert(
              MembersCompanion.insert(
                id: id,
                branchId: const Value(BranchBootstrap.mainId),
                memberCode: code,
                qrToken: Value(_uuid.v4().replaceAll('-', '')),
                name: _required(row['full_name']),
                phone: phone,
                notes: Value(_string(row['notes'])),
                createdAt: created,
              ),
            );
        await map('member', sourceId, id);
      }
      counts['members'] = members.length;

      final memberships = [...rows['memberships']!];
      memberships.sort((a, b) {
        final memberOrder = a['member_id'].toString().compareTo(
          b['member_id'].toString(),
        );
        if (memberOrder != 0) return memberOrder;
        final dateOrder = _dateOnly(
          a['start_date'],
        ).compareTo(_dateOnly(b['start_date']));
        if (dateOrder != 0) return dateOrder;
        return a['id'].toString().compareTo(b['id'].toString());
      });
      final previousByMember = <String, String>{};
      final sourceMemberships = <String, Map<String, dynamic>>{};
      for (final row in memberships) {
        final sourceId = row['id'];
        final sourceMemberId = row['member_id'].toString();
        final memberId = sourceToTarget['member:$sourceMemberId'];
        if (memberId == null) {
          throw FormatException('Membership has an unknown member.');
        }
        final planCode = _normalizedCode(_required(row['membership_plan']));
        final typeCode = _normalizedType(_required(row['membership_type']));
        final planId = targetPlans[planCode];
        final typeId = targetTypes[typeCode];
        if (planId == null || typeId == null) {
          throw FormatException(
            'Unmapped package or duration: $planCode/$typeCode.',
          );
        }
        final targetId = _uuid.v5(
          Namespace.url.value,
          '$sourceSystem:subscription:${sourceId.toString()}',
        );
        sourceToTarget['subscription:${sourceId.toString()}'] = targetId;
        sourceMemberships[sourceId.toString()] = row;
        final payment = _rowBy(
          rows['gym_payments']!,
          'membership_id',
          sourceId.toString(),
        );
        final originalMinor = _moneyMinor(payment?['list_price']);
        final discountMinor = _moneyMinor(payment?['discount_amount'] ?? 0);
        final finalMinor = _moneyMinor(payment?['amount_due']);
        if (originalMinor - discountMinor != finalMinor) {
          throw FormatException(
            'A subscription price snapshot is inconsistent.',
          );
        }
        final duration = _durationFor(typeCode, rows['membership_types']!);
        final exactPriceId = targetPriceIds['$planId:$typeId:$originalMinor'];
        final start = _dateOnly(row['start_date']);
        final end = _dateOnly(row['end_date']);
        final cancelledAt = _dateTime(row['cancelled_at']);
        await db
            .into(db.subscriptions)
            .insert(
              SubscriptionsCompanion.insert(
                id: targetId,
                branchId: const Value(BranchBootstrap.mainId),
                memberId: memberId,
                planId: planId,
                previousSubscriptionId: Value(previousByMember[sourceMemberId]),
                planNameSnapshot: catalog.planNames[planCode] ?? planCode,
                planCodeSnapshot: planCode,
                planPriceId: Value(exactPriceId),
                membershipTypeId: Value(typeId),
                membershipTypeNameSnapshot: Value(
                  catalog.typeNames[typeCode] ?? typeCode,
                ),
                membershipTypeCodeSnapshot: Value(typeCode),
                durationUnitSnapshot: Value(duration.$1),
                durationValueSnapshot: Value(duration.$2),
                startDate: start,
                endDateInclusive: end,
                originalPriceMinor: originalMinor,
                discountType: Value(discountMinor > 0 ? 'fixed' : null),
                discountValue: Value(discountMinor),
                finalPriceMinor: finalMinor,
                status: Value(cancelledAt == null ? 'active' : 'cancelled'),
                cancelledEffectiveAt: Value(cancelledAt),
                cancellationReason: Value(_string(row['cancellation_reason'])),
                createdAt: _dateTime(row['created_at']) ?? importedAt,
              ),
            );
        await map('subscription', sourceId, targetId);
        previousByMember[sourceMemberId] = targetId;
      }
      counts['subscriptions'] = memberships.length;

      var paymentCount = 0;
      var paymentTotalMinor = 0;
      final payments = rows['gym_payments']!;
      for (final row in payments) {
        final subscriptionId =
            sourceToTarget['subscription:${row['membership_id']}'];
        if (subscriptionId == null) {
          throw FormatException('Payment summary has an unknown subscription.');
        }
        final amount = _moneyMinor(row['amount_paid'] ?? 0);
        if (amount == 0) continue;
        final due = _moneyMinor(row['amount_due']);
        if (amount < 0 || amount > due) {
          throw FormatException(
            'A paid amount exceeds its source subscription balance.',
          );
        }
        final method = _paymentMethod(row['payment_method']);
        final paidAt =
            _dateTime(row['paid_at']) ??
            _dateTime(row['created_at']) ??
            importedAt;
        final id = _uuid.v5(
          Namespace.url.value,
          '$sourceSystem:payment-summary:${row['id']}',
        );
        await db
            .into(db.payments)
            .insert(
              PaymentsCompanion.insert(
                id: id,
                branchId: const Value(BranchBootstrap.mainId),
                subscriptionId: Value(subscriptionId),
                amountMinor: amount,
                method: method,
                paidAt: paidAt,
                recordedBy: 'system:legacy-import',
              ),
            );
        await map('payment_summary', row['id'], id);
        paymentCount++;
        paymentTotalMinor += amount;
      }
      counts['payments'] = paymentCount;
      counts['payments_total_minor'] = paymentTotalMinor;
      counts['source_transaction_rows_not_counted_as_payments'] = _rows(
        tables['gym_payment_transactions'],
      ).length;
      counts['source_payment_reconciliation_mismatches'] =
          paymentReconciliationMismatches;

      var freezeCount = 0;
      final membershipById = {
        for (final row in memberships) row['id'].toString(): row,
      };
      for (final row in rows['membership_freezes']!) {
        final sourceMembershipId = row['membership_id'].toString();
        final sourceMembership = membershipById[sourceMembershipId];
        final targetSubscriptionId =
            sourceToTarget['subscription:$sourceMembershipId'];
        if (sourceMembership == null || targetSubscriptionId == null) {
          throw FormatException('Freeze has an unknown subscription.');
        }
        final memberId =
            sourceToTarget['member:${sourceMembership['member_id']}'];
        if (memberId == null) {
          throw FormatException('Freeze has an unknown member.');
        }
        final resumed = _dateOnlyOrNull(row['resumed_date']);
        final start = _dateOnly(row['start_date']);
        final end = resumed ?? _dateOnly(row['end_date']);
        if (end.isBefore(start)) {
          throw FormatException('A freeze ends before its start date.');
        }
        final id = _uuid.v5(
          Namespace.url.value,
          '$sourceSystem:freeze:${row['id']}',
        );
        final state =
            DateTime(end.year, end.month, end.day).isBefore(
              DateTime(importedAt.year, importedAt.month, importedAt.day),
            )
            ? 'completed'
            : 'active';
        await db
            .into(db.membershipFreezes)
            .insert(
              MembershipFreezesCompanion.insert(
                id: id,
                branchId: const Value(BranchBootstrap.mainId),
                memberId: memberId,
                subscriptionId: targetSubscriptionId,
                startDate: start,
                endDate: end,
                status: Value(state),
                createdBy: 'system:legacy-import',
                createdAt: _dateTime(row['created_at']) ?? importedAt,
              ),
            );
        await map('freeze', row['id'], id);
        freezeCount++;
      }
      counts['freezes'] = freezeCount;

      var attendanceCount = 0;
      for (final row in rows['gym_attendance']!) {
        final memberId = sourceToTarget['member:${row['member_id']}'];
        if (memberId == null) {
          throw FormatException('Attendance visit has an unknown member.');
        }
        final sourceSubscriptionId = row['membership_id']?.toString();
        final subscriptionId = sourceSubscriptionId == null
            ? null
            : sourceToTarget['subscription:$sourceSubscriptionId'];
        final id = _uuid.v5(
          Namespace.url.value,
          '$sourceSystem:attendance:${row['id']}',
        );
        final checkIn = _dateTime(row['check_in_at']);
        if (checkIn == null) {
          throw FormatException('Attendance has no check-in time.');
        }
        final checkOut = _dateTime(row['check_out_at']);
        final sourceCheckout = _string(row['check_out_source'])?.toLowerCase();
        final checkoutType = checkOut == null
            ? null
            : sourceCheckout == 'auto'
            ? 'automatic'
            : 'manual';
        await db
            .into(db.attendanceVisits)
            .insert(
              AttendanceVisitsCompanion.insert(
                id: id,
                branchId: const Value(BranchBootstrap.mainId),
                memberId: memberId,
                subscriptionId: Value(subscriptionId),
                businessDate: _dateOnly(row['attendance_date']),
                checkInAt: checkIn,
                autoCheckoutDueAt: checkIn.add(const Duration(minutes: 60)),
                checkOutAt: Value(checkOut),
                checkoutType: Value(checkoutType),
                staffId: 'system:legacy-import',
              ),
            );
        await map('attendance', row['id'], id);
        attendanceCount++;
      }
      counts['attendance_visits'] = attendanceCount;

      final warnings = <String>[
        ...phoneWarnings,
        if (orphanedMuscleLinks > 0)
          'orphaned_exercise_muscle_links:$orphanedMuscleLinks',
        'payment_import_uses_gym_payments_summary; detailed source transactions are not double-counted',
        if (paymentReconciliationMismatches > 0)
          'source_payment_summary_mismatches:$paymentReconciliationMismatches',
      ];
      final countsJson = jsonEncode(counts);
      await (db.update(
        db.legacyImportBatches,
      )..where((row) => row.id.equals(batchId))).write(
        LegacyImportBatchesCompanion(recordCountsJson: Value(countsJson)),
      );
      await db
          .into(db.auditLogs)
          .insert(
            AuditLogsCompanion.insert(
              id: _uuid.v4(),
              branchId: const Value(BranchBootstrap.mainId),
              actorId: actorId,
              action: 'legacy_tenant_import',
              entityType: 'legacy_import_batch',
              entityId: batchId,
              nextStateJson: jsonEncode({
                'source_fingerprint': expectedHash,
                'source_system': sourceSystem,
                'counts': counts,
                'warnings': warnings,
              }),
              at: importedAt,
            ),
          );
    });

    return LegacyTenantImportResult(
      alreadyImported: false,
      sourceFingerprint: expectedHash,
      counts: counts,
      warnings: [
        ...phoneWarnings,
        if (counts['orphaned_exercise_muscle_links'] case final links?
            when links > 0)
          'orphaned_exercise_muscle_links:$links',
        'Payment totals were taken from one per-subscription summary row; raw detail transactions were excluded to avoid duplicate or conflicting collections.',
        if (paymentReconciliationMismatches > 0)
          'The source payment summary disagrees with raw transaction rows for $paymentReconciliationMismatches subscriptions; summary totals were preserved and raw rows were not double-counted.',
      ],
    );
  }

  Future<
    ({
      Map<String, String> plans,
      Map<String, String> planNames,
      Map<String, String> types,
      Map<String, String> typeNames,
      Map<String, String> priceIds,
    })
  >
  _existingBusinessCatalog() async {
    final plans = await db.select(db.membershipPlans).get();
    final types = await db.select(db.membershipTypes).get();
    final prices = await db.select(db.planPrices).get();
    return (
      plans: {for (final value in plans) value.code: value.id},
      planNames: {for (final value in plans) value.code: value.nameAr},
      types: {for (final value in types) value.code: value.id},
      typeNames: {for (final value in types) value.code: value.nameAr},
      priceIds: {
        for (final value in prices)
          '${value.planId}:${value.membershipTypeId}:${value.priceMinor}':
              value.id,
      },
    );
  }

  Future<int> _nextMemberCode() async {
    final rows = await db
        .customSelect(
          "SELECT member_code FROM members WHERE member_code GLOB 'TG-[0-9]*'",
        )
        .get();
    var highest = 0;
    for (final row in rows) {
      final match = RegExp(
        r'^TG-(\d+)$',
      ).firstMatch(row.read<String>('member_code'));
      if (match != null) {
        final parsed = int.parse(match.group(1)!);
        if (parsed > highest) highest = parsed;
      }
    }
    return highest + 1;
  }

  Future<List<String>> _validatePhoneCollisions(
    List<Map<String, dynamic>> sourceMembers,
  ) async {
    final used = <String>{};
    var missingPhoneCount = 0;
    var invalidPhoneCount = 0;
    for (final row in sourceMembers) {
      final phone = _string(row['phone']) ?? _string(row['phone_normalized']);
      if (phone == null || phone.trim().isEmpty) {
        missingPhoneCount++;
        continue;
      }
      final normalized = PhoneValidationService.normalizeForComparison(phone);
      if (!used.add(normalized)) {
        throw FormatException(
          'The source contains duplicate normalized phone numbers.',
        );
      }
    }
    final existing = await db.select(db.members).get();
    final existingPhones = existing
        .map((row) => PhoneValidationService.normalizeForComparison(row.phone))
        .where((phone) => phone.isNotEmpty)
        .toSet();
    final collisions = used.intersection(existingPhones);
    if (collisions.isNotEmpty) {
      throw StateError(
        'Import stopped because ${collisions.length} source phone number(s) already exist locally (source unique: ${used.length}, local rows: ${existing.length}, local unique: ${existingPhones.length}).',
      );
    }
    for (final phone in used) {
      if (PhoneValidationService.validate(phone) != null) invalidPhoneCount++;
    }
    final warnings = <String>[];
    if (missingPhoneCount > 0) {
      warnings.add('members_without_phone:$missingPhoneCount');
    }
    if (invalidPhoneCount > 0) {
      warnings.add(
        'legacy_phone_not_valid_under_current_egyptian_rule:$invalidPhoneCount',
      );
    }
    return warnings;
  }

  void _validateSourceBranches(
    Map<String, List<Map<String, dynamic>>> rows,
    Object? tenantId,
  ) {
    final sourceBranches = rows['gym_branches']!;
    final main = sourceBranches.where((row) => _boolean(row['is_main_branch']));
    if (main.length != 1) {
      throw FormatException('Source must contain exactly one main branch.');
    }
    final mainId = main.first['id']?.toString();
    if (mainId == null) {
      throw const FormatException('Source main branch has no ID.');
    }
    final sourceMembershipIds = rows['memberships']!
        .map((row) => row['id'].toString())
        .toSet();
    final grantedMembershipIds = <String>{};
    for (final row in rows['gym_membership_branch_access']!) {
      final membershipId = row['membership_id']?.toString();
      if (membershipId == null ||
          !sourceMembershipIds.contains(membershipId) ||
          !grantedMembershipIds.add(membershipId)) {
        throw FormatException(
          'Source branch access has a missing, duplicate, or unknown membership.',
        );
      }
      if (row['branch_id']?.toString() != mainId) {
        throw FormatException('Source members span multiple branches.');
      }
    }
    if (grantedMembershipIds.length != sourceMembershipIds.length) {
      throw FormatException(
        'Not every source membership is assigned to its main branch.',
      );
    }
    for (final table in ['gym_payments', 'gym_attendance']) {
      for (final row in rows[table]!) {
        final branchId = row['branch_id']?.toString();
        if (branchId != null && branchId != mainId) {
          throw FormatException('Source $table contains another branch.');
        }
      }
    }
    for (final table in ['members', 'memberships']) {
      for (final row in rows[table]!) {
        final value = row['tenant_id'];
        if (value != null && value.toString() != tenantId.toString()) {
          throw FormatException('Source $table contains another tenant.');
        }
      }
    }
  }

  void _validateRelationships(Map<String, List<Map<String, dynamic>>> rows) {
    final memberIds = rows['members']!
        .map((row) => row['id'].toString())
        .toSet();
    final membershipIds = rows['memberships']!
        .map((row) => row['id'].toString())
        .toSet();
    for (final row in rows['memberships']!) {
      if (!memberIds.contains(row['member_id'].toString())) {
        throw const FormatException('Membership references an unknown member.');
      }
    }
    final seenPayments = <String>{};
    for (final row in rows['gym_payments']!) {
      final membershipId = row['membership_id'].toString();
      if (!membershipIds.contains(membershipId) ||
          !seenPayments.add(membershipId)) {
        throw const FormatException(
          'Payment summary links are invalid or duplicated.',
        );
      }
    }
    final attendanceDays = <String>{};
    for (final row in rows['gym_attendance']!) {
      if (!memberIds.contains(row['member_id'].toString())) {
        throw const FormatException('Attendance references an unknown member.');
      }
      final membershipId = _string(row['membership_id']);
      if (membershipId != null && !membershipIds.contains(membershipId)) {
        throw const FormatException(
          'Attendance references an unknown membership.',
        );
      }
      final visitKey = '${row['member_id']}:${row['attendance_date']}';
      if (!attendanceDays.add(visitKey)) {
        throw const FormatException(
          'Source attendance contains duplicate member visits for one day.',
        );
      }
    }
    final memberBySubscription = {
      for (final row in rows['memberships']!)
        row['id'].toString(): row['member_id'].toString(),
    };
    final freezesPerMember = <String, int>{};
    for (final row in rows['membership_freezes']!) {
      if (!membershipIds.contains(row['membership_id'].toString())) {
        throw const FormatException('Freeze references an unknown membership.');
      }
      final memberId = memberBySubscription[row['membership_id'].toString()];
      if (memberId == null) {
        throw const FormatException('Freeze references an unknown member.');
      }
      final total = (freezesPerMember[memberId] ?? 0) + 1;
      if (total > 3) {
        throw const FormatException(
          'Source member exceeds the approved lifetime freeze limit.',
        );
      }
      freezesPerMember[memberId] = total;
    }
  }

  int _countPaymentSummaryMismatches(
    Map<String, List<Map<String, dynamic>>> rows,
  ) {
    final transactionRows = rows['gym_payment_transactions']!;
    final paidByMembership = <String, int>{};
    for (final row in transactionRows) {
      if (_boolean(row['is_voided'])) continue;
      final membershipId = _string(row['membership_id']);
      if (membershipId == null) continue;
      final paid = _moneyMinor(row['amount_paid'] ?? 0);
      paidByMembership[membershipId] =
          (paidByMembership[membershipId] ?? 0) + paid;
    }
    var mismatches = 0;
    for (final row in rows['gym_payments']!) {
      final membershipId = row['membership_id'].toString();
      if ((paidByMembership[membershipId] ?? 0) !=
          _moneyMinor(row['amount_paid'] ?? 0)) {
        mismatches++;
      }
    }
    return mismatches;
  }

  (String, int) _durationFor(
    String typeCode,
    List<Map<String, dynamic>> sourceTypes,
  ) {
    final row = sourceTypes.where(
      (value) => _normalizedType(_required(value['type_code'])) == typeCode,
    );
    if (row.isEmpty) {
      throw FormatException('Missing source duration $typeCode.');
    }
    return (
      _string(row.first['duration_mode']) ?? 'months',
      _integer(row.first['duration_value']) ?? 1,
    );
  }

  List<Map<String, dynamic>> _rows(Object? value) => value is List
      ? value
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
      : <Map<String, dynamic>>[];

  Map<String, int> _decodeCounts(String value) {
    final decoded = jsonDecode(value);
    if (decoded is! Map) return const {};
    return {
      for (final entry in decoded.entries)
        entry.key.toString(): (entry.value as num).toInt(),
    };
  }

  String _normalizedCode(String value) => value.trim().toLowerCase();

  String _normalizedType(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');

  String _required(Object? value) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty) {
      throw const FormatException('A required source value is empty.');
    }
    return text;
  }

  String? _value(Map? values, String key) => values?[key]?.toString();

  String? _string(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  int? _integer(Object? value) => value == null
      ? null
      : value is num
      ? value.toInt()
      : int.tryParse(value.toString());

  double? _number(Object? value) => value == null
      ? null
      : value is num
      ? value.toDouble()
      : double.tryParse(value.toString());

  bool _boolean(Object? value) => switch (value) {
    true => true,
    num number => number != 0,
    String text => text == 'true' || text == '1',
    _ => false,
  };

  DateTime? _dateTime(Object? value) {
    final text = _string(value);
    if (text == null) return null;
    return DateTime.tryParse(text)?.toUtc();
  }

  DateTime _dateOnly(Object? value) {
    final parsed = _dateTime(value);
    if (parsed == null) {
      throw const FormatException('A source date is invalid.');
    }
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  DateTime? _dateOnlyOrNull(Object? value) =>
      _string(value) == null ? null : _dateOnly(value);

  int _moneyMinor(Object? value) {
    final number = _number(value);
    if (number == null || !number.isFinite) {
      throw const FormatException('A source financial amount is invalid.');
    }
    final scaled = number * 100;
    final rounded = scaled.round();
    if ((scaled - rounded).abs() > .000001) {
      throw const FormatException(
        'A source financial amount has more than two decimals.',
      );
    }
    return rounded;
  }

  String _paymentMethod(Object? value) =>
      switch (_string(value)?.toLowerCase()) {
        'cash' => 'cash',
        'transfer' || 'bank_transfer' => 'transfer',
        _ => throw const FormatException(
          'An imported payment method is unsupported.',
        ),
      };

  String? _rawJson(Object? value) {
    final text = _string(value);
    if (text == null) return null;
    try {
      jsonDecode(text);
      return text;
    } on FormatException {
      return jsonEncode(text);
    }
  }

  Map<String, dynamic>? _rowBy(
    List<Map<String, dynamic>> rows,
    String field,
    String value,
  ) {
    for (final row in rows) {
      if (row[field]?.toString() == value) return row;
    }
    return null;
  }
}
