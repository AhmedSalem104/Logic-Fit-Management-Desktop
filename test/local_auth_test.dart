import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  late AppDatabase db;
  late LocalAuthService auth;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    auth = LocalAuthService(db, iterations: 1000);
  });

  tearDown(() => db.close());

  test(
    'first local account is owner; credentials are salted verifiers',
    () async {
      final owner = await auth.createFirstOwner(
        username: 'owner.one',
        displayName: 'Owner',
        password: 'a-long-passphrase-01',
      );
      expect(owner.role, StaffRole.owner);
      final stored = await db.select(db.localStaffAccounts).getSingle();
      expect(stored.passwordHash, isNot('a-long-passphrase-01'));
      expect(stored.passwordSalt, isNotEmpty);

      final login = await auth.authenticate(
        username: 'OWNER.ONE',
        password: 'a-long-passphrase-01',
      );
      expect(login.id, owner.id);
      expect(login.role, StaffRole.owner);
    },
  );

  test(
    'verifies an existing PBKDF2-SHA256 account without rehashing it',
    () async {
      final owner = await auth.createFirstOwner(
        username: 'owner.one',
        displayName: 'Owner',
        password: 'a-long-passphrase-01',
      );
      await (db.update(
        db.localStaffAccounts,
      )..where((row) => row.id.equals(owner.id))).write(
        const LocalStaffAccountsCompanion(
          passwordSalt: Value('AAECAw=='),
          passwordHash: Value('L0Wu8IQv36PJJAbkfZKUrVgivohSERgcFWgH8ho7N+E='),
          hashIterations: Value(2),
        ),
      );

      final login = await auth.authenticate(
        username: 'owner.one',
        password: 'legacy-password',
      );
      expect(login.id, owner.id);
      expect(
        (await db.select(db.localStaffAccounts).getSingle()).passwordHash,
        'L0Wu8IQv36PJJAbkfZKUrVgivohSERgcFWgH8ho7N+E=',
      );
      expect(base64Decode('AAECAw=='), [0, 1, 2, 3]);
    },
  );

  test('concurrent first-owner setup creates only one audited owner', () async {
    final attempts = await Future.wait([
      for (final suffix in ['one', 'two'])
        auth
            .createFirstOwner(
              username: 'owner.$suffix',
              displayName: 'Owner $suffix',
              password: 'first-owner-password-123',
            )
            .then((_) => true, onError: (_) => false),
    ]);
    expect(attempts.where((created) => created), hasLength(1));
    final accounts = await db.select(db.localStaffAccounts).get();
    expect(accounts, hasLength(1));
    expect(accounts.single.role, StaffRole.owner.name);
    final bootstraps = await (db.select(
      db.auditLogs,
    )..where((entry) => entry.action.equals('auth.bootstrap'))).get();
    expect(bootstraps, hasLength(1));
  });

  test(
    'bad password increments lockout and a fifth failure locks account',
    () async {
      await auth.createFirstOwner(
        username: 'owner.one',
        displayName: 'Owner',
        password: 'a-long-passphrase-01',
      );
      final now = DateTime.utc(2026, 11, 21);
      for (var i = 0; i < 5; i++) {
        await expectLater(
          auth.authenticate(
            username: 'owner.one',
            password: 'wrong-password',
            at: now,
          ),
          throwsStateError,
        );
      }
      final stored = await db.select(db.localStaffAccounts).getSingle();
      expect(stored.failedAttempts, 5);
      expect(stored.lockedUntil!.toUtc(), now.add(const Duration(minutes: 15)));
      await expectLater(
        auth.authenticate(
          username: 'owner.one',
          password: 'a-long-passphrase-01',
          at: now,
        ),
        throwsStateError,
      );
    },
  );

  test(
    'only owner can provision staff; staff role cannot manage finance',
    () async {
      final owner = await auth.createFirstOwner(
        username: 'owner.one',
        displayName: 'Owner',
        password: 'a-long-passphrase-01',
      );
      final staff = await auth.provisionStaff(
        actor: owner,
        username: 'staff.one',
        displayName: 'Staff',
        password: 'another-long-passphrase',
        role: StaffRole.staff,
      );
      expect(staff.role.canManageFinance, isFalse);
      expect(staff.role.canManageStaff, isFalse);
      await expectLater(
        auth.provisionStaff(
          actor: staff,
          username: 'staff.two',
          displayName: 'Staff Two',
          password: 'another-long-passphrase',
          role: StaffRole.staff,
        ),
        throwsStateError,
      );
    },
  );
}
