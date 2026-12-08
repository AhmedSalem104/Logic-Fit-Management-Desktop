import 'app_database.dart';

/// Reserves the next device-wide outbox sequence from both the durable cursor
/// and the rows already present in SQLite. The upsert is one atomic write, so
/// a stale cursor can never reuse a sequence that is already in the outbox.
///
/// Call this from the same transaction that writes the business change and
/// its outbox row, so a failed mutation rolls the cursor back as well.
Future<int> allocateOutboxSequence(AppDatabase db) async {
  await db.customStatement('''
    INSERT INTO app_settings(key, value)
    VALUES (
      'outbox_sequence',
      CAST(COALESCE((SELECT MAX(sequence) FROM sync_outbox), 0) + 1 AS TEXT)
    )
    ON CONFLICT(key) DO UPDATE SET value = CAST(
      MAX(
        COALESCE(CAST(app_settings.value AS INTEGER), 0),
        COALESCE((SELECT MAX(sequence) FROM sync_outbox), 0)
      ) + 1 AS TEXT
    )
  ''');
  final row = await db
      .customSelect(
        "SELECT value FROM app_settings WHERE key = 'outbox_sequence'",
      )
      .getSingle();
  final sequence = int.tryParse(row.read<String>('value'));
  if (sequence == null || sequence <= 0) {
    throw StateError('Could not reserve a local operation sequence.');
  }
  return sequence;
}
