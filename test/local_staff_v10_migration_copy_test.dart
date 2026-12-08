import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:top_gym_app/data/local/app_database.dart';

void main() {
  final path = Platform.environment['TOP_GYM_USERS_V10_MIGRATION_COPY'];

  test(
    'schema v9 copy upgrades through v11 without changing data or outbox',
    () async {
      final file = File(path!).absolute;
      expect(await file.exists(), isTrue);
      expect(
        file.path.toLowerCase(),
        isNot(contains('top-gym-alpha\\top_gym_alpha.sqlite')),
        reason: 'The test may only open a disposable backup copy.',
      );
      final before = _migrationSnapshot(file.path);
      expect(before.version, 9);
      expect(before.accounts, greaterThan(0));

      final copy = AppDatabase.forTesting(NativeDatabase(file));
      try {
        await copy.customSelect('PRAGMA user_version').getSingle();
        final columns = await copy
            .customSelect('PRAGMA table_info(local_staff_accounts)')
            .get();
        final names = columns.map((row) => row.read<String>('name')).toSet();
        expect(
          names,
          containsAll(['phone', 'must_change_password', 'last_sign_in_at']),
        );
        final migratedOwner = await copy
            .customSelect(
              'SELECT phone, must_change_password, last_sign_in_at FROM local_staff_accounts LIMIT 1',
            )
            .getSingle();
        expect(migratedOwner.read<String?>('phone'), isNull);
        expect(migratedOwner.read<bool>('must_change_password'), isFalse);
        expect(migratedOwner.read<DateTime?>('last_sign_in_at'), isNull);
      } finally {
        await copy.close();
      }

      final after = _migrationSnapshot(file.path);
      expect(after.version, 18);
      expect(after.integrity, 'ok');
      expect(after.foreignKeyViolations, 0);
      expect(after.accounts, before.accounts);
      expect(after.outboxCount, before.outboxCount);
      expect(after.outboxPending, before.outboxPending);
      expect(after.outboxDigest, before.outboxDigest);
      expect(after.members, before.members);
      expect(after.subscriptions, before.subscriptions);
      expect(after.paymentsMinor, before.paymentsMinor);
      expect(after.refundsMinor, before.refundsMinor);
    },
    skip: path == null
        ? 'Set TOP_GYM_USERS_V10_MIGRATION_COPY to a disposable v9 database copy.'
        : false,
  );
}

class _MigrationSnapshot {
  const _MigrationSnapshot({
    required this.version,
    required this.integrity,
    required this.foreignKeyViolations,
    required this.accounts,
    required this.members,
    required this.subscriptions,
    required this.paymentsMinor,
    required this.refundsMinor,
    required this.outboxCount,
    required this.outboxPending,
    required this.outboxDigest,
  });

  final int version;
  final Object? integrity;
  final int foreignKeyViolations;
  final int accounts;
  final int members;
  final int subscriptions;
  final int paymentsMinor;
  final int refundsMinor;
  final int outboxCount;
  final int outboxPending;
  final String outboxDigest;
}

_MigrationSnapshot _migrationSnapshot(String path) {
  final db = sqlite.sqlite3.open(path, mode: sqlite.OpenMode.readOnly);
  try {
    int count(String table) =>
        db.select('SELECT COUNT(*) AS n FROM $table').single['n'] as int;
    int sum(String table, String column) =>
        db
                .select('SELECT COALESCE(SUM($column), 0) AS n FROM $table')
                .single['n']
            as int;
    final rows = db.select('''
      SELECT operation_id, entity_id, operation_type, payload_hash, sequence,
             state, attempts, next_attempt_at, created_at, acknowledged_at
      FROM sync_outbox ORDER BY sequence
    ''');
    final digest = rows.map((row) => row.values.join('|')).join('\n');
    return _MigrationSnapshot(
      version: db.select('PRAGMA user_version').single.values.first as int,
      integrity: db.select('PRAGMA integrity_check').single.values.first,
      foreignKeyViolations: db.select('PRAGMA foreign_key_check').length,
      accounts: count('local_staff_accounts'),
      members: count('members'),
      subscriptions: count('subscriptions'),
      paymentsMinor: sum('payments', 'amount_minor'),
      refundsMinor: sum('refunds', 'amount_minor'),
      outboxCount: count('sync_outbox'),
      outboxPending:
          db
                  .select(
                    "SELECT COUNT(*) AS n FROM sync_outbox WHERE state = 'pending'",
                  )
                  .single['n']
              as int,
      outboxDigest: digest,
    );
  } finally {
    db.close();
  }
}
