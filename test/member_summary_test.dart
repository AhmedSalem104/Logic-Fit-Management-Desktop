import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  late AppDatabase db;
  late GymRepository repository;
  late LocalStaffSession owner;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.seedApprovedPlans();
    owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
      username: 'owner.summary',
      displayName: 'Summary Owner',
      password: 'summary-test-passphrase',
    );
    repository = GymRepository(db);
  });

  tearDown(() async => db.close());

  test(
    'member list summary separates current membership and reports balance and freeze quota',
    () async {
      final start = DateTime(2025, 1, 1);
      final now = DateTime.utc(2025, 1, 20, 10);
      final registration = await repository.registerMember(
        actor: owner.id,
        name: 'Sample Member',
        phone: '01012345678',
        registrationDate: start,
        planCode: 'gym_only',
        membershipTypeCode: 'monthly',
        startDate: start,
        now: now,
        initialPaymentMinor: 8000,
        paymentMethod: PaymentMethod.cash,
        collectedAt: now,
      );

      await repository.createFreeze(
        memberId: registration.memberId,
        subscriptionId: registration.subscriptionId,
        startDate: DateTime(2025, 1, 19),
        endDate: DateTime(2025, 1, 20),
        today: now,
        actor: owner.id,
      );

      final rows = await repository.listMemberSummaries(
        businessDate: DateTime(2025, 1, 20),
      );
      final row = rows.single;
      expect(row.member.memberCode, registration.memberCode);
      expect(row.latestSubscription?.id, registration.subscriptionId);
      expect(row.currentSubscription?.id, registration.subscriptionId);
      expect(row.status, 'frozen');
      expect(row.paidMinor, 8000);
      expect(row.outstandingMinor, 27000);
      expect(row.freezesUsed, 1);

      final detail = await repository.getMemberDetails(
        memberId: registration.memberId,
        actor: owner.id,
      );
      expect(detail.subscriptions, hasLength(1));
      expect(detail.payments, hasLength(1));
      expect(detail.freezes, hasLength(1));
    },
  );

  test(
    'profile edits are authorized below the UI and audited with an outbox event',
    () async {
      final memberId = await repository.createMember(
        actor: owner.id,
        memberCode: 'TG-EDIT-1',
        name: 'Before Edit',
        phone: '01000000000',
      );
      final staff = await LocalAuthService(db, iterations: 10).provisionStaff(
        actor: owner,
        username: 'staff.summary',
        displayName: 'Summary Staff',
        password: 'summary-test-passphrase',
        role: StaffRole.staff,
      );

      await expectLater(
        repository.updateMember(
          memberId: memberId,
          actor: staff.id,
          name: 'Unauthorized Edit',
          phone: '01000000001',
        ),
        throwsStateError,
      );
      await repository.updateMember(
        memberId: memberId,
        actor: owner.id,
        name: 'After Edit',
        phone: '01000000001',
        notes: 'updated',
      );
      final member = (await db.select(db.members).getSingle());
      expect(member.name, 'After Edit');
      expect(member.notes, 'updated');
      expect((await db.select(db.auditLogs).get()).last.action, 'update');
      expect((await db.select(db.syncOutbox).get()).length, 2);
    },
  );

  test(
    'member archival and restoration preserve history and require finance permission',
    () async {
      final memberId = await repository.createMember(
        actor: owner.id,
        memberCode: 'TG-RESTORE-1',
        name: 'Archived Member',
        phone: '01000000000',
      );
      final staff = await LocalAuthService(db, iterations: 10).provisionStaff(
        actor: owner,
        username: 'staff.restore',
        displayName: 'Restore Staff',
        password: 'summary-test-passphrase',
        role: StaffRole.staff,
      );
      await repository.archiveMember(
        memberId: memberId,
        actor: owner.id,
        at: DateTime.utc(2025, 1, 2),
      );
      await expectLater(
        repository.restoreMember(
          memberId: memberId,
          actor: staff.id,
          at: DateTime.utc(2025, 1, 3),
        ),
        throwsStateError,
      );
      await repository.restoreMember(
        memberId: memberId,
        actor: owner.id,
        at: DateTime.utc(2025, 1, 3),
      );
      final restored = await (db.select(
        db.members,
      )..where((row) => row.id.equals(memberId))).getSingle();
      expect(restored.archivedAt, isNull);
      expect(
        (await db.select(db.auditLogs).get())
            .map((row) => row.action)
            .where((action) => action != 'auth.bootstrap'),
        [
          'create',
          'branch.access.granted',
          'user.create',
          'archive',
          'restore',
        ],
      );
      expect((await db.select(db.syncOutbox).get()).length, 3);
    },
  );
}
