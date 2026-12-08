import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  test('only an authorized local owner can requeue a repair event', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.seedApprovedPlans();
    final owner = await LocalAuthService(db, iterations: 1000).createFirstOwner(
      username: 'sync.repair.owner',
      displayName: 'Sync Repair Owner',
      password: 'sync-repair-test-password',
    );
    final repo = GymRepository(db);
    await repo.createMember(
      actor: owner.id,
      memberCode: 'TG-REPAIR-1',
      name: 'Repair Test Member',
      phone: '01012345678',
    );
    final operation = (await db.select(db.syncOutbox).getSingle());
    await (db.update(
      db.syncOutbox,
    )..where((row) => row.operationId.equals(operation.operationId))).write(
      SyncOutboxCompanion(
        state: const Value('repair_required'),
        attempts: const Value(4),
        nextAttemptAt: Value(DateTime.now().toUtc()),
      ),
    );

    await expectLater(
      repo.requeueRepairRequiredOutbox(actor: 'missing-account'),
      throwsStateError,
    );
    expect(
      (await db.select(db.syncOutbox).getSingle()).state,
      'repair_required',
    );

    expect(await repo.requeueRepairRequiredOutbox(actor: owner.id), 1);
    final queued = await db.select(db.syncOutbox).getSingle();
    expect(queued.state, 'pending');
    expect(queued.attempts, 0);
    expect(queued.nextAttemptAt, isNull);
    expect(queued.acknowledgedAt, isNull);
    final retries = await (db.select(
      db.auditLogs,
    )..where((row) => row.action.equals('retry'))).get();
    expect(retries, hasLength(1));
    expect(retries.single.actorId, owner.id);
    expect(retries.single.entityId, operation.operationId);

    expect(await repo.requeueRepairRequiredOutbox(actor: owner.id), 0);
    expect(
      (await db.select(db.auditLogs).get()).where(
        (row) => row.action != 'auth.bootstrap',
      ),
      hasLength(2),
    );
  });
}
