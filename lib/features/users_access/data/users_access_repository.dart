import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../data/local/app_database.dart';
import '../../../domain/phone_validation_service.dart';
import '../../../security/local_auth_service.dart';
import '../../../security/app_permission_catalog.dart';

class UserAccessAccount {
  const UserAccessAccount({
    required this.account,
    required this.branches,
    this.preferredBranchId,
  });

  final UserAccessIdentity account;
  final List<Branche> branches;
  final String? preferredBranchId;
}

/// Non-secret account fields safe for UI and export paths. Password hashes,
/// salts, recovery values, and lockout internals never leave the repository.
class UserAccessIdentity {
  const UserAccessIdentity({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    required this.enabled,
    required this.createdAt,
    this.phone,
    this.mustChangePassword = false,
    this.lastSignInAt,
    this.photoPath,
  });

  factory UserAccessIdentity.fromRecord(LocalStaffAccount account) =>
      UserAccessIdentity(
        id: account.id,
        username: account.username,
        displayName: account.displayName,
        phone: account.phone,
        role: account.role,
        enabled: account.enabled,
        mustChangePassword: account.mustChangePassword,
        createdAt: account.createdAt,
        lastSignInAt: account.lastSignInAt,
        photoPath: account.photoPath,
      );

  final String id;
  final String username;
  final String displayName;
  final String? phone;
  final String role;
  final bool enabled;
  final bool mustChangePassword;
  final DateTime createdAt;
  final DateTime? lastSignInAt;
  final String? photoPath;
}

class UserAccessAuditEntry {
  const UserAccessAuditEntry({
    required this.entry,
    required this.actorName,
    this.branchName,
  });

  final AuditLog entry;
  final String actorName;
  final String? branchName;
}

class UserPermissionSnapshot {
  const UserPermissionSnapshot({
    required this.role,
    required this.current,
    required this.roleDefaults,
  });

  final String role;
  final Set<String> current;
  final Set<String> roleDefaults;
}

/// User and branch administration on the local database. Every mutation
/// checks the current owner in SQLite, writes its audit record in the same
/// transaction, and never returns password material from a read operation.
class UsersAccessRepository {
  UsersAccessRepository(this.db);

  final AppDatabase db;
  static const _uuid = Uuid();

  Future<List<UserAccessAccount>> listAccounts({
    required String actorId,
  }) async {
    await _requireOwner(actorId);
    final branches = await _activeBranches();
    final query =
        db.select(db.localStaffAccounts).join([
          leftOuterJoin(
            db.userBranchAssignments,
            db.userBranchAssignments.userId.equalsExp(db.localStaffAccounts.id),
          ),
          leftOuterJoin(
            db.branches,
            db.branches.id.equalsExp(db.userBranchAssignments.branchId),
          ),
        ])..orderBy([
          OrderingTerm.asc(db.localStaffAccounts.displayName),
          OrderingTerm.asc(db.branches.name),
        ]);

    final rows = await query.get();
    final grouped = <String, LocalStaffAccount>{};
    final grants = <String, Map<String, Branche>>{};
    final preferred = <String, String>{};
    for (final row in rows) {
      final account = row.readTable(db.localStaffAccounts);
      grouped[account.id] = account;
      final branch = row.readTableOrNull(db.branches);
      if (branch != null) {
        grants.putIfAbsent(account.id, () => {})[branch.id] = branch;
        final assignment = row.readTableOrNull(db.userBranchAssignments);
        if (assignment?.isPreferred == true) preferred[account.id] = branch.id;
      }
    }
    return [
      for (final account in grouped.values)
        UserAccessAccount(
          account: UserAccessIdentity.fromRecord(account),
          branches: account.role == StaffRole.owner.name
              ? branches
              : (grants[account.id]?.values.toList(growable: false) ??
                    const <Branche>[]),
          preferredBranchId: preferred[account.id],
        ),
    ];
  }

