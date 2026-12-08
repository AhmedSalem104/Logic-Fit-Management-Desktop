import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:top_gym_app/cloud/sync_result.dart';
import 'package:top_gym_app/cloud/sync_service.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  late AppDatabase db;
  late SupabaseSyncService service;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final owner = await LocalAuthService(db, iterations: 1000).createFirstOwner(
      username: 'ordering.owner',
      displayName: 'Ordering Owner',
      password: 'test-only-ordering-password',
    );
    final repository = GymRepository(db);
    for (var i = 1; i <= 2; i++) {
      await repository.createMember(
        actor: owner.id,
        memberCode: 'ORDER-$i',
        name: 'Member $i',
        phone: '0100000000$i',
      );
    }
    // No request should reach this closed loopback port in these tests.
    service = SupabaseSyncService(
      db,
      SupabaseClient('http://127.0.0.1:9', 'test'),
    );
  });

  tearDown(() => db.close());

  test('deferred earliest operation blocks later ready operations', () async {
    final items = await (db.select(
      db.syncOutbox,
    )..orderBy([(t) => OrderingTerm.asc(t.sequence)])).get();
    await (db.update(
      db.syncOutbox,
    )..where((row) => row.operationId.equals(items.first.operationId))).write(
      SyncOutboxCompanion(
        nextAttemptAt: Value(
          DateTime.now().toUtc().add(const Duration(hours: 1)),
        ),
      ),
    );

    final first = service.flush();
    final overlapping = service.flush();
    expect(identical(first, overlapping), isTrue);
    final result = await first;
    expect(result.disposition, SyncDisposition.retryableFailure);
    expect(result.acknowledged, 0);
    final after = await db.select(db.syncOutbox).get();
    expect(after.map((row) => row.state), everyElement('pending'));
    expect(after.map((row) => row.attempts), everyElement(0));
  });

  test('operation requiring repair blocks later ready operations', () async {
    final items = await (db.select(
      db.syncOutbox,
    )..orderBy([(t) => OrderingTerm.asc(t.sequence)])).get();
    await (db.update(db.syncOutbox)
          ..where((row) => row.operationId.equals(items.first.operationId)))
        .write(const SyncOutboxCompanion(state: Value('repair_required')));

    final result = await service.flush();
    expect(result.disposition, SyncDisposition.permanentFailure);
    expect(result.acknowledged, 0);
    final after = await (db.select(
      db.syncOutbox,
    )..orderBy([(t) => OrderingTerm.asc(t.sequence)])).get();
    expect(after.first.state, 'repair_required');
    expect(after.last.state, 'pending');
    expect(after.last.attempts, 0);
  });
}
