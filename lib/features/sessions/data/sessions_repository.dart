import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../../data/local/app_database.dart';
import '../../../data/local/outbox_sequence_allocator.dart';
import '../../../domain/phone_validation_service.dart';
import '../../../security/app_permission_catalog.dart';
import '../../branches/domain/branch_authorization_service.dart';

class SessionFailure implements Exception {
  const SessionFailure(this.key);
  final String key;
}

/// One transactional entry point. Collections use the existing payments and
/// refunds ledger; the session stores the historical sale, never a cash total.
class SessionsRepository {
  SessionsRepository(this.db, {required this.branchId, required this.actorId});
  final AppDatabase db;
  final String branchId, actorId;
  static const _uuid = Uuid();

  Future<void> _authorize({
    bool manage = false,
    bool write = false,
    String? permission,
  }) async {
    await BranchAuthorizationService(
      db,
    ).requireAccess(userId: actorId, branchId: branchId, write: write);
    final requiredPermission =
        permission ??
        (manage
            ? AppPermissionCatalog.sessionsPriceManage
            : write
            ? AppPermissionCatalog.sessionsCreate
            : AppPermissionCatalog.sessionsView);
    try {
      await PermissionAuthorizationService(
        db,
      ).require(actorId, requiredPermission);
    } on StateError {
      throw const SessionFailure('sessionPermissionDenied');
    }
  }

  Future<List<Map<String, Object?>>> prices() async {
    await _authorize(permission: AppPermissionCatalog.sessionsView);
    return _readPrices();
  }

  /// Report filters expose only the branch-scoped options needed by Reports.
  /// A report viewer does not need the Sessions module permission to use them.
  Future<List<Map<String, Object?>>> reportPriceOptions() async {
    await _authorize(permission: AppPermissionCatalog.reportsView);
    return _readPrices();
  }

  Future<List<Map<String, Object?>>> _readPrices() async {
    return (await db
            .customSelect(
              '''SELECT p.id plan_id, p.name_ar plan_name,
      p.is_active plan_active, p.archived_at, x.id price_id, x.price_minor,
      x.is_active, x.is_default, x.updated_at, u.display_name updated_by
      FROM membership_plans p LEFT JOIN session_prices x ON x.plan_id=p.id AND x.branch_id=?
      LEFT JOIN local_staff_accounts u ON u.id=x.updated_by
      WHERE p.archived_at IS NULL ORDER BY COALESCE(x.is_default,0) DESC, p.name_ar''',
              variables: [Variable(branchId)],
            )
            .get())
        .map((r) => r.data)
        .toList();
  }

  Future<List<Map<String, Object?>>> priceHistory() async {
    await _authorize(permission: AppPermissionCatalog.sessionsView);
    return (await db
            .customSelect(
              '''SELECT h.*, p.name_ar plan_name, u.display_name actor_name
      FROM session_price_changes h JOIN session_prices x ON x.id=h.price_id
      JOIN membership_plans p ON p.id=x.plan_id JOIN local_staff_accounts u ON u.id=h.actor_id
      WHERE x.branch_id=? ORDER BY h.at DESC LIMIT 100''',
              variables: [Variable(branchId)],
            )
            .get())
        .map((r) => r.data)
        .toList();
  }

  Future<Map<String, Object?>> details(String id) async {
    await _authorize(permission: AppPermissionCatalog.sessionsView);
    return _readDetails(id);
  }

  Future<Map<String, Object?>> reportDetails(String id) async {
    await _authorize(permission: AppPermissionCatalog.reportsView);
    return _readDetails(id);
  }

  Future<Map<String, Object?>> _readDetails(String id) async {
    final row = await db
        .customSelect(
          'SELECT * FROM single_sessions WHERE id=? AND branch_id=?',
          variables: [Variable(id), Variable(branchId)],
        )
        .getSingleOrNull();
    if (row == null) throw const SessionFailure('sessionNotFound');
    return row.data;
  }

  Future<List<Map<String, Object?>>> reportStaffOptions() async {
    await _authorize(permission: AppPermissionCatalog.reportsView);
    return (await db
            .customSelect(
              'SELECT DISTINCT u.id,u.display_name FROM local_staff_accounts u JOIN single_sessions x ON x.actor_id=u.id WHERE x.branch_id=? ORDER BY u.display_name',
              variables: [Variable(branchId)],
            )
            .get())
        .map((r) => r.data)
        .toList();
  }

