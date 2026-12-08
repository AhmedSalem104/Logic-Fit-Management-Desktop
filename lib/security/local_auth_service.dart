import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../data/local/app_database.dart';
import '../domain/phone_validation_service.dart';
import '../features/branches/domain/branch_constants.dart';
import 'app_permission_catalog.dart';

enum StaffRole {
  owner,
  manager,
  staff;

  bool get canManageFinance => this == owner || this == manager;
  bool get canManageStaff => this == owner;
}

class LocalStaffSession {
  const LocalStaffSession({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    this.mustChangePassword = false,
    this.effectivePermissions,
    this.photoPath,
  });

  final String id;
  final String username;
  final String displayName;
  final StaffRole role;
  final bool mustChangePassword;
  final Set<String>? effectivePermissions;
  final String? photoPath;

  bool hasPermission(String code) =>
      AppPermissionCatalog.allCodes.contains(code) &&
      (role == StaffRole.owner ||
          (!AppPermissionCatalog.isOwnerOnly(code) &&
              permissionCodes.contains(code)));

  Set<String> get permissionCodes => role == StaffRole.owner
      ? AppPermissionCatalog.allCodes
      : effectivePermissions ?? AppPermissionCatalog.defaultsForRole(role.name);
}

/// Offline local-account authentication. Passwords are never persisted.
/// The database stores a per-account random salt and PBKDF2-HMAC-SHA256 verifier.
class LocalAuthService {
  LocalAuthService(this.db, {this.iterations = 600000});

  final AppDatabase db;
  final int iterations;
  static const _lockAfterFailures = 5;
  static const _lockDuration = Duration(minutes: 15);
  static const _saltBytes = 16;
  static const _uuid = Uuid();
  static const _temporaryPasswordAlphabet =
      'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#\$%';

  Future<bool> hasAccounts() async => await (db.select(
    db.localStaffAccounts,
  )..limit(1)).get().then((v) => v.isNotEmpty);

  /// Returns the current enabled local principal without trusting a cached UI
  /// role. Session refreshes use this to notice disabled accounts and changed
  /// roles while another local process is open.
  Future<LocalStaffSession?> currentSession(String userId) async {
    final account =
        await (db.select(
              db.localStaffAccounts,
            )..where((row) => row.id.equals(userId) & row.enabled.equals(true)))
            .getSingleOrNull();
    if (account == null) return null;
    return _session(account);
  }

  Future<LocalStaffSession> createFirstOwner({
    required String username,
    required String displayName,
    required String password,
    String? phone,
  }) async {
    final normalized = _validate(username, displayName, password);
    final cleanPhone = _normalizePhone(phone);
    await db.ensureMainBranch();
    final salt = _secureSalt();
    final hash = await _derive(password, salt, iterations);
    final createdAt = DateTime.now().toUtc();
    final id = _uuid.v4();
    await db.transaction(() async {
      if (await hasAccounts()) {
        throw StateError('Initial owner has already been created.');
      }
      await db
          .into(db.localStaffAccounts)
          .insert(
            LocalStaffAccountsCompanion.insert(
              id: id,
              username: normalized,
              displayName: displayName.trim(),
              phone: Value(cleanPhone),
              role: StaffRole.owner.name,
              passwordSalt: base64Encode(salt),
              passwordHash: base64Encode(hash),
              hashIterations: Value(iterations),
              createdAt: createdAt,
            ),
          );
      await db
          .into(db.userBranchAssignments)
          .insert(
            UserBranchAssignmentsCompanion.insert(
              userId: id,
              branchId: BranchBootstrap.mainId,
              isPreferred: const Value(true),
              createdAt: createdAt,
            ),
          );
      await _writeAudit(
        actorId: id,
        action: 'auth.bootstrap',
        entityId: id,
        branchId: BranchBootstrap.mainId,
        next: {
          'username': normalized,
          'role': StaffRole.owner.name,
          'phone_provided': cleanPhone != null,
        },
        at: createdAt,
      );
    });
    return LocalStaffSession(
      id: id,
      username: normalized,
      displayName: displayName.trim(),
      role: StaffRole.owner,
    );
  }