  /// Bounded owner-only directory lookup for the global command palette.
  /// It returns identity fields only and never reads credential material.
  Future<List<UserAccessIdentity>> searchAccounts({
    required String actorId,
    required String query,
    int limit = 10,
  }) async {
    await _requireOwner(actorId);
    final term = query.trim();
    if (term.length < 2) return const [];
    final safeLimit = limit.clamp(1, 50);
    final rows =
        await (db.select(db.localStaffAccounts)
              ..where(
                (row) =>
                    row.displayName.contains(term) |
                    row.username.contains(term) |
                    row.phone.contains(term),
              )
              ..orderBy([
                (row) => OrderingTerm.asc(row.displayName),
                (row) => OrderingTerm.asc(row.id),
              ])
              ..limit(safeLimit))
            .get();
    return rows.map(UserAccessIdentity.fromRecord).toList(growable: false);
  }

  Future<List<Branche>> listAssignableBranches({
    required String actorId,
  }) async {
    await _requireOwner(actorId);
    return _activeBranches();
  }

  Future<UserAccessIdentity> getOwnAccount({
    required LocalStaffSession actor,
  }) async {
    final account =
        await (db.select(db.localStaffAccounts)..where(
              (row) => row.id.equals(actor.id) & row.enabled.equals(true),
            ))
            .getSingleOrNull();
    if (account == null) throw StateError('This account is no longer active.');
    return UserAccessIdentity.fromRecord(account);
  }

  Future<List<UserAccessAuditEntry>> listUserAudit({
    required String actorId,
    int limit = 200,
  }) async {
    await _requireOwner(actorId);
    final entries =
        await (db.select(db.auditLogs)
              ..where(
                (row) =>
                    row.action.like('user.%') |
                    row.action.like('branch.access.%') |
                    row.action.equals('auth.bootstrap'),
              )
              ..orderBy([(row) => OrderingTerm.desc(row.at)])
              ..limit(limit.clamp(1, 500)))
            .get();
    if (entries.isEmpty) return const [];
    final accounts = await db.select(db.localStaffAccounts).get();
    final branches = await db.select(db.branches).get();
    final names = {
      for (final account in accounts) account.id: account.displayName,
    };
    final branchNames = {for (final branch in branches) branch.id: branch.name};
    return [
      for (final entry in entries)
        UserAccessAuditEntry(
          entry: entry,
          actorName: names[entry.actorId] ?? entry.actorId,
          branchName: entry.branchId == null
              ? null
              : branchNames[entry.branchId],
        ),
    ];
  }

  Future<UserPermissionSnapshot> loadPermissions({
    required String actorId,
    required String targetUserId,
  }) async {
    await _requireOwner(actorId);
    final target =
        await (db.select(db.localStaffAccounts)..where(
              (row) => row.id.equals(targetUserId) & row.enabled.equals(true),
            ))
            .getSingleOrNull();
    if (target == null) {
      throw StateError('The selected account is unavailable.');
    }
    final defaults = AppPermissionCatalog.defaultsForRole(target.role);
    if (target.role == StaffRole.owner.name) {
      return UserPermissionSnapshot(
        role: target.role,
        current: AppPermissionCatalog.allCodes,
        roleDefaults: AppPermissionCatalog.allCodes,
      );
    }
    final overrides = await (db.select(
      db.userPermissionOverrides,
    )..where((row) => row.userId.equals(targetUserId))).get();
    final current = {...defaults};
    for (final override in overrides) {
      if (AppPermissionCatalog.isOwnerOnly(override.permissionCode)) continue;
      if (override.isAllowed) {
        current.add(override.permissionCode);
      } else {
        current.remove(override.permissionCode);
      }
    }
    return UserPermissionSnapshot(
      role: target.role,
      current: current,
      roleDefaults: defaults,
    );
  }

