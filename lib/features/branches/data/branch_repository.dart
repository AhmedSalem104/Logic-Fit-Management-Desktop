import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../data/local/app_database.dart';
import '../../../security/app_permission_catalog.dart';
import '../domain/branch_authorization_service.dart';
import '../domain/branch_constants.dart';

class BranchRepository {
  BranchRepository(this.db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final AppDatabase db;
  final Uuid _uuid;

  String _id() => _uuid.v4();
  DateTime get _now => DateTime.now().toUtc();

  Future<void> ensureBootstrap() => db.ensureMainBranch();

  Future<List<Branche>> listForUser(String userId) =>
      BranchAuthorizationService(db).accessibleBranches(userId);

  Future<List<Branche>> listAllForOwner(String actorId) async {
    await _requireOwner(actorId);
    return (db.select(
      db.branches,
    )..orderBy([(row) => OrderingTerm.asc(row.code)])).get();
  }

  Future<bool> hasUserAssignment({
    required String userId,
    required String branchId,
  }) async =>
      await (db.select(db.userBranchAssignments)..where(
            (row) => row.userId.equals(userId) & row.branchId.equals(branchId),
          ))
          .getSingleOrNull() !=
      null;

  Future<String?> preferredBranchId(String userId) async =>
      (await (db.select(db.appSettings)
                ..where((row) => row.key.equals('branch.active.$userId')))
              .getSingleOrNull())
          ?.value;

  Future<void> selectBranch({
    required String userId,
    required String branchId,
  }) async {
    await BranchAuthorizationService(
      db,
    ).requireAccess(userId: userId, branchId: branchId);
    final branch =
        await (db.select(db.branches)..where(
              (row) => row.id.equals(branchId) & row.isActive.equals(true),
            ))
            .getSingleOrNull();
    if (branch == null) throw StateError('Selected branch is inactive.');
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: 'branch.active.$userId',
            value: branchId,
          ),
        );
  }

  Future<List<BranchSection>> listSections(String branchId) =>
      (db.select(db.branchSections)
            ..where((row) => row.branchId.equals(branchId))
            ..orderBy([(row) => OrderingTerm.asc(row.code)]))
          .get();

  Future<List<LocalStaffAccount>> listStaff(String actorId) async {
    await _requireOwner(actorId);
    return (db.select(db.localStaffAccounts)
          ..where((row) => row.enabled.equals(true))
          ..orderBy([(row) => OrderingTerm.asc(row.displayName)]))
        .get();
  }

  Future<String> createBranch({
    required String actorId,
    required String code,
    required String name,
    String? address,
    String? phone,
  }) async {
    await _requireOwner(actorId);
    final cleanCode = code.trim().toUpperCase();
    final cleanName = name.trim();
    if (!RegExp(r'^[A-Z][A-Z0-9_-]{1,19}$').hasMatch(cleanCode) ||
        cleanName.isEmpty) {
      throw ArgumentError('Enter a valid branch code and name.');
    }
    final id = _id();
    await db.transaction(() async {
      final now = _now;
      await db
          .into(db.branches)
          .insert(
            BranchesCompanion.insert(
              id: id,
              code: cleanCode,
              name: cleanName,
              address: Value(_optional(address)),
              phone: Value(_optional(phone)),
              createdAt: now,
              updatedAt: now,
            ),
          );
      for (final entry in BranchBootstrap.sectionIds.entries) {
        await db
            .into(db.branchSections)
            .insert(
              BranchSectionsCompanion.insert(
                id: _id(),
                branchId: id,
                code: entry.key.name,
                createdAt: now,
                updatedAt: now,
              ),
            );
      }
      await _audit(actorId, 'branch.create', 'branch', id, {
        'code': cleanCode,
        'name': cleanName,
      }, branchId: id);
    });
    return id;
  }

  Future<void> updateBranch({
    required String actorId,
    required String branchId,
    required String name,
    String? address,
    String? phone,
  }) async {
    await _requireOwner(actorId);
    final old =
        await (db.select(db.branches)..where(
              (row) => row.id.equals(branchId) & row.archivedAt.isNull(),
            ))
            .getSingle();
    if (name.trim().isEmpty) throw ArgumentError('Branch name is required.');
    await db.transaction(() async {
      await (db.update(
        db.branches,
      )..where((row) => row.id.equals(branchId))).write(
        BranchesCompanion(
          name: Value(name.trim()),
          address: Value(_optional(address)),
          phone: Value(_optional(phone)),
          updatedAt: Value(_now),
        ),
      );
      await _audit(
        actorId,
        'branch.update',
        'branch',
        branchId,
        {
          'name': name.trim(),
          'address': _optional(address),
          'phone': _optional(phone),
        },
        branchId: branchId,
        prior: {'name': old.name},
      );
    });
  }

  Future<void> setBranchActive({
    required String actorId,
    required String branchId,
    required bool active,
  }) async {
    await _requireOwner(actorId);
    if (branchId == BranchBootstrap.mainId && !active) {
      throw StateError('The main branch cannot be deactivated.');
    }
    final old =
        await (db.select(db.branches)..where(
              (row) => row.id.equals(branchId) & row.archivedAt.isNull(),
            ))
            .getSingle();
    if (old.isActive == active) return;
    await db.transaction(() async {
      await (db.update(
        db.branches,
      )..where((row) => row.id.equals(branchId))).write(
        BranchesCompanion(isActive: Value(active), updatedAt: Value(_now)),
      );
      await _audit(
        actorId,
        active ? 'branch.activate' : 'branch.deactivate',
        'branch',
        branchId,
        {'is_active': active},
        branchId: branchId,
        prior: {'is_active': old.isActive},
      );
    });
  }

  Future<void> archiveBranch({
    required String actorId,
    required String branchId,
  }) async {
    await _requireOwner(actorId);
    if (branchId == BranchBootstrap.mainId) {
      throw StateError('The main branch cannot be archived.');
    }
    final old =
        await (db.select(db.branches)..where(
              (row) => row.id.equals(branchId) & row.archivedAt.isNull(),
            ))
            .getSingle();
    await db.transaction(() async {
      final now = _now;
      await (db.update(
        db.branches,
      )..where((row) => row.id.equals(branchId))).write(
        BranchesCompanion(
          isActive: const Value(false),
          archivedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      await _audit(
        actorId,
        'branch.archive',
        'branch',
        branchId,
        {'archived_at': now.toIso8601String()},
        branchId: branchId,
        prior: {'name': old.name, 'is_active': old.isActive},
      );
    });
  }

  Future<void> restoreBranch({
    required String actorId,
    required String branchId,
  }) async {
    await _requireOwner(actorId);
    if (branchId == BranchBootstrap.mainId) return;
    final old =
        await (db.select(db.branches)..where(
              (row) => row.id.equals(branchId) & row.archivedAt.isNotNull(),
            ))
            .getSingleOrNull();
    if (old == null) return;
    await db.transaction(() async {
      await (db.update(
        db.branches,
      )..where((row) => row.id.equals(branchId))).write(
        BranchesCompanion(
          archivedAt: const Value(null),
          isActive: const Value(false),
          updatedAt: Value(_now),
        ),
      );
      await _audit(
        actorId,
        'branch.restore',
        'branch',
        branchId,
        {'archived_at': null, 'is_active': false},
        branchId: branchId,
        prior: {'archived_at': old.archivedAt?.toIso8601String()},
      );
    });
  }

  Future<void> setSectionEnabled({
    required String actorId,
    required String branchId,
    required String sectionId,
    required bool enabled,
  }) async {
    await _requireOwner(actorId);
    final old =
        await (db.select(db.branchSections)..where(
              (row) => row.id.equals(sectionId) & row.branchId.equals(branchId),
            ))
            .getSingle();
    if (old.isEnabled == enabled) return;
    await db.transaction(() async {
      await (db.update(
        db.branchSections,
      )..where((row) => row.id.equals(sectionId))).write(
        BranchSectionsCompanion(
          isEnabled: Value(enabled),
          updatedAt: Value(_now),
        ),
      );
      await _audit(
        actorId,
        enabled ? 'branch.section.enable' : 'branch.section.disable',
        'branch_section',
        sectionId,
        {'code': old.code, 'enabled': enabled},
        branchId: branchId,
        prior: {'enabled': old.isEnabled},
      );
    });
  }

  Future<void> assignMemberSection({
    required String actorId,
    required String branchId,
    required String memberId,
    required String? sectionId,
  }) async {
    final actor = await _requireBranchManager(actorId, branchId);
    final member =
        await (db.select(db.members)..where(
              (row) => row.id.equals(memberId) & row.branchId.equals(branchId),
            ))
            .getSingle();
    BranchSection? section;
    if (sectionId != null) {
      section =
          await (db.select(db.branchSections)..where(
                (row) =>
                    row.id.equals(sectionId) &
                    row.branchId.equals(branchId) &
                    row.isEnabled.equals(true),
              ))
              .getSingleOrNull();
      if (section == null) {
        throw StateError('Section is unavailable for this branch.');
      }
    }
    if (member.sectionId == sectionId) return;
    await db.transaction(() async {
      await (db.update(
        db.members,
      )..where((row) => row.id.equals(memberId))).write(
        MembersCompanion(
          sectionId: Value(sectionId),
          rowVersion: Value(member.rowVersion + 1),
        ),
      );
      await _audit(
        actor.id,
        'member.section.update',
        'member',
        memberId,
        {'section_id': sectionId, 'section_code': section?.code},
        branchId: branchId,
        prior: {'section_id': member.sectionId},
      );
    });
  }

  /// Assigning an employee to another branch is owner-only. This repository
  /// does not grant role permissions; it adds only the branch dimension.
  Future<void> assignUser({
    required String actorId,
    required String userId,
    required String branchId,
    bool preferred = false,
  }) async {
    await BranchAuthorizationService(
      db,
    ).requireAccess(userId: actorId, branchId: branchId, write: true);
    final actor = await (db.select(
      db.localStaffAccounts,
    )..where((row) => row.id.equals(actorId))).getSingle();
    if (actor.role != 'owner') {
      throw StateError('تعديل صلاحيات الفروع متاح للمالك فقط.');
    }
    final target =
        await (db.select(
              db.localStaffAccounts,
            )..where((row) => row.id.equals(userId) & row.enabled.equals(true)))
            .getSingleOrNull();
    if (target == null) throw StateError('حساب الموظف غير مفعل أو غير موجود.');
    if (target.role == 'owner') {
      throw StateError(
        'Owner access is global and does not use branch grants.',
      );
    }

    await db.transaction(() async {
      final now = DateTime.now().toUtc();
      if (preferred) {
        await (db.update(
          db.userBranchAssignments,
        )..where((row) => row.userId.equals(userId))).write(
          const UserBranchAssignmentsCompanion(isPreferred: Value(false)),
        );
      }
      await db
          .into(db.userBranchAssignments)
          .insertOnConflictUpdate(
            UserBranchAssignmentsCompanion.insert(
              userId: userId,
              branchId: branchId,
              isPreferred: Value(preferred),
              createdAt: now,
              grantedBy: Value(actorId),
            ),
          );
      await db
          .into(db.auditLogs)
          .insert(
            AuditLogsCompanion.insert(
              id: 'branch-assignment:$userId:$branchId:${now.microsecondsSinceEpoch}',
              branchId: Value(branchId),
              actorId: actorId,
              action: 'branch.access.granted',
              entityType: 'user_branch_assignment',
              entityId: '$userId:$branchId',
              priorStateJson: const Value(null),
              nextStateJson: '{"user_id":"$userId","branch_id":"$branchId"}',
              at: now,
            ),
          );
    });
  }

  Future<void> revokeUser({
    required String actorId,
    required String userId,
    required String branchId,
  }) async {
    final actor = await _requireOwner(actorId);
    if (userId == actorId && branchId == BranchBootstrap.mainId) {
      throw StateError(
        'The current owner cannot revoke their main branch access.',
      );
    }
    final assignment =
        await (db.select(db.userBranchAssignments)..where(
              (row) =>
                  row.userId.equals(userId) & row.branchId.equals(branchId),
            ))
            .getSingleOrNull();
    if (assignment == null) return;
    await db.transaction(() async {
      await (db.delete(db.userBranchAssignments)..where(
            (row) => row.userId.equals(userId) & row.branchId.equals(branchId),
          ))
          .go();
      await _audit(
        actor.id,
        'branch.access.revoked',
        'user_branch_assignment',
        '$userId:$branchId',
        {'user_id': userId, 'branch_id': branchId},
        branchId: branchId,
        prior: {'preferred': assignment.isPreferred},
      );
    });
  }

  Future<LocalStaffAccount> _requireOwner(String actorId) async {
    final account =
        await (db.select(db.localStaffAccounts)..where(
              (row) => row.id.equals(actorId) & row.enabled.equals(true),
            ))
            .getSingleOrNull();
    if (account == null || account.role != 'owner') {
      throw StateError('This action requires an enabled owner account.');
    }
    return account;
  }

  Future<LocalStaffAccount> _requireBranchManager(
    String actorId,
    String branchId,
  ) async {
    await BranchAuthorizationService(
      db,
    ).requireAccess(userId: actorId, branchId: branchId, write: true);
    final account =
        await (db.select(db.localStaffAccounts)..where(
              (row) => row.id.equals(actorId) & row.enabled.equals(true),
            ))
            .getSingle();
    await PermissionAuthorizationService(db).require(
      actorId,
      AppPermissionCatalog.branchesClassify,
    );
    return account;
  }

  Future<void> _audit(
    String actorId,
    String action,
    String entityType,
    String entityId,
    Map<String, Object?> next, {
    required String branchId,
    Map<String, Object?>? prior,
    DateTime? at,
  }) async {
    await db
        .into(db.auditLogs)
        .insert(
          AuditLogsCompanion.insert(
            id: 'branch:${_id()}',
            branchId: Value(branchId),
            actorId: actorId,
            action: action,
            entityType: entityType,
            entityId: entityId,
            priorStateJson: Value(prior == null ? null : jsonEncode(prior)),
            nextStateJson: jsonEncode(next),
            at: at ?? _now,
          ),
        );
  }

  static String? _optional(String? value) =>
      value == null || value.trim().isEmpty ? null : value.trim();
}
