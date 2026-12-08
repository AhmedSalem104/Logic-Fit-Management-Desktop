import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';

void main() {
  final path = Platform.environment['TOP_GYM_BRANCH_V7_MIGRATION_COPY'];

  test(
    'v6 isolated copy migrates to v7 without changing history or outbox',
    () async {
      final file = File(path!).absolute;
      expect(await file.exists(), isTrue);
      expect(
        file.path.toLowerCase(),
        isNot(contains('top-gym-alpha\\top_gym_alpha.sqlite')),
        reason: 'This test must only open a disposable copy.',
      );
      final before = _snapshot(file.path);
      expect(before.schemaVersion, 6);
      expect(before.outboxCount, greaterThan(0));

      final database = AppDatabase.forTesting(NativeDatabase(file));
      try {
        await database.customSelect('PRAGMA user_version').getSingle();
      } finally {
        await database.close();
      }

      final after = _snapshot(file.path);
      expect(after.schemaVersion, 18);
      expect(after.integrity, 'ok');
      expect(after.foreignKeyViolations, 0);
      expect(
        after.rowCounts['audit_logs'],
        before.rowCounts['audit_logs']! + 1,
      );
      for (final entry in before.rowCounts.entries) {
        if (entry.key == 'audit_logs') continue;
        expect(after.rowCounts[entry.key], entry.value, reason: entry.key);
      }
      expect(after.financialTotalsMinor, before.financialTotalsMinor);
      expect(after.outboxDigest, before.outboxDigest);
      expect(after.outboxCount, before.outboxCount);
      expect(after.outboxPending, before.outboxPending);
      expect(after.mainBranchCount, 1);
      expect(after.branchSections, ['men', 'mixed', 'women']);
      expect(after.branchAssignmentCount, after.localStaffAccounts);
      expect(after.branchScopedRowsMissing, 0);
      expect(after.membersWithSection, 0);
    },
    skip: path == null
        ? 'Set TOP_GYM_BRANCH_V7_MIGRATION_COPY to an isolated v6 copy.'
        : false,
  );
}

class _Snapshot {
  const _Snapshot({
    required this.schemaVersion,
    required this.integrity,
    required this.foreignKeyViolations,
    required this.rowCounts,
    required this.financialTotalsMinor,
    required this.outboxCount,
    required this.outboxPending,
    required this.outboxDigest,
    required this.mainBranchCount,
    required this.branchSections,
    required this.branchAssignmentCount,
    required this.branchScopedRowsMissing,
    required this.membersWithSection,
    required this.localStaffAccounts,
  });

  final int schemaVersion;
  final Object? integrity;
  final int foreignKeyViolations;
  final Map<String, int> rowCounts;
  final Map<String, int> financialTotalsMinor;
  final int outboxCount;
  final int outboxPending;
  final String outboxDigest;
  final int mainBranchCount;
  final List<String> branchSections;
  final int branchAssignmentCount;
  final int branchScopedRowsMissing;
  final int membersWithSection;
  final int localStaffAccounts;
}

_Snapshot _snapshot(String path) {
  final db = sqlite.sqlite3.open(path, mode: sqlite.OpenMode.readOnly);
  try {
    final tables = db
        .select("SELECT name FROM sqlite_master WHERE type = 'table'")
        .map((row) => row['name'] as String)
        .toSet();
    int count(String table) =>
        db.select('SELECT count(*) AS n FROM $table').single['n'] as int;
    int sum(String table, String column) =>
        db
                .select('SELECT coalesce(sum($column), 0) AS n FROM $table')
                .single['n']
            as int;
    int countBy(String table, String where) =>
        db.select('SELECT count(*) AS n FROM $table WHERE $where').single['n']
            as int;

    final rowCounts = {
      for (final table in [
        'members',
        'subscriptions',
        'payments',
        'refunds',
        'financial_adjustments',
        'membership_freezes',
        'attendance_visits',
        'audit_logs',
        'sync_outbox',
        'local_staff_accounts',
        'membership_plans',
        'membership_types',
        'plan_prices',
        'app_settings',
      ])
        table: count(table),
    };
    final outboxRows = db.select('''
      SELECT operation_id, entity_id, operation_type, payload_version,
             payload_json, payload_hash, sequence, state, attempts, next_attempt_at,
             created_at, acknowledged_at
      FROM sync_outbox ORDER BY sequence
    ''');
    final canonicalOutbox = outboxRows
        .map(
          (row) => jsonEncode([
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
          ]),
        )
        .join('\n');
    final hasBranches = tables.contains('branches');
    final memberColumns = db.select('PRAGMA table_info(members)');
    final hasMemberSection = memberColumns.any(
      (row) => row['name'] == 'section_id',
    );
    return _Snapshot(
      schemaVersion:
          db.select('PRAGMA user_version').single.values.first as int,
      integrity: db.select('PRAGMA integrity_check').single.values.first,
      foreignKeyViolations: db.select('PRAGMA foreign_key_check').length,
      rowCounts: rowCounts,
      financialTotalsMinor: {
        'payments': sum('payments', 'amount_minor'),
        'refunds': sum('refunds', 'amount_minor'),
        'adjustments': sum('financial_adjustments', 'amount_minor'),
      },
      outboxCount: outboxRows.length,
      outboxPending: countBy('sync_outbox', "state = 'pending'"),
      outboxDigest: sha256.convert(utf8.encode(canonicalOutbox)).toString(),
      mainBranchCount: hasBranches
          ? countBy(
              'branches',
              "code = 'MAIN' AND id = '${BranchBootstrap.mainId}'",
            )
          : 0,
      branchSections: hasBranches
          ? db
                .select(
                  "SELECT code FROM branch_sections WHERE branch_id = '${BranchBootstrap.mainId}' ORDER BY code",
                )
                .map((row) => row['code'] as String)
                .toList()
          : const [],
      branchAssignmentCount: hasBranches
          ? countBy(
              'user_branch_assignments',
              "branch_id = '${BranchBootstrap.mainId}'",
            )
          : 0,
      branchScopedRowsMissing: hasBranches
          ? [
              'members',
              'subscriptions',
              'payments',
              'refunds',
              'financial_adjustments',
              'membership_freezes',
              'attendance_visits',
              'audit_logs',
              'sync_outbox',
            ].fold<int>(
              0,
              (total, table) => total + countBy(table, 'branch_id IS NULL'),
            )
          : -1,
      membersWithSection: hasMemberSection
          ? countBy('members', 'section_id IS NOT NULL')
          : -1,
      localStaffAccounts: count('local_staff_accounts'),
    );
  } finally {
    db.close();
  }
}