  Future<void> savePermissions({
    required String actorId,
    required String targetUserId,
    required Set<String> allowedCodes,
  }) async {
    if (allowedCodes.any(
      (code) => !AppPermissionCatalog.allCodes.contains(code),
    )) {
      throw ArgumentError('An unknown permission was supplied.');
    }
    if (allowedCodes.any(AppPermissionCatalog.isOwnerOnly)) {
      throw ArgumentError(
        'Owner-only account administration cannot be delegated.',
      );
    }
    if (!AppPermissionCatalog.screens.any(
      (screen) => !screen.ownerOnly && allowedCodes.contains(screen.viewCode),
    )) {
      throw ArgumentError(
        'An employee must retain access to at least one screen.',
      );
    }
    await db.transaction(() async {
      await _requireOwner(actorId);
      final target =
          await (db.select(db.localStaffAccounts)..where(
                (row) => row.id.equals(targetUserId) & row.enabled.equals(true),
              ))
              .getSingleOrNull();
      if (target == null || target.role == StaffRole.owner.name) {
        throw StateError(
          'Owner permissions are protected and cannot be edited.',
        );
      }
      final defaults = AppPermissionCatalog.defaultsForRole(target.role);
      final before = await loadPermissions(
        actorId: actorId,
        targetUserId: targetUserId,
      );
      await (db.delete(
        db.userPermissionOverrides,
      )..where((row) => row.userId.equals(targetUserId))).go();
      final now = DateTime.now().toUtc();
      for (final code in AppPermissionCatalog.allCodes) {
        if (AppPermissionCatalog.isOwnerOnly(code)) continue;
        final allowed = allowedCodes.contains(code);
        if (allowed == defaults.contains(code)) continue;
        await db
            .into(db.userPermissionOverrides)
            .insert(
              UserPermissionOverridesCompanion.insert(
                userId: targetUserId,
                permissionCode: code,
                isAllowed: allowed,
                updatedAt: now,
                updatedBy: actorId,
              ),
            );
      }
      final nextCodes = allowedCodes.toList()..sort();
      final beforeCodes = before.current.toList()..sort();
      await _writeAudit(
        actorId: actorId,
        action: 'user.permissions.update',
        entityId: targetUserId,
        prior: {'permissions': beforeCodes},
        next: {
          'role': target.role,
          'permissions': nextCodes,
          'override_count': AppPermissionCatalog.allCodes
              .where((code) => !AppPermissionCatalog.isOwnerOnly(code))
              .where(
                (code) =>
                    allowedCodes.contains(code) != defaults.contains(code),
              )
              .length,
        },
        at: now,
      );
    });
  }

  Future<void> resetPermissionsToRoleDefaults({
    required String actorId,
    required String targetUserId,
  }) async {
    await db.transaction(() async {
      await _requireOwner(actorId);
      final target =
          await (db.select(db.localStaffAccounts)..where(
                (row) => row.id.equals(targetUserId) & row.enabled.equals(true),
              ))
              .getSingleOrNull();
      if (target == null || target.role == StaffRole.owner.name) {
        throw StateError('Owner permissions are protected.');
      }
      final current = await loadPermissions(
        actorId: actorId,
        targetUserId: targetUserId,
      );
      await (db.delete(
        db.userPermissionOverrides,
      )..where((row) => row.userId.equals(targetUserId))).go();
      final now = DateTime.now().toUtc();
      await _writeAudit(
        actorId: actorId,
        action: 'user.permissions.reset',
        entityId: targetUserId,
        prior: {'permissions': (current.current.toList()..sort())},
        next: {'role': target.role, 'role_defaults_restored': true},
        at: now,
      );
    });
  }

