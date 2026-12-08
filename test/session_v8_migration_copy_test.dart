import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:top_gym_app/data/local/app_database.dart';

void main() {
  final source = Platform.environment['LOGIC_FIT_V7_BACKUP'];
  test(
    'verified real v7 backup copy migrates preserving all old values and pending operations',
    () async {
      final folder = Directory.systemTemp.createTempSync('logic-fit-v8-copy-');
      final path = '${folder.path}/copy.sqlite';
      File(source!).copySync(path);
      Map<String, List<String>> columns = {};
      Map<String, Object?> before = {};
      String digest(sqlite.Database raw, String table, List<String> cols) {
        final rows =
            raw
                .select(
                  'SELECT ${cols.map((c) => '"$c"').join(',')} FROM "$table"',
                )
                .map((r) => jsonEncode(r.values.toList()))
                .toList()
              ..sort();
        return sha256.convert(utf8.encode(jsonEncode(rows))).toString();
      }

      var raw = sqlite.sqlite3.open(path);
      expect(raw.select('PRAGMA user_version').single.values.single, 7);
      for (final table
          in raw
              .select(
                "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
              )
              .map((r) => r['name'] as String)) {
        columns[table] = raw
            .select('PRAGMA table_info("$table")')
            .map((r) => r['name'] as String)
            .toList();
        before[table] = {
          'count': raw.select('SELECT COUNT(*) n FROM "$table"').single['n'],
          'hash': digest(raw, table, columns[table]!),
        };
      }
      raw.close();
      final db = AppDatabase.forTesting(NativeDatabase(File(path)));
      try {
        expect(
          (await db.customSelect('PRAGMA user_version').getSingle())
              .data
              .values
              .single,
          18,
        );
      } finally {
        await db.close();
      }
      raw = sqlite.sqlite3.open(path, mode: sqlite.OpenMode.readOnly);
      final after = <String, Object?>{};
      for (final table in columns.keys) {
        after[table] = {
          'count': raw.select('SELECT COUNT(*) n FROM "$table"').single['n'],
          'hash': digest(raw, table, columns[table]!),
        };
      }
      expect(after, before);
      expect(raw.select('PRAGMA integrity_check').single.values.single, 'ok');
      expect(raw.select('PRAGMA foreign_key_check'), isEmpty);
      final report = {
        'schema_before': 7,
        'schema_after': 18,
        'all_existing_column_values_match': true,
        'tables': after,
        'pending': raw
            .select("SELECT COUNT(*) n FROM sync_outbox WHERE state='pending'")
            .single['n'],
        'copy_path': path,
        'integrity': 'ok',
      };
      raw.close();
      File(
        'dist/.staging/sessions-1.0.34-evidence/migration-copy.json',
      ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));
    },
    skip: source == null
        ? 'Provide LOGIC_FIT_V7_BACKUP pointing only to a verified backup.'
        : false,
  );
}
