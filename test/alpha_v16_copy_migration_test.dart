import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:top_gym_app/data/local/app_database.dart';

void main() {
  final path = Platform.environment['TOP_GYM_ALPHA_V16_MIGRATION_COPY'];

  test(
    'schema v15 disposable copy upgrades to current schema without changing business or outbox data',
    () async {
      final file = File(path!).absolute;
      expect(await file.exists(), isTrue);
      expect(
        file.path.toLowerCase(),
        isNot(
          contains(
            'top-gym-alpha${Platform.pathSeparator}top_gym_alpha.sqlite',
          ),
        ),
        reason: 'Migration checks must never open the live Alpha database.',
      );
      final before = _snapshot(file.path);
      expect(before.version, 15);

      final database = AppDatabase.forTesting(NativeDatabase(file));
      try {
        await database.customSelect('PRAGMA user_version').getSingle();
      } finally {
        await database.close();
      }

      final after = _snapshot(file.path);
      expect(after.version, 18);
      expect(after.integrity, 'ok');
      expect(after.foreignKeys, 0);
      expect(after.rowCounts, before.rowCounts);
      expect(after.money, before.money);
      expect(after.outboxDigest, before.outboxDigest);
      expect(after.outboxPending, before.outboxPending);
      expect(after.newTables, {
        'training_media_files',
        'training_muscle_media',
        'training_exercise_media',
        'training_food_media',
      });
    },
    skip: path == null
        ? 'Set TOP_GYM_ALPHA_V16_MIGRATION_COPY to a disposable v15 DB copy.'
        : false,
  );
}

class _Snapshot {
  const _Snapshot({
    required this.version,
    required this.integrity,
    required this.foreignKeys,
    required this.rowCounts,
    required this.money,
    required this.outboxDigest,
    required this.outboxPending,
    required this.newTables,
  });

  final int version;
  final Object? integrity;
  final int foreignKeys;
  final Map<String, int> rowCounts;
  final Map<String, int> money;
  final String outboxDigest;
  final int outboxPending;
  final Set<String> newTables;
}

_Snapshot _snapshot(String path) {
  final db = sqlite.sqlite3.open(path, mode: sqlite.OpenMode.readOnly);
  try {
    int count(String table) =>
        db.select('SELECT COUNT(*) AS total FROM $table').single['total']
            as int;
    int sum(String table, String column) =>
        db
                .select('SELECT COALESCE(SUM($column), 0) AS total FROM $table')
                .single['total']
            as int;
    final outbox = db.select('''
      SELECT operation_id, entity_id, operation_type, payload_version,
             payload_json, payload_hash, sequence, state, attempts,
             next_attempt_at, created_at, acknowledged_at
      FROM sync_outbox ORDER BY sequence
    ''');
    final canonical = outbox
        .map(
          (row) => [
            row['operation_id'],
            row['entity_id'],
            row['operation_type'],
            row['payload_version'],
            sha256
                .convert(utf8.encode(row['payload_json'] as String))
                .toString(),
            row['payload_hash'],
            row['sequence'],
            row['state'],
            row['attempts'],
            row['next_attempt_at'],
            row['created_at'],
            row['acknowledged_at'],
          ],
        )
        .map(jsonEncode)
        .join('\n');
    final tables = db
        .select("SELECT name FROM sqlite_master WHERE type='table'")
        .map((row) => row['name'] as String)
        .toSet();
    final businessTables = [
      'members',
      'subscriptions',
      'payments',
      'refunds',
      'financial_adjustments',
      'membership_freezes',
      'attendance_visits',
      'audit_logs',
      'sync_outbox',
      'training_muscles',
      'training_exercises',
      'training_foods',
    ];
    return _Snapshot(
      version: db.select('PRAGMA user_version').single.values.first as int,
      integrity: db.select('PRAGMA integrity_check').single.values.first,
      foreignKeys: db.select('PRAGMA foreign_key_check').length,
      rowCounts: {for (final table in businessTables) table: count(table)},
      money: {
        'payments': sum('payments', 'amount_minor'),
        'refunds': sum('refunds', 'amount_minor'),
        'adjustments': sum('financial_adjustments', 'amount_minor'),
      },
      outboxDigest: sha256.convert(utf8.encode(canonical)).toString(),
      outboxPending:
          db
                  .select(
                    "SELECT COUNT(*) AS total FROM sync_outbox WHERE state='pending'",
                  )
                  .single['total']
              as int,
      newTables: tables.intersection({
        'training_media_files',
        'training_muscle_media',
        'training_exercise_media',
        'training_food_media',
      }),
    );
  } finally {
    db.close();
  }
}