  Future<void> updateStaff({
    required String actorId,
    required String targetUserId,
    required String displayName,
    required String? phone,
    required StaffRole role,
    required bool enabled,
    required Set<String> branchIds,
    required String preferredBranchId,
    bool photoChanged = false,
    String? photoPath,
    int? photoSizeBytes,
  }) async {
    final cleanName = displayName.trim();
    if (cleanName.isEmpty || cleanName.length > 120) {
      throw ArgumentError(
        'Display name is required and must be at most 120 characters.',
      );
    }
    if (role == StaffRole.owner) {
      throw StateError(
        'Owner role cannot be assigned through employee editing.',
      );
    }
    if (actorId == targetUserId) {
      throw StateError('Use My Profile to edit your own account.');
    }
    if (branchIds.isEmpty) {
      throw ArgumentError('Assign at least one branch.');
    }
    if (!branchIds.contains(preferredBranchId)) {
      throw ArgumentError('The preferred branch must be assigned.');
    }
    final cleanPhone = _normalizePhone(phone);
    if (photoChanged) _validatePhoto(photoPath, photoSizeBytes);

    await db.transaction(() async {
      await _requireOwner(actorId);
      final target = await (db.select(
        db.localStaffAccounts,
      )..where((row) => row.id.equals(targetUserId))).getSingleOrNull();
      if (target == null || target.role == StaffRole.owner.name) {
        throw StateError('Owner accounts cannot be edited here.');
      }
      if (enabled) await _requireAssignableBranches(branchIds);
      final priorGrants = await (db.select(
        db.userBranchAssignments,
      )..where((row) => row.userId.equals(targetUserId))).get();
      final priorBranchIds = priorGrants.map((grant) => grant.branchId).toList()
        ..sort();
      final nextBranchIds = branchIds.toList()..sort();
      final now = DateTime.now().toUtc();

      await (db.update(
        db.localStaffAccounts,
      )..where((row) => row.id.equals(targetUserId))).write(
        LocalStaffAccountsCompanion(
          displayName: Value(cleanName),
          phone: Value(cleanPhone),
          role: Value(role.name),
          enabled: Value(enabled),
          photoPath: photoChanged ? Value(photoPath) : const Value.absent(),
          photoSizeBytes: photoChanged
              ? Value(photoSizeBytes)
              : const Value.absent(),
        ),
      );
      await (db.delete(
        db.userBranchAssignments,
      )..where((row) => row.userId.equals(targetUserId))).go();
      for (final branchId in branchIds) {
        await db
            .into(db.userBranchAssignments)
            .insert(
              UserBranchAssignmentsCompanion.insert(
                userId: targetUserId,
                branchId: branchId,
                isPreferred: Value(branchId == preferredBranchId),
                createdAt: now,
                grantedBy: Value(actorId),
              ),
            );
      }
      await _writeAudit(
        actorId: actorId,
        action: 'user.account.update',
        entityId: targetUserId,
        prior: {
          'display_name': target.displayName,
          'phone': target.phone,
          'role': target.role,
          'enabled': target.enabled,
          'branch_ids': priorBranchIds,
          if (photoChanged) 'photo_present': target.photoPath != null,
        },
        next: {
          'display_name': cleanName,
          'phone': cleanPhone,
          'role': role.name,
          'enabled': enabled,
          'branch_ids': nextBranchIds,
          'preferred_branch_id': preferredBranchId,
          if (photoChanged) 'photo_present': photoPath != null,
        },
        at: now,
      );
    });
  }

  Future<void> _requireOwner(String actorId) async {
    final actor =
        await (db.select(db.localStaffAccounts)..where(
              (row) => row.id.equals(actorId) & row.enabled.equals(true),
            ))
            .getSingleOrNull();
    if (actor == null || actor.role != StaffRole.owner.name) {
      throw StateError('Only an enabled owner can manage users and access.');
    }
  }

  void _validatePhoto(String? path, int? sizeBytes) {
    if (path == null) {
      if (sizeBytes != null) {
        throw ArgumentError('Photo size cannot be saved without a photo.');
      }
      return;
    }
    if (path.trim().isEmpty ||
        sizeBytes == null ||
        sizeBytes <= 0 ||
        sizeBytes > 2097152) {
      throw ArgumentError('Staff photo must be compressed and at most 2 MB.');
    }
  }

  Future<List<Branche>> _activeBranches() =>
      (db.select(db.branches)
            ..where(
              (row) => row.isActive.equals(true) & row.archivedAt.isNull(),
            )
            ..orderBy([(row) => OrderingTerm.asc(row.name)]))
          .get();

  Future<void> _requireAssignableBranches(Set<String> requested) async {
    final current = (await _activeBranches())
        .map((branch) => branch.id)
        .toSet();
    if (!requested.every(current.contains)) {
      throw StateError('Every assigned branch must be active.');
    }
  }

  Future<void> _writeAudit({
    required String actorId,
    required String action,
    required String entityId,
    required Map<String, Object?> next,
    Map<String, Object?>? prior,
    required DateTime at,
  }) async {
    await db
        .into(db.auditLogs)
        .insert(
          AuditLogsCompanion.insert(
            id: 'users:${_uuid.v4()}',
            actorId: actorId,
            action: action,
            entityType: 'local_staff_account',
            entityId: entityId,
            priorStateJson: Value(prior == null ? null : jsonEncode(prior)),
            nextStateJson: jsonEncode(next),
            at: at,
          ),
        );
  }

  String? _normalizePhone(String? value) {
    final phone = value?.trim() ?? '';
    if (phone.isEmpty) return null;
    final error = PhoneValidationService.validate(phone);
    if (error != null) throw ArgumentError(error);
    return PhoneValidationService.normalizeForComparison(phone);
  }
}
