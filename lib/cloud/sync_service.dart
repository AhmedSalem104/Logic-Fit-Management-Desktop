import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/local/app_database.dart';
import 'sync_result.dart';

/// Ordered, idempotent, one-way delivery of local outbox operations.
/// Local writes never depend on this service being available.
class SupabaseSyncService {
  SupabaseSyncService(this.db, this.client);

  final AppDatabase db;
  final SupabaseClient client;
  Future<SyncResult>? _inFlight;

  /// Concurrent timer and manual requests must share the same delivery run.
  Future<SyncResult> flush({int batchSize = 50}) =>
      _inFlight ??= _flush(batchSize: batchSize).whenComplete(() {
        _inFlight = null;
      });

  Future<SyncResult> _flush({required int batchSize}) async {
    final now = DateTime.now().toUtc();
    final pending =
        await (db.select(db.syncOutbox)
              ..where((row) => row.state.isNotValue('acknowledged'))
              ..orderBy([(row) => OrderingTerm.asc(row.sequence)])
              ..limit(batchSize))
            .get();
    if (pending.isEmpty) {
      return const SyncResult(
        disposition: SyncDisposition.acknowledged,
        acknowledged: 0,
      );
    }

    var acknowledged = 0;
    try {
      for (final item in pending) {
        // Never skip an earlier blocked or deferred operation: the server
        // requires a contiguous per-device sequence.
        if (item.state != 'pending') {
          return SyncResult(
            disposition: SyncDisposition.permanentFailure,
            acknowledged: acknowledged,
            message: 'The next sync operation requires review.',
          );
        }
        if (item.nextAttemptAt != null && item.nextAttemptAt!.isAfter(now)) {
          return SyncResult(
            disposition: SyncDisposition.retryableFailure,
            acknowledged: acknowledged,
            message: 'The next sync operation is waiting for retry.',
          );
        }
        final response = await client.rpc(
          'apply_sync_operation',
          params: {
            'p_operation_id': item.operationId,
            'p_sequence': item.sequence,
            'p_payload_version': item.payloadVersion,
            'p_payload_json': item.payloadJson,
            'p_payload_hash': item.payloadHash,
          },
        );
        if (response is! Map || response['status'] != 'accepted') {
          await _markFailure(item);
          return SyncResult(
            disposition: SyncDisposition.permanentFailure,
            acknowledged: acknowledged,
            message: 'Cloud rejected operation ${item.operationId}.',
          );
        }
        await db.transaction(() async {
          await (db.update(
            db.syncOutbox,
          )..where((row) => row.operationId.equals(item.operationId))).write(
            SyncOutboxCompanion(
              state: const Value('acknowledged'),
              acknowledgedAt: Value(DateTime.now().toUtc()),
            ),
          );
        });
        acknowledged++;
      }
      return SyncResult(
        disposition: SyncDisposition.acknowledged,
        acknowledged: acknowledged,
      );
    } on PostgrestException catch (error) {
      final currentBatch = pending.skip(acknowledged).toList();
      final permanentCodes = {'42501', '22000', '22023', '23505'};
      if (error.code != null && permanentCodes.contains(error.code)) {
        await _markFailure(currentBatch.first);
        return SyncResult(
          disposition: SyncDisposition.permanentFailure,
          acknowledged: acknowledged,
          message: 'Sync rejected (${error.code}).',
        );
      }
      await _scheduleRetry(currentBatch);
      return SyncResult(
        disposition: SyncDisposition.retryableFailure,
        acknowledged: acknowledged,
        message: 'Sync service error; remaining operations stay queued.',
      );
    } on Object {
      await _scheduleRetry(pending.skip(acknowledged).toList());
      return SyncResult(
        disposition: SyncDisposition.retryableFailure,
        acknowledged: acknowledged,
        message: 'Network or service failure; operations remain queued.',
      );
    }
  }

  Future<void> _markFailure(SyncOutboxData item) async {
    await (db.update(
      db.syncOutbox,
    )..where((row) => row.operationId.equals(item.operationId))).write(
      SyncOutboxCompanion(
        state: const Value('repair_required'),
        attempts: Value(item.attempts + 1),
        nextAttemptAt: const Value(null),
      ),
    );
  }

  Future<void> _scheduleRetry(List<SyncOutboxData> items) async {
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      for (final item in items) {
        final exponent = item.attempts.clamp(0, 10);
        final seconds = (5 * (1 << exponent)).clamp(5, 3600);
        await (db.update(
          db.syncOutbox,
        )..where((row) => row.operationId.equals(item.operationId))).write(
          SyncOutboxCompanion(
            attempts: Value(item.attempts + 1),
            nextAttemptAt: Value(now.add(Duration(seconds: seconds))),
          ),
        );
      }
    });
  }
}