  Future<LocalStaffSession> authenticate({
    required String username,
    required String password,
    DateTime? at,
  }) async {
    final normalized = username.trim().toLowerCase();
    final account = await (db.select(
      db.localStaffAccounts,
    )..where((row) => row.username.equals(normalized))).getSingleOrNull();
    if (account == null || !account.enabled) {
      throw StateError('Username or password is incorrect.');
    }
    final now = (at ?? DateTime.now()).toUtc();
    if (account.lockedUntil != null && account.lockedUntil!.isAfter(now)) {
      throw StateError('Too many attempts. Please wait before trying again.');
    }
    final valid = await _matches(
      password,
      account.passwordSalt,
      account.passwordHash,
      account.hashIterations,
    );
    if (!valid) {
      final failures = account.failedAttempts + 1;
      await (db.update(
        db.localStaffAccounts,
      )..where((row) => row.id.equals(account.id))).write(
        LocalStaffAccountsCompanion(
          failedAttempts: Value(failures),
          lockedUntil: Value(
            failures >= _lockAfterFailures ? now.add(_lockDuration) : null,
          ),
        ),
      );
      throw StateError('Username or password is incorrect.');
    }
    await (db.update(
      db.localStaffAccounts,
    )..where((row) => row.id.equals(account.id))).write(
      LocalStaffAccountsCompanion(
        failedAttempts: const Value(0),
        lockedUntil: const Value(null),
        lastSignInAt: Value(now),
      ),
    );
    return _session(account);
  }

  /// Provisions only manager or staff accounts. Authorization is re-read from
  /// SQLite inside the transaction; a UI-supplied role is never trusted.
  Future<LocalStaffSession> provisionStaff({
    required LocalStaffSession actor,
    required String username,
    required String displayName,
    required String password,
    required StaffRole role,
    String? phone,
    List<String>? branchIds,
    String? preferredBranchId,
    bool mustChangePassword = false,
    String? photoPath,
    int? photoSizeBytes,
  }) async {
    if (role == StaffRole.owner) {
      throw StateError(
        'Additional owner accounts require the owner transfer flow.',
      );
    }
    final normalized = _validate(username, displayName, password);
    final cleanPhone = _normalizePhone(phone);
    final grants = (branchIds ?? const [BranchBootstrap.mainId]).toSet();
    if (grants.isEmpty) throw ArgumentError('Assign at least one branch.');
    final preferred = preferredBranchId ?? grants.first;
    if (!grants.contains(preferred)) {
      throw ArgumentError('The preferred branch must be assigned.');
    }
    _validateStaffPhoto(photoPath, photoSizeBytes);
    await db.ensureMainBranch();
    final salt = _secureSalt();
    final id = _uuid.v4();
    final createdAt = DateTime.now().toUtc();
    final hash = await _derive(password, salt, iterations);

    await db.transaction(() async {
      await _requireEnabledOwner(actor.id);
      final existing = await (db.select(
        db.localStaffAccounts,
      )..where((row) => row.username.equals(normalized))).getSingleOrNull();
      if (existing != null) throw StateError('Username is already in use.');
      await _requireActiveBranches(grants);
      await db
          .into(db.localStaffAccounts)
          .insert(
            LocalStaffAccountsCompanion.insert(
              id: id,
              username: normalized,
              displayName: displayName.trim(),
              phone: Value(cleanPhone),
              photoPath: Value(photoPath),
              photoSizeBytes: Value(photoSizeBytes),
              role: role.name,
              passwordSalt: base64Encode(salt),
              passwordHash: base64Encode(hash),
              hashIterations: Value(iterations),
              mustChangePassword: Value(mustChangePassword),
              createdAt: createdAt,
            ),
          );
      for (final branchId in grants) {
        await db
            .into(db.userBranchAssignments)
            .insert(
              UserBranchAssignmentsCompanion.insert(
                userId: id,
                branchId: branchId,
                isPreferred: Value(branchId == preferred),
                createdAt: createdAt,
                grantedBy: Value(actor.id),
              ),
            );
        await _writeAudit(
          actorId: actor.id,
          action: 'branch.access.granted',
          entityId: '$id:$branchId',
          branchId: branchId,
          next: {'user_id': id, 'branch_id': branchId},
          at: createdAt,
        );
      }
      await _writeAudit(
        actorId: actor.id,
        action: 'user.create',
        entityId: id,
        branchId: preferred,
        next: {
          'username': normalized,
          'display_name': displayName.trim(),
          'phone': cleanPhone,
          'role': role.name,
          'enabled': true,
          'must_change_password': mustChangePassword,
          'photo_present': photoPath != null,
          'branch_ids': grants.toList()..sort(),
          'preferred_branch_id': preferred,
        },
        at: createdAt,
      );
    });
    return LocalStaffSession(
      id: id,
      username: normalized,
      displayName: displayName.trim(),
      role: role,
      mustChangePassword: mustChangePassword,
      photoPath: photoPath,
    );
  }

