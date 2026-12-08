import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/features/users_access/data/users_access_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  late AppDatabase db;
  late LocalAuthService auth;
  late LocalStaffSession owner;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    auth = LocalAuthService(db, iterations: 1000);
    owner = await auth.createFirstOwner(
      username: 'owner.one',
      displayName: 'Owner One',
      password: 'owner-password-123',
    );
  });

  tearDown(() => db.close());

  test('creates a scoped employee with audit and non-secret listing', () async {
    final mainBranch = await db.select(db.branches).getSingle();
    final created = await auth.provisionStaff(
      actor: owner,
      username: 'manager.one',
      displayName: 'Branch Manager',
      phone: '01012345678',
      password: 'temporary-password-123',
      role: StaffRole.manager,
      branchIds: [mainBranch.id],
      preferredBranchId: mainBranch.id,
      mustChangePassword: true,
    );

    expect(created.mustChangePassword, isTrue);
    final repository = UsersAccessRepository(db);
    final result = await repository.listAccounts(actorId: owner.id);
    final employee = result.singleWhere(
      (value) => value.account.id == created.id,
    );
    expect(employee.account.username, 'manager.one');
    expect(employee.account.phone, '01012345678');
    expect(employee.account.role, StaffRole.manager.name);
    expect(employee.branches.map((branch) => branch.id), [mainBranch.id]);
    expect(employee.preferredBranchId, mainBranch.id);
    // The presentation projection intentionally contains no password hash,
    // salt, lockout counters, or recovery material.
    expect(employee.account, isNot(isA<LocalStaffAccount>()));

    final search = await repository.searchAccounts(
      actorId: owner.id,
      query: 'Branch Manager',
    );
    expect(search, hasLength(1));
    expect(search.single.id, created.id);
    await expectLater(
      repository.searchAccounts(actorId: created.id, query: 'Branch Manager'),
      throwsStateError,
    );

    final audit = await repository.listUserAudit(actorId: owner.id);
    final createdEvent = audit.singleWhere(
      (entry) => entry.entry.entityId == created.id,
    );
    expect(createdEvent.entry.action, 'user.create');
    expect(
      createdEvent.entry.nextStateJson,
      isNot(contains('temporary-password-123')),
    );
  });

  test(
    'staff photos work on create, employee edit, and own profile locally',
    () async {
      final branch = await db.select(db.branches).getSingle();
      const originalPath = r'C:\LogicFit\profile-photos\staff-original.jpg';
      const revisedPath = r'C:\LogicFit\profile-photos\staff-edited.jpg';
      final outboxBefore = await db.select(db.syncOutbox).get();
      final staff = await auth.provisionStaff(
        actor: owner,
        username: 'staff.photo',
        displayName: 'Photo Staff',
        password: 'staff-photo-password-123',
        role: StaffRole.staff,
        branchIds: [branch.id],
        preferredBranchId: branch.id,
        photoPath: originalPath,
        photoSizeBytes: 96,
      );
      expect(staff.photoPath, originalPath);

      await UsersAccessRepository(db).updateStaff(
        actorId: owner.id,
        targetUserId: staff.id,
        displayName: staff.displayName,
        phone: null,
        role: StaffRole.staff,
        enabled: true,
        branchIds: {branch.id},
        preferredBranchId: branch.id,
        photoChanged: true,
        photoPath: revisedPath,
        photoSizeBytes: 128,
      );
      final listed = (await UsersAccessRepository(db).listAccounts(
        actorId: owner.id,
      )).singleWhere((entry) => entry.account.id == staff.id);
      expect(listed.account.photoPath, revisedPath);

      final signedIn = await auth.authenticate(
        username: staff.username,
        password: 'staff-photo-password-123',
      );
      final ownProfile = await auth.updateOwnProfile(
        actor: signedIn,
        displayName: signedIn.displayName,
        phone: null,
        photoChanged: true,
        photoPath: null,
      );
      expect(ownProfile.photoPath, isNull);
      expect(await auth.currentSession(staff.id), isNotNull);

      final photoAudits = await (db.select(
        db.auditLogs,
      )..where((row) => row.action.equals('user.account.update'))).get();
      expect(photoAudits, hasLength(1));
      expect(photoAudits.single.nextStateJson, contains('photo_present'));
      expect(photoAudits.single.nextStateJson, isNot(contains(originalPath)));
      expect(photoAudits.single.nextStateJson, isNot(contains(revisedPath)));
      expect(await db.select(db.syncOutbox).get(), outboxBefore);

      final forgedStaff = LocalStaffSession(
        id: staff.id,
        username: staff.username,
        displayName: staff.displayName,
        role: StaffRole.owner,
      );
      await expectLater(
        UsersAccessRepository(db).updateStaff(
          actorId: forgedStaff.id,
          targetUserId: staff.id,
          displayName: staff.displayName,
          phone: null,
          role: StaffRole.staff,
          enabled: true,
          branchIds: {branch.id},
          preferredBranchId: branch.id,
          photoChanged: true,
          photoPath: revisedPath,
          photoSizeBytes: 128,
        ),
        throwsStateError,
      );
    },
  );

  test(
    'rechecks actual owner role instead of trusting a forged session',
    () async {
      final staff = await auth.provisionStaff(
        actor: owner,
        username: 'staff.one',
        displayName: 'Staff One',
        password: 'staff-password-123',
        role: StaffRole.staff,
      );
      final forgedOwner = LocalStaffSession(
        id: staff.id,
        username: staff.username,
        displayName: staff.displayName,
        role: StaffRole.owner,
      );

      await expectLater(
        UsersAccessRepository(db).listAccounts(actorId: forgedOwner.id),
        throwsStateError,
      );
      await expectLater(
        auth.provisionStaff(
          actor: forgedOwner,
          username: 'staff.two',
          displayName: 'Staff Two',
          password: 'another-password-123',
          role: StaffRole.staff,
        ),
        throwsStateError,
      );
      expect(await auth.hasAccounts(), isTrue);
      expect(
        await (db.select(
          db.localStaffAccounts,
        )..where((row) => row.username.equals('staff.two'))).getSingleOrNull(),
        equals(null),
      );
    },
  );

  test('user update and its audit commit or roll back together', () async {
    final branch = await db.select(db.branches).getSingle();
    final staff = await auth.provisionStaff(
      actor: owner,
      username: 'staff.one',
      displayName: 'Before Update',
      password: 'staff-password-123',
      role: StaffRole.staff,
      branchIds: [branch.id],
      preferredBranchId: branch.id,
    );
    await db.customStatement('''
      CREATE TRIGGER reject_user_update_audit
      BEFORE INSERT ON audit_logs
      WHEN NEW.action = 'user.account.update'
      BEGIN SELECT RAISE(ABORT, 'audit write rejected'); END
    ''');

    await expectLater(
      UsersAccessRepository(db).updateStaff(
        actorId: owner.id,
        targetUserId: staff.id,
        displayName: 'After Update',
        phone: '01012345678',
        role: StaffRole.manager,
        enabled: true,
        branchIds: {branch.id},
        preferredBranchId: branch.id,
      ),
      throwsA(anything),
    );

    final after = await (db.select(
      db.localStaffAccounts,
    )..where((row) => row.id.equals(staff.id))).getSingle();
    expect(after.displayName, 'Before Update');
    expect(after.phone, equals(null));
    expect(after.role, StaffRole.staff.name);
    final grants = await (db.select(
      db.userBranchAssignments,
    )..where((row) => row.userId.equals(staff.id))).get();
    expect(grants.map((grant) => grant.branchId), [branch.id]);
    final updateAudits = await (db.select(
      db.auditLogs,
    )..where((row) => row.action.equals('user.account.update'))).get();
    expect(updateAudits, isEmpty);
  });

  test(
    'employee edit changes allowed fields without replacing credentials',
    () async {
      final branch = await db.select(db.branches).getSingle();
      final staff = await auth.provisionStaff(
        actor: owner,
        username: 'staff.edit',
        displayName: 'Before Edit',
        password: 'preserved-password-123',
        role: StaffRole.staff,
        branchIds: [branch.id],
        preferredBranchId: branch.id,
      );
      final before = await (db.select(
        db.localStaffAccounts,
      )..where((row) => row.id.equals(staff.id))).getSingle();

      await UsersAccessRepository(db).updateStaff(
        actorId: owner.id,
        targetUserId: staff.id,
        displayName: 'After Edit',
        phone: '01012345678',
        role: StaffRole.manager,
        enabled: true,
        branchIds: {branch.id},
        preferredBranchId: branch.id,
      );

      final after = await (db.select(
        db.localStaffAccounts,
      )..where((row) => row.id.equals(staff.id))).getSingle();
      expect(after.displayName, 'After Edit');
      expect(after.phone, '01012345678');
      expect(after.role, StaffRole.manager.name);
      expect(after.id, before.id);
      expect(after.passwordHash, before.passwordHash);
      expect(after.passwordSalt, before.passwordSalt);
      final event = await (db.select(
        db.auditLogs,
      )..where((row) => row.action.equals('user.account.update'))).getSingle();
      expect(event.priorStateJson, contains(StaffRole.staff.name));
      expect(event.nextStateJson, contains(StaffRole.manager.name));
    },
  );

  test('temporary password reset requires change before normal use', () async {
    final staff = await auth.provisionStaff(
      actor: owner,
      username: 'staff.one',
      displayName: 'Staff One',
      password: 'initial-password-123',
      role: StaffRole.staff,
    );
    final temporary = await auth.resetStaffPassword(
      actor: owner,
      targetUserId: staff.id,
    );
    final temporaryLogin = await auth.authenticate(
      username: 'staff.one',
      password: temporary,
    );
    expect(temporaryLogin.mustChangePassword, isTrue);

    await expectLater(
      auth.changeRequiredPassword(
        userId: staff.id,
        currentPassword: 'wrong-temporary-password',
        newPassword: 'new-password-12345',
      ),
      throwsStateError,
    );
    final updated = await auth.changeRequiredPassword(
      userId: staff.id,
      currentPassword: temporary,
      newPassword: 'new-password-12345',
    );
    expect(updated.mustChangePassword, isFalse);
    final normalLogin = await auth.authenticate(
      username: 'staff.one',
      password: 'new-password-12345',
    );
    expect(normalLogin.mustChangePassword, isFalse);

    final audits = await db.select(db.auditLogs).get();
    final auditText = audits
        .map((entry) => '${entry.priorStateJson} ${entry.nextStateJson}')
        .join(' ');
    expect(auditText, isNot(contains(temporary)));
    expect(auditText, isNot(contains('new-password-12345')));
  });

  test(
    'disabling an employee preserves its history and blocks sign in',
    () async {
      final branch = await db.select(db.branches).getSingle();
      final staff = await auth.provisionStaff(
        actor: owner,
        username: 'staff.one',
        displayName: 'Staff One',
        password: 'staff-password-123',
        role: StaffRole.staff,
        branchIds: [branch.id],
        preferredBranchId: branch.id,
      );
      await UsersAccessRepository(db).updateStaff(
        actorId: owner.id,
        targetUserId: staff.id,
        displayName: staff.displayName,
        phone: null,
        role: StaffRole.staff,
        enabled: false,
        branchIds: {branch.id},
        preferredBranchId: branch.id,
      );

      expect(
        await (db.select(
          db.localStaffAccounts,
        )..where((row) => row.id.equals(staff.id))).getSingleOrNull(),
        isNot(equals(null)),
      );
      await expectLater(
        auth.authenticate(
          username: 'staff.one',
          password: 'staff-password-123',
        ),
        throwsStateError,
      );
    },
  );

  test('every sign in updates last sign-in timestamp', () async {
    final now = DateTime.utc(2026, 11, 26, 10);
    await auth.authenticate(
      username: owner.username,
      password: 'owner-password-123',
      at: now,
    );
    final stored = await (db.select(
      db.localStaffAccounts,
    )..where((row) => row.id.equals(owner.id))).getSingle();
    expect(stored.lastSignInAt!.toUtc(), now);
  });

  test(
    'temporary password verification uses the local lockout policy',
    () async {
      final staff = await auth.provisionStaff(
        actor: owner,
        username: 'staff.one',
        displayName: 'Staff One',
        password: 'initial-password-123',
        role: StaffRole.staff,
        mustChangePassword: true,
      );
      final temporary = await auth.resetStaffPassword(
        actor: owner,
        targetUserId: staff.id,
      );
      final now = DateTime.now().toUtc();
      for (var attempt = 0; attempt < 5; attempt++) {
        await expectLater(
          auth.changeRequiredPassword(
            userId: staff.id,
            currentPassword: 'incorrect-temporary-password',
            newPassword: 'new-password-12345',
            at: now,
          ),
          throwsStateError,
        );
      }
      final locked = await (db.select(
        db.localStaffAccounts,
      )..where((row) => row.id.equals(staff.id))).getSingle();
      expect(locked.failedAttempts, 5);
      expect(locked.lockedUntil, isNot(equals(null)));
      await expectLater(
        auth.changeRequiredPassword(
          userId: staff.id,
          currentPassword: temporary,
          newPassword: 'new-password-12345',
          at: now,
        ),
        throwsStateError,
      );
    },
  );
}
