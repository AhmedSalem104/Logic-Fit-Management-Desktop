import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/phone_validation_service.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  late AppDatabase database;
  late GymRepository repository;
  late LocalStaffSession owner;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.seedApprovedPlans();
    owner = await LocalAuthService(database, iterations: 1000).createFirstOwner(
      username: 'owner.unique-phone',
      displayName: 'Unique Phone Owner',
      password: 'unique-phone-test-passphrase',
    );
    repository = GymRepository(database);
  });

  tearDown(() => database.close());

  test(
    'invalid phone is rejected below UI and does not create records',
    () async {
      final auditBefore = await database.select(database.auditLogs).get();
      for (final phone in [
        '010123',
        '010123456789',
        '010x12345678',
        '01312345678',
        '+966501234567',
      ]) {
        await expectLater(
          repository.registerMember(
            actor: owner.id,
            name: 'Invalid phone',
            phone: phone,
            registrationDate: DateTime(2026, 11, 22),
            planCode: 'gym_only',
            membershipTypeCode: 'monthly',
            startDate: DateTime(2026, 11, 22),
            now: DateTime.utc(2026, 11, 22),
          ),
          throwsA(isA<InvalidMemberPhoneException>()),
        );
      }
      expect(await database.select(database.members).get(), isEmpty);
      expect(await database.select(database.subscriptions).get(), isEmpty);
      expect(await database.select(database.auditLogs).get(), auditBefore);
      expect(await database.select(database.syncOutbox).get(), isEmpty);
    },
  );

  test(
    'legacy phone can remain unchanged while its profile is edited',
    () async {
      final id = await repository.createMember(
        actor: owner.id,
        memberCode: 'TG-LEGACY',
        name: 'Legacy phone',
        phone: '01012345678',
      );
      await database.customStatement(
        'UPDATE members SET phone = ? WHERE id = ?',
        ['0100', id],
      );
      await repository.updateMember(
        memberId: id,
        actor: owner.id,
        name: 'Updated',
        phone: '0100',
      );
      await expectLater(
        repository.updateMember(
          memberId: id,
          actor: owner.id,
          name: 'Updated',
          phone: '01001',
        ),
        throwsA(isA<InvalidMemberPhoneException>()),
      );
      final member = await (database.select(
        database.members,
      )..where((m) => m.id.equals(id))).getSingle();
      expect(member.phone, '0100');
      expect(member.name, 'Updated');
    },
  );

  test('archived member retains its phone reservation', () async {
    final id = await repository.createMember(
      actor: owner.id,
      memberCode: 'TG-ARCHIVED-PHONE',
      name: 'Archived phone',
      phone: '01512345678',
    );
    await repository.archiveMember(
      memberId: id,
      actor: owner.id,
      at: DateTime.now(),
    );
    await expectLater(
      repository.createMember(
        actor: owner.id,
        memberCode: 'TG-ANOTHER',
        name: 'Another',
        phone: '+20 15 1234 5678',
      ),
      throwsA(isA<DuplicateMemberPhoneException>()),
    );
  });

  test(
    'member deletion requires authorization and rolls back if outbox fails',
    () async {
      final id = await repository.createMember(
        actor: owner.id,
        memberCode: 'TG-SOFT-DELETE',
        name: 'Retained member',
        phone: '01512345678',
      );
      final staff = await LocalAuthService(database, iterations: 1000)
          .provisionStaff(
            actor: owner,
            username: 'staff.soft-delete',
            displayName: 'Test staff',
            password: 'soft-delete-password',
            role: StaffRole.staff,
          );
      final auditCount =
          (await database.select(database.auditLogs).get()).length;
      final outboxCount =
          (await database.select(database.syncOutbox).get()).length;
      await expectLater(
        repository.archiveMember(
          memberId: id,
          actor: staff.id,
          at: DateTime.now(),
        ),
        throwsA(isA<StateError>()),
      );
      await database.customStatement(
        "CREATE TRIGGER reject_archive_outbox BEFORE INSERT ON sync_outbox WHEN NEW.operation_type = 'member.archive' BEGIN SELECT RAISE(ABORT, 'outbox failure'); END",
      );
      await expectLater(
        repository.archiveMember(
          memberId: id,
          actor: owner.id,
          at: DateTime.now(),
        ),
        throwsA(anything),
      );
      final member = await (database.select(
        database.members,
      )..where((m) => m.id.equals(id))).getSingle();
      expect(member.archivedAt, isNull);
      expect(
        (await database.select(database.auditLogs).get()).length,
        auditCount,
      );
      expect(
        (await database.select(database.syncOutbox).get()).length,
        outboxCount,
      );
    },
  );

  test(
    'creation rejects duplicate Egyptian phones across formatting and digits',
    () async {
      await repository.createMember(
        actor: owner.id,
        memberCode: 'TG-PHONE-1',
        name: 'First Member',
        phone: '010 1234 5678',
      );

      await expectLater(
        repository.createMember(
          actor: owner.id,
          memberCode: 'TG-PHONE-2',
          name: 'Duplicate Member',
          phone: '٠١٠-١٢٣٤-٥٦٧٨',
        ),
        throwsA(isA<DuplicateMemberPhoneException>()),
      );
      await expectLater(
        repository.createMember(
          actor: owner.id,
          memberCode: 'TG-PHONE-3',
          name: 'International Duplicate',
          phone: '+20 10 1234 5678',
        ),
        throwsA(isA<DuplicateMemberPhoneException>()),
      );
      expect(await database.select(database.members).get(), hasLength(1));
    },
  );

  test(
    'concurrent registrations cannot commit the same normalized phone',
    () async {
      final attempts = await Future.wait([
        repository
            .createMember(
              actor: owner.id,
              memberCode: 'TG-PHONE-RACE-1',
              name: 'Concurrent One',
              phone: '010 5555 1212',
            )
            .then<Object>((_) => 'created')
            .catchError((Object error) => error),
        repository
            .createMember(
              actor: owner.id,
              memberCode: 'TG-PHONE-RACE-2',
              name: 'Concurrent Two',
              phone: '+20 10 5555 1212',
            )
            .then<Object>((_) => 'created')
            .catchError((Object error) => error),
      ]);

      expect(attempts.where((result) => result == 'created'), hasLength(1));
      expect(attempts.whereType<DuplicateMemberPhoneException>(), hasLength(1));
      expect(await database.select(database.members).get(), hasLength(1));
    },
  );

  test(
    'profile update rejects another members phone and leaves data unchanged',
    () async {
      final firstId = await repository.createMember(
        actor: owner.id,
        memberCode: 'TG-PHONE-4',
        name: 'First Member',
        phone: '01012345678',
      );
      final secondId = await repository.createMember(
        actor: owner.id,
        memberCode: 'TG-PHONE-5',
        name: 'Second Member',
        phone: '01098765432',
      );

      await expectLater(
        repository.updateMember(
          memberId: secondId,
          actor: owner.id,
          name: 'Second Member Updated',
          phone: '00201012345678',
          notes: null,
        ),
        throwsA(isA<DuplicateMemberPhoneException>()),
      );

      await repository.updateMember(
        memberId: firstId,
        actor: owner.id,
        name: 'First Member Updated',
        phone: '01012345678',
        notes: 'profile only',
      );
      final first = await (database.select(
        database.members,
      )..where((member) => member.id.equals(firstId))).getSingle();
      final second = await (database.select(
        database.members,
      )..where((member) => member.id.equals(secondId))).getSingle();
      expect(first.name, 'First Member Updated');
      expect(first.phone, '01012345678');
      expect(second.phone, '01098765432');
    },
  );

  test(
    'duplicate registration rolls back member, subscription, audit and outbox',
    () async {
      await repository.createMember(
        actor: owner.id,
        memberCode: 'TG-PHONE-6',
        name: 'Existing Member',
        phone: '01011223344',
      );
      final beforeAudit = await database.select(database.auditLogs).get();
      final beforeOutbox = await database.select(database.syncOutbox).get();

      await expectLater(
        repository.registerMember(
          actor: owner.id,
          name: 'Repeated Phone Registration',
          phone: '+20 1011 223344',
          registrationDate: DateTime(2026, 11, 22),
          planCode: 'gym_only',
          membershipTypeCode: 'monthly',
          startDate: DateTime(2026, 11, 22),
          now: DateTime.utc(2026, 11, 22),
        ),
        throwsA(isA<DuplicateMemberPhoneException>()),
      );

      expect(await database.select(database.members).get(), hasLength(1));
      expect(await database.select(database.subscriptions).get(), isEmpty);
      expect(await database.select(database.auditLogs).get(), beforeAudit);
      expect(await database.select(database.syncOutbox).get(), beforeOutbox);
    },
  );
}