  Future<void> savePrice({
    required String planId,
    required int priceMinor,
    required bool active,
    required bool makeDefault,
  }) => db.transaction(() async {
    await _authorize(manage: true, write: true);
    if (priceMinor < 0 || priceMinor > 100000000 || (makeDefault && !active)) {
      throw const SessionFailure('sessionInvalidPrice');
    }
    final plan = await (db.select(
      db.membershipPlans,
    )..where((p) => p.id.equals(planId))).getSingleOrNull();
    if (plan == null || !plan.isActive || plan.archivedAt != null) {
      throw const SessionFailure('sessionUnavailable');
    }
    final old =
        await (db.select(db.sessionPrices)..where(
              (p) => p.branchId.equals(branchId) & p.planId.equals(planId),
            ))
            .getSingleOrNull();
    final now = DateTime.now().toUtc();
    // Clearing the previous default is itself a recorded price-setting change.
    if (makeDefault) {
      final previous =
          await (db.select(db.sessionPrices)..where(
                (p) =>
                    p.branchId.equals(branchId) &
                    p.isDefault.equals(true) &
                    p.planId.equals(planId).not(),
              ))
              .getSingleOrNull();
      if (previous != null) {
        await (db.update(
          db.sessionPrices,
        )..where((p) => p.id.equals(previous.id))).write(
          SessionPricesCompanion(
            isDefault: const Value(false),
            updatedAt: Value(now),
            updatedBy: Value(actorId),
          ),
        );
        await _priceChange(previous.id, previous.toJson(), {
          ...previous.toJson(),
          'isDefault': false,
          'updatedAt': now.millisecondsSinceEpoch,
          'updatedBy': actorId,
        }, now);
      }
    }
    final id = old?.id ?? _uuid.v4();
    await db
        .into(db.sessionPrices)
        .insertOnConflictUpdate(
          SessionPricesCompanion.insert(
            id: id,
            branchId: branchId,
            planId: planId,
            priceMinor: priceMinor,
            isActive: Value(active),
            isDefault: Value(makeDefault),
            updatedAt: now,
            updatedBy: actorId,
          ),
        );
    final defaults =
        await (db.select(db.sessionPrices)..where(
              (p) => p.branchId.equals(branchId) & p.isDefault.equals(true),
            ))
            .get();
    if (defaults.isEmpty) {
      final available = await db
          .customSelect(
            '''SELECT x.id FROM session_prices x JOIN membership_plans p ON p.id=x.plan_id
        WHERE x.branch_id=? AND x.is_active=1 AND p.is_active=1 AND p.archived_at IS NULL ORDER BY x.updated_at DESC,x.id LIMIT 1''',
            variables: [Variable(branchId)],
          )
          .getSingleOrNull();
      if (available != null) {
        final selectedId = available.read<String>('id');
        final previous = await (db.select(
          db.sessionPrices,
        )..where((p) => p.id.equals(selectedId))).getSingle();
        await (db.update(
          db.sessionPrices,
        )..where((p) => p.id.equals(selectedId))).write(
          SessionPricesCompanion(
            isDefault: const Value(true),
            updatedAt: Value(now),
            updatedBy: Value(actorId),
          ),
        );
        if (selectedId != id) {
          final updated = await (db.select(
            db.sessionPrices,
          )..where((p) => p.id.equals(selectedId))).getSingle();
          await _priceChange(
            selectedId,
            previous.toJson(),
            updated.toJson(),
            now,
          );
        }
      }
    }
    final next = (await (db.select(
      db.sessionPrices,
    )..where((p) => p.id.equals(id))).getSingle()).toJson();
    await _priceChange(id, old?.toJson(), next, now);
  });

  Future<void> _priceChange(
    String id,
    Map<String, dynamic>? before,
    Map<String, dynamic> after,
    DateTime now,
  ) async {
    await db
        .into(db.sessionPriceChanges)
        .insert(
          SessionPriceChangesCompanion.insert(
            id: _uuid.v4(),
            priceId: id,
            beforeJson: Value(before == null ? null : jsonEncode(before)),
            afterJson: jsonEncode(after),
            actorId: actorId,
            at: now,
          ),
        );
    await _record('session_price.update', id, after, prior: before);
  }

