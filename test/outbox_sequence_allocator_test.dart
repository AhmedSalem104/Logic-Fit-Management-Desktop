import 'package:drift/native.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  late AppDatabase db;
  late GymRepository repository;
  late String actor;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.seedApprovedPlans();
    actor = (await LocalAuthService(db, iterations: 10).createFirstOwner(
      username: 'outbox.owner',
      displayName: 'Outbox Owner',
      password: 'test-only-outbox-password',
    )).id;
    repository = GymRepository(db);
  });

  tearDown(() => db.close());

  test('recovers a stale sequence cursor before creating a member', () async {
    final existing = await db.select(db.syncOutbox).get();
    expect(existing, isEmpty);
    await db
        .into(db.appSettings)
        .insert(
          AppSettingsCompanion.insert(key: 'outbox_sequence', value: '118'),
        );
    for (final sequence in [119, 120]) {
      await db
          .into(db.syncOutbox)
          .insert(
            SyncOutboxCompanion.insert(
              operationId: 'existing-$sequence',
              entityId: 'existing-entity-$sequence',
              operationType: 'test.existing',
              payloadJson: '{}',
              payloadHash: 'test-hash-$sequence',
              sequence: sequence,
              createdAt: DateTime.utc(2026, 1, 1),
            ),
          );
    }

    final registration = await repository.registerMember(
      actor: actor,
      name: 'Recovered Member',
      phone: '01000000119',
      registrationDate: DateTime.utc(2026, 1, 1),
      planCode: 'gym_only',
      membershipTypeCode: 'monthly',
      startDate: DateTime.utc(2026, 1, 1),
      now: DateTime.utc(2026, 1, 1),
    );

    final member = await (db.select(
      db.members,
    )..where((row) => row.id.equals(registration.memberId))).getSingleOrNull();
    expect(member, isNotNull);
    final rows = await (db.select(
      db.syncOutbox,
    )..orderBy([(row) => OrderingTerm.asc(row.sequence)])).get();
    expect(rows.map((row) => row.sequence), [119, 120, 121, 122]);
    expect(rows.map((row) => row.sequence).toSet(), hasLength(4));
    expect(rows.skip(2).map((row) => row.operationType), [
      'member.create',
      'subscription.create',
    ]);
    final cursor = await (db.select(
      db.appSettings,
    )..where((row) => row.key.equals('outbox_sequence'))).getSingle();
    expect(cursor.value, '122');
  });

  test(
    'concurrent member writes reserve distinct increasing sequences',
    () async {
      const writes = 12;
      final baseline = (await db.select(db.syncOutbox).get())
          .map((row) => row.sequence)
          .fold<int>(0, (max, value) => value > max ? value : max);

      await Future.wait([
        for (var i = 0; i < writes; i++)
          repository.createMember(
            actor: actor,
            memberCode: 'TG-CONCURRENT-$i',
            name: 'Concurrent Member $i',
            phone: '01010000${i.toString().padLeft(3, '0')}',
          ),
      ]);

      final sequences =
          (await db.select(db.syncOutbox).get())
              .map((row) => row.sequence)
              .toList()
            ..sort();
      expect(sequences, [for (var i = 1; i <= writes; i++) baseline + i]);
      expect(await db.select(db.members).get(), hasLength(writes));
    },
  );
}