  Future<String> resetStaffPassword({
    required LocalStaffSession actor,
    required String targetUserId,
  }) async {
    final temporaryPassword = generateTemporaryPassword();
    final salt = _secureSalt();
    final hash = await _derive(temporaryPassword, salt, iterations);
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await _requireEnabledOwner(actor.id);
      final target =
          await (db.select(db.localStaffAccounts)..where(
                (row) => row.id.equals(targetUserId) & row.enabled.equals(true),
              ))
              .getSingleOrNull();
      if (target == null || target.role == StaffRole.owner.name) {
        throw StateError('This account cannot be reset from user management.');
      }
      await (db.update(
        db.localStaffAccounts,
      )..where((row) => row.id.equals(targetUserId))).write(
        LocalStaffAccountsCompanion(
          passwordSalt: Value(base64Encode(salt)),
          passwordHash: Value(base64Encode(hash)),
          hashIterations: Value(iterations),
          mustChangePassword: const Value(true),
          failedAttempts: const Value(0),
          lockedUntil: const Value(null),
        ),
      );
      await _writeAudit(
        actorId: actor.id,
        action: 'user.password.reset',
        entityId: targetUserId,
        next: {'must_change_password': true},
        prior: {'must_change_password': target.mustChangePassword},
        at: now,
      );
    });
    return temporaryPassword;
  }

  Future<LocalStaffSession> updateOwnProfile({
    required LocalStaffSession actor,
    required String displayName,
    String? phone,
    String? currentPassword,
    String? newPassword,
    bool photoChanged = false,
    String? photoPath,
    int? photoSizeBytes,
  }) async {
    if (displayName.trim().isEmpty || displayName.trim().length > 120) {
      throw ArgumentError(
        'Display name is required and must be at most 120 characters.',
      );
    }
    final cleanPhone = _normalizePhone(phone);
    if (photoChanged) _validateStaffPhoto(photoPath, photoSizeBytes);
    final changingPassword = newPassword != null && newPassword.isNotEmpty;
    if (changingPassword) {
      if (currentPassword == null || currentPassword.isEmpty) {
        throw ArgumentError('Enter the current password to change it.');
      }
      _validatePassword(newPassword);
    }
    final current =
        await (db.select(db.localStaffAccounts)..where(
              (row) => row.id.equals(actor.id) & row.enabled.equals(true),
            ))
            .getSingleOrNull();
    if (current == null) throw StateError('This account is no longer active.');
    if (changingPassword &&
        !await _matches(
          currentPassword!,
          current.passwordSalt,
          current.passwordHash,
          current.hashIterations,
        )) {
      throw StateError('Current password is incorrect.');
    }
    final nextSalt = changingPassword ? _secureSalt() : null;
    final nextHash = changingPassword
        ? await _derive(newPassword, nextSalt!, iterations)
        : null;
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      final latest =
          await (db.select(db.localStaffAccounts)..where(
                (row) => row.id.equals(actor.id) & row.enabled.equals(true),
              ))
              .getSingleOrNull();
      if (latest == null || latest.role != current.role) {
        throw StateError('Account access changed. Sign in again.');
      }
      if (changingPassword &&
          (latest.passwordHash != current.passwordHash ||
              latest.passwordSalt != current.passwordSalt)) {
        throw StateError('Password changed in another session. Sign in again.');
      }
      await (db.update(
        db.localStaffAccounts,
      )..where((row) => row.id.equals(actor.id))).write(
        LocalStaffAccountsCompanion(
          displayName: Value(displayName.trim()),
          phone: Value(cleanPhone),
          photoPath: photoChanged ? Value(photoPath) : const Value.absent(),
          photoSizeBytes: photoChanged
              ? Value(photoSizeBytes)
              : const Value.absent(),
          passwordSalt: changingPassword
              ? Value(base64Encode(nextSalt!))
              : const Value.absent(),
          passwordHash: changingPassword
              ? Value(base64Encode(nextHash!))
              : const Value.absent(),
          hashIterations: changingPassword
              ? Value(iterations)
              : const Value.absent(),
          mustChangePassword: changingPassword
              ? const Value(false)
              : const Value.absent(),
          failedAttempts: changingPassword
              ? const Value(0)
              : const Value.absent(),
          lockedUntil: changingPassword
              ? const Value(null)
              : const Value.absent(),
        ),
      );
      await _writeAudit(
        actorId: actor.id,
        action: 'user.profile.update',
        entityId: actor.id,
        next: {
          'display_name': displayName.trim(),
          'phone': cleanPhone,
          if (photoChanged) 'photo_present': photoPath != null,
        },
        prior: {
          'display_name': current.displayName,
          'phone': current.phone,
          if (photoChanged) 'photo_present': current.photoPath != null,
        },
        at: now,
      );
      if (changingPassword) {
        await _writeAudit(
          actorId: actor.id,
          action: 'user.password.change',
          entityId: actor.id,
          next: {'password_changed': true},
          at: now,
        );
      }
    });
    final updated = await currentSession(actor.id);
    if (updated == null) throw StateError('This account is no longer active.');
    return updated;
  }

  Future<LocalStaffSession> changeRequiredPassword({
    required String userId,
    required String currentPassword,
    required String newPassword,
    DateTime? at,
  }) async {
    _validatePassword(newPassword);
    final account =
        await (db.select(
              db.localStaffAccounts,
            )..where((row) => row.id.equals(userId) & row.enabled.equals(true)))
            .getSingleOrNull();
    if (account == null) throw StateError('This account is no longer active.');
    if (!account.mustChangePassword) {
      throw StateError('A password change is not required for this account.');
    }
    final now = (at ?? DateTime.now()).toUtc();
    if (account.lockedUntil != null && account.lockedUntil!.isAfter(now)) {
      throw StateError('Too many attempts. Please wait before trying again.');
    }
    if (!await _matches(
      currentPassword,
      account.passwordSalt,
      account.passwordHash,
      account.hashIterations,
    )) {
      await db.transaction(() async {
        final latest =
            await (db.select(db.localStaffAccounts)..where(
                  (row) => row.id.equals(userId) & row.enabled.equals(true),
                ))
                .getSingleOrNull();
        if (latest == null ||
            !latest.mustChangePassword ||
            latest.passwordHash != account.passwordHash ||
            latest.passwordSalt != account.passwordSalt) {
          throw StateError('Account access changed. Sign in again.');
        }
        final failures = latest.failedAttempts + 1;
        await (db.update(
          db.localStaffAccounts,
        )..where((row) => row.id.equals(userId))).write(
          LocalStaffAccountsCompanion(
            failedAttempts: Value(failures),
            lockedUntil: Value(
              failures >= _lockAfterFailures ? now.add(_lockDuration) : null,
            ),
          ),
        );
      });
      throw StateError('Temporary password is incorrect.');
    }
    final salt = _secureSalt();
    final hash = await _derive(newPassword, salt, iterations);
    await db.transaction(() async {
      final latest =
          await (db.select(db.localStaffAccounts)..where(
                (row) => row.id.equals(userId) & row.enabled.equals(true),
              ))
              .getSingleOrNull();
      if (latest == null ||
          !latest.mustChangePassword ||
          (latest.lockedUntil != null && latest.lockedUntil!.isAfter(now)) ||
          latest.passwordHash != account.passwordHash ||
          latest.passwordSalt != account.passwordSalt) {
        throw StateError('Account access changed. Sign in again.');
      }
      await (db.update(
        db.localStaffAccounts,
      )..where((row) => row.id.equals(userId))).write(
        LocalStaffAccountsCompanion(
          passwordSalt: Value(base64Encode(salt)),
          passwordHash: Value(base64Encode(hash)),
          hashIterations: Value(iterations),
          mustChangePassword: const Value(false),
          failedAttempts: const Value(0),
          lockedUntil: const Value(null),
          lastSignInAt: Value(now),
        ),
      );
      await _writeAudit(
        actorId: userId,
        action: 'user.password.change',
        entityId: userId,
        next: {'required_change_completed': true},
        at: now,
      );
    });
    final updated = await currentSession(userId);
    if (updated == null) throw StateError('This account is no longer active.');
    return updated;
  }

  static String generateTemporaryPassword({int length = 20}) {
    final random = Random.secure();
    return List<String>.generate(
      length,
      (_) =>
          _temporaryPasswordAlphabet[random.nextInt(
            _temporaryPasswordAlphabet.length,
          )],
    ).join();
  }

  Future<LocalStaffAccount> _requireEnabledOwner(String actorId) async {
    final actor =
        await (db.select(db.localStaffAccounts)..where(
              (row) => row.id.equals(actorId) & row.enabled.equals(true),
            ))
            .getSingleOrNull();
    if (actor == null || actor.role != StaffRole.owner.name) {
      throw StateError(
        'Only an enabled owner can manage local staff accounts.',
      );
    }
    return actor;
  }

  Future<void> _requireActiveBranches(Set<String> branchIds) async {
    final available =
        (await (db.select(db.branches)..where(
                  (row) => row.isActive.equals(true) & row.archivedAt.isNull(),
                ))
                .get())
            .map((branch) => branch.id)
            .toSet();
    if (!branchIds.every(available.contains)) {
      throw StateError('Every assigned branch must be active.');
    }
  }

  Future<void> _writeAudit({
    required String actorId,
    required String action,
    required String entityId,
    required Map<String, Object?> next,
    Map<String, Object?>? prior,
    String? branchId,
    required DateTime at,
  }) => db
      .into(db.auditLogs)
      .insert(
        AuditLogsCompanion.insert(
          id: 'users:${_uuid.v4()}',
          branchId: Value(branchId),
          actorId: actorId,
          action: action,
          entityType: 'local_staff_account',
          entityId: entityId,
          priorStateJson: Value(prior == null ? null : jsonEncode(prior)),
          nextStateJson: jsonEncode(next),
          at: at,
        ),
      );

  Future<LocalStaffSession> _session(LocalStaffAccount account) async =>
      LocalStaffSession(
        id: account.id,
        username: account.username,
        displayName: account.displayName,
        role: StaffRole.values.byName(account.role),
        mustChangePassword: account.mustChangePassword,
        photoPath: account.photoPath,
        effectivePermissions: await PermissionAuthorizationService(
          db,
        ).effectivePermissions(account.id),
      );

  void _validateStaffPhoto(String? path, int? sizeBytes) {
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

  String _validate(String username, String displayName, String password) {
    final normalized = username.trim().toLowerCase();
    if (!RegExp(r'^[a-z0-9._-]{3,40}$').hasMatch(normalized)) {
      throw ArgumentError(
        'Username must be 3-40 ASCII letters, digits, or ._- characters.',
      );
    }
    if (displayName.trim().isEmpty || displayName.trim().length > 120) {
      throw ArgumentError(
        'Display name is required and must be at most 120 characters.',
      );
    }
    _validatePassword(password);
    return normalized;
  }

  void _validatePassword(String password) {
    if (password.length < 12 || password.length > 256) {
      throw ArgumentError('Password must be 12-256 characters long.');
    }
  }

  String? _normalizePhone(String? value) {
    final phone = value?.trim() ?? '';
    if (phone.isEmpty) return null;
    final error = PhoneValidationService.validate(phone);
    if (error != null) throw ArgumentError(error);
    return PhoneValidationService.normalizeForComparison(phone);
  }

  List<int> _secureSalt() =>
      List<int>.generate(_saltBytes, (_) => Random.secure().nextInt(256));

  Future<List<int>> _derive(String password, List<int> salt, int rounds) async {
    // PBKDF2-HMAC-SHA256, RFC 8018 §5.2. Keep existing account parameters.
    const outputBytes = 32;
    final hmac = Hmac(sha256, utf8.encode(password));
    final first = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
    final result = List<int>.from(first);
    var previous = first;
    for (var i = 1; i < rounds; i++) {
      previous = hmac.convert(previous).bytes;
      for (var byte = 0; byte < outputBytes; byte++) {
        result[byte] ^= previous[byte];
      }
      if (i % 20000 == 0) await Future<void>.delayed(Duration.zero);
    }
    return result;
  }

  Future<bool> _matches(
    String password,
    String salt,
    String expectedHash,
    int rounds,
  ) async {
    final expected = base64Decode(expectedHash);
    final actual = await _derive(password, base64Decode(salt), rounds);
    var difference = expected.length ^ actual.length;
    final maxLength = max(expected.length, actual.length);
    for (var i = 0; i < maxLength; i++) {
      difference |=
          (i < expected.length ? expected[i] : 0) ^
          (i < actual.length ? actual[i] : 0);
    }
    return difference == 0;
  }
}