  Future<String> register({
    required String operationId,
    required String priceId,
    required int expectedPriceMinor,
    required int collectedMinor,
    String? method,
    required bool receiptConfirmed,
    String name = '',
    String phone = '',
    bool whatsapp = false,
    String notes = '',
    String? shortfallReason,
    bool actualVisit = true,
  }) => db.transaction(() async {
    await _authorize(write: true);
    if (collectedMinor > 0) {
      try {
        await PermissionAuthorizationService(
          db,
        ).require(actorId, AppPermissionCatalog.sessionsCollect);
      } on StateError {
        throw const SessionFailure('sessionPermissionDenied');
      }
    }
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(operationId)) {
      throw const SessionFailure('sessionInvalidOperation');
    }
    final request = {
      'branch': branchId,
      'actor': actorId,
      'price': priceId,
      'expected': expectedPriceMinor,
      'collected': collectedMinor,
      'method': collectedMinor > 0 ? method : null,
      'confirmed': receiptConfirmed,
      'name': name.trim(),
      'phone': phone.trim(),
      'whatsapp': phone.trim().isNotEmpty && whatsapp,
      'notes': notes.trim(),
      'shortfall': shortfallReason,
      'visit': actualVisit,
    };
    final hash = sha256.convert(utf8.encode(jsonEncode(request))).toString();
    final existing = await (db.select(
      db.singleSessions,
    )..where((s) => s.id.equals(operationId))).getSingleOrNull();
    if (existing != null) {
      if (existing.branchId != branchId || existing.requestHash != hash) {
        throw const SessionFailure('sessionReplayConflict');
      }
      return existing.id;
    }
    if (phone.trim().isNotEmpty) PhoneValidationService.requireValid(phone);
    if (name.trim().length > 180 || notes.length > 2000) {
      throw const SessionFailure('sessionInvalidInput');
    }
    final price =
        await (db.select(
              db.sessionPrices,
            )..where((p) => p.id.equals(priceId) & p.branchId.equals(branchId)))
            .getSingleOrNull();
    if (price == null || !price.isActive) {
      throw const SessionFailure('sessionUnavailable');
    }
    final plan = await (db.select(
      db.membershipPlans,
    )..where((p) => p.id.equals(price.planId))).getSingle();
    if (!plan.isActive || plan.archivedAt != null) {
      throw const SessionFailure('sessionUnavailable');
    }
    if (expectedPriceMinor != price.priceMinor) {
      throw const SessionFailure('sessionPriceChanged');
    }
    if (collectedMinor < 0 ||
        collectedMinor > price.priceMinor ||
        (collectedMinor > 0 &&
            (!receiptConfirmed || !['cash', 'transfer'].contains(method)))) {
      throw const SessionFailure('sessionInvalidCollection');
    }
    if (collectedMinor < price.priceMinor &&
        !['complimentary', 'uncollected'].contains(shortfallReason)) {
      throw const SessionFailure('sessionShortfallRequired');
    }
    final now = DateTime.now().toUtc();
    final status = collectedMinor == price.priceMinor
        ? 'paid'
        : collectedMinor == 0
        ? 'unpaid'
        : 'partial';
    await db
        .into(db.singleSessions)
        .insert(
          SingleSessionsCompanion.insert(
            id: operationId,
            requestHash: hash,
            branchId: branchId,
            planId: plan.id,
            priceId: price.id,
            planNameSnapshot: plan.nameAr,
            priceMinor: price.priceMinor,
            traineeName: Value(name.trim().isEmpty ? null : name.trim()),
            phone: Value(
              phone.trim().isEmpty
                  ? null
                  : PhoneValidationService.normalizeForComparison(phone),
            ),
            whatsapp: Value(phone.trim().isNotEmpty && whatsapp),
            notes: Value(notes.trim().isEmpty ? null : notes.trim()),
            actorId: actorId,
            createdAt: now,
            actualVisit: Value(actualVisit),
            collectionStatus: status,
            shortfallReason: Value(
              collectedMinor < price.priceMinor ? shortfallReason : null,
            ),
          ),
        );
    String? paymentId;
    if (collectedMinor > 0) {
      paymentId = _uuid.v4();
      await db
          .into(db.payments)
          .insert(
            PaymentsCompanion.insert(
              id: paymentId,
              branchId: Value(branchId),
              sessionId: Value(operationId),
              amountMinor: collectedMinor,
              method: method!,
              paidAt: now,
              recordedBy: actorId,
            ),
          );
    }
    await _record('single_session.register', operationId, {
      'session': (await (db.select(
        db.singleSessions,
      )..where((s) => s.id.equals(operationId))).getSingle()).toJson(),
      'payment': paymentId == null
          ? null
          : (await (db.select(
              db.payments,
            )..where((p) => p.id.equals(paymentId!))).getSingle()).toJson(),
      'source': 'single_session',
      'documented_debt_minor': 0,
    });
    return operationId;
  });

  /// Cancellation is an explicit reversal. Refunds stay in the shared ledger.
  Future<void> cancel(String id, String reason) => db.transaction(() async {
    await _authorize(
      manage: true,
      write: true,
      permission: AppPermissionCatalog.sessionsCancel,
    );
    if (reason.trim().isEmpty) {
      throw const SessionFailure('sessionReasonRequired');
    }
    final session =
        await (db.select(db.singleSessions)
              ..where((s) => s.id.equals(id) & s.branchId.equals(branchId)))
            .getSingleOrNull();
    if (session == null) throw const SessionFailure('sessionNotFound');
    if (session.cancelledAt != null) return;
    final now = DateTime.now().toUtc();
    final payment =
        await (db.select(db.payments)
              ..where((p) => p.sessionId.equals(id) & p.voidedAt.isNull()))
            .getSingleOrNull();
    String? refundId;
    if (payment != null) {
      final prior = await db
          .customSelect(
            'SELECT COALESCE(SUM(amount_minor),0) n FROM refunds WHERE payment_id=?',
            variables: [Variable(payment.id)],
          )
          .getSingle();
      final remaining = payment.amountMinor - prior.read<int>('n');
      if (remaining > 0) {
        refundId = _uuid.v4();
        await db
            .into(db.refunds)
            .insert(
              RefundsCompanion.insert(
                id: refundId,
                branchId: Value(branchId),
                paymentId: payment.id,
                amountMinor: remaining,
                method: payment.method,
                refundedAt: now,
                reason: reason.trim(),
                recordedBy: actorId,
              ),
            );
      }
    }
    await (db.update(db.singleSessions)..where((s) => s.id.equals(id))).write(
      SingleSessionsCompanion(
        cancelledAt: Value(now),
        cancelReason: Value(reason.trim()),
      ),
    );
    await _record('single_session.cancel', id, {
      'cancelled_at': now.toIso8601String(),
      'reason': reason.trim(),
      'refund': refundId == null
          ? null
          : (await (db.select(
              db.refunds,
            )..where((r) => r.id.equals(refundId!))).getSingle()).toJson(),
    });
  });

  Future<void> _record(
    String operation,
    String id,
    Map<String, dynamic> next, {
    Map<String, dynamic>? prior,
  }) async {
    final now = DateTime.now().toUtc(), op = _uuid.v4();
    final sequence = await allocateOutboxSequence(db);
    final payload = jsonEncode({
      'version': 1,
      'operation_id': op,
      'actor_id': actorId,
      'branch_id': branchId,
      'entity_id': id,
      'entity_type': operation.split('.').first,
      'action': operation.split('.').last,
      'occurred_at': now.toIso8601String(),
      'prior': prior,
      'next': next,
    });
    await db
        .into(db.auditLogs)
        .insert(
          AuditLogsCompanion.insert(
            id: _uuid.v4(),
            branchId: Value(branchId),
            actorId: actorId,
            action: operation,
            entityType: operation.split('.').first,
            entityId: id,
            priorStateJson: Value(prior == null ? null : jsonEncode(prior)),
            nextStateJson: jsonEncode(next),
            at: now,
          ),
        );
    await db
        .into(db.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(
            operationId: op,
            branchId: Value(branchId),
            entityId: id,
            operationType: operation,
            payloadJson: payload,
            payloadHash: sha256.convert(utf8.encode(payload)).toString(),
            sequence: sequence,
            createdAt: now,
          ),
        );
  }
}
