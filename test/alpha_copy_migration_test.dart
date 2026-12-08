import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:top_gym_app/data/local/app_database.dart';

void main() {
  final path = Platform.environment['TOP_GYM_ALPHA_MIGRATION_COPY'];
  test(
    'schema v3 Alpha copy migration preserves rows, balances and snapshots',
    () async {
      final file = File(path!);
      expect(await file.exists(), isTrue);
      expect(file.uri.pathSegments.last, 'top_gym_alpha_migration_copy.sqlite');
      final before = _facts(file.path);
      expect(before['user_version'], 3);
      expect(before['integrity'], 'ok');

      final database = AppDatabase.forTesting(NativeDatabase(file));
      try {
        final membersBefore = await database.select(database.members).get();
        final subscriptionsBefore = await database
            .select(database.subscriptions)
            .get();
        await database.seedApprovedPlans();
        final membersAfter = await database.select(database.members).get();
        final subscriptionsAfter = await database
            .select(database.subscriptions)
            .get();
        expect(membersAfter.map((m) => m.id), membersBefore.map((m) => m.id));
        expect(subscriptionsAfter, hasLength(subscriptionsBefore.length));
        for (var i = 0; i < subscriptionsBefore.length; i++) {
          final old = subscriptionsBefore[i];
          final current = subscriptionsAfter[i];
          expect(current.id, old.id);
          expect(current.memberId, old.memberId);
          expect(current.planId, old.planId);
          expect(current.planNameSnapshot, old.planNameSnapshot);
          expect(current.planCodeSnapshot, old.planCodeSnapshot);
          expect(current.startDate, old.startDate);
          expect(current.endDateInclusive, old.endDateInclusive);
          expect(current.originalPriceMinor, old.originalPriceMinor);
          expect(current.discountType, old.discountType);
          expect(current.discountValue, old.discountValue);
          expect(current.finalPriceMinor, old.finalPriceMinor);
        }
        expect(
          await database.customSelect('PRAGMA foreign_key_check').get(),
          isEmpty,
        );
      } finally {
        await database.close();
      }

      final after = _facts(file.path);
      for (final key in [
        'members',
        'subscriptions',
        'payments',
        'refunds',
        'attendance_visits',
        'sync_outbox',
        'payments_minor',
        'refunds_minor',
      ]) {
        expect(
          after[key],
          before[key],
          reason: '$key changed during migration',
        );
      }
      expect(after['audit_logs'], (before['audit_logs'] as int) + 1);
      expect(after['user_version'], 18);
      expect(after['branch_main_rows'], 1);
      expect(after['member_rows_without_section'], before['members']);
      expect(after['integrity'], 'ok');
    },
    skip: path == null
        ? 'Set TOP_GYM_ALPHA_MIGRATION_COPY to an isolated v3 copy.'
        : false,
  );
}

Map<String, Object?> _facts(String path) {
  final raw = sqlite3.open(path, mode: OpenMode.readOnly);
  try {
    int count(String table) =>
        raw.select('SELECT count(*) AS n FROM $table').single['n'] as int;
    int countWhere(String table, String where) =>
        raw.select('SELECT count(*) AS n FROM $table WHERE $where').single['n']
            as int;
    int sum(String table, String column) =>
        raw
                .select('SELECT coalesce(sum($column), 0) AS n FROM $table')
                .single['n']
            as int;
    final tables = raw
        .select("SELECT name FROM sqlite_master WHERE type = 'table'")
        .map((row) => row['name'] as String)
        .toSet();
    final hasMemberSection = raw
        .select('PRAGMA table_info(members)')
        .any((row) => row['name'] == 'section_id');
    return {
      'user_version': raw.select('PRAGMA user_version').single.values.first,
      'integrity': raw.select('PRAGMA integrity_check').single.values.first,
      'members': count('members'),
      'subscriptions': count('subscriptions'),
      'payments': count('payments'),
      'refunds': count('refunds'),
      'attendance_visits': count('attendance_visits'),
      'audit_logs': count('audit_logs'),
      'sync_outbox': count('sync_outbox'),
      'payments_minor': sum('payments', 'amount_minor'),
      'refunds_minor': sum('refunds', 'amount_minor'),
      'branch_main_rows': tables.contains('branches')
          ? countWhere('branches', "code = 'MAIN'")
          : 0,
      'member_rows_without_section': hasMemberSection
          ? countWhere('members', 'section_id IS NULL')
          : null,
    };
  } finally {
    raw.close();
  }
}
