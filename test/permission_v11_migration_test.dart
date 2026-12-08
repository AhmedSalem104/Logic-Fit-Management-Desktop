import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  test(
    'v10 database copy upgrades to v11 preserving staff, members and outbox',
    () async {
      final directory = await Directory.systemTemp.createTemp('logic_fit-v11-');
      final file = File(
        '${directory.path}${Platform.pathSeparator}migration.sqlite',
      );
      try {
        final source = AppDatabase.forTesting(NativeDatabase(file));
        final auth = LocalAuthService(source, iterations: 1000);
        final owner = await auth.createFirstOwner(
          username: 'owner.migrate',
          displayName: 'Migration Owner',
          password: 'owner-password-123',
        );
        final ownerId = owner.id;
        await GymRepository(source, actorId: owner.id).createMember(
          actor: owner.id,
          memberCode: 'MEM-MIGRATION',
          name: 'Migration Member',
          phone: '01012345678',
        );
        final accountsBefore = await source
            .select(source.localStaffAccounts)
            .get();
        final membersBefore = await source.select(source.members).get();
        final outboxBefore = await source.select(source.syncOutbox).get();
        final outboxDigestBefore = outboxBefore
            .map((row) => '${row.operationId}:${row.state}:${row.payloadHash}')
            .toList();
        await source.close();

        final legacy = sqlite.sqlite3.open(file.path);
        legacy.execute('DROP TABLE user_permission_overrides');
        legacy.execute('PRAGMA user_version = 10');
        legacy.close();

        final upgraded = AppDatabase.forTesting(NativeDatabase(file));
        try {
          await upgraded.customSelect('PRAGMA user_version').getSingle();
          final table = await upgraded
              .customSelect(
                "SELECT name FROM sqlite_master WHERE type='table' AND name='user_permission_overrides'",
              )
              .getSingleOrNull();
          expect(table, isNotNull);
          expect(
            await upgraded.select(upgraded.localStaffAccounts).get(),
            hasLength(accountsBefore.length),
          );
          expect(
            await upgraded.select(upgraded.members).get(),
            hasLength(membersBefore.length),
          );
          final outboxAfter = await upgraded.select(upgraded.syncOutbox).get();
          expect(outboxAfter, hasLength(outboxBefore.length));
          expect(
            outboxAfter
                .map(
                  (row) => '${row.operationId}:${row.state}:${row.payloadHash}',
                )
                .toList(),
            outboxDigestBefore,
          );
          expect(
            await (upgraded.select(upgraded.members)
                  ..where((m) => m.memberCode.equals('MEM-MIGRATION')))
                .getSingle()
                .then((m) => m.name),
            'Migration Member',
          );
          expect(
            await upgraded.customSelect('PRAGMA foreign_key_check').get(),
            isEmpty,
          );
          expect(
            await upgraded
                .customSelect(
                  'SELECT id FROM local_staff_accounts WHERE id = ?',
                  variables: [Variable.withString(ownerId)],
                )
                .getSingleOrNull(),
            isNotNull,
          );
        } finally {
          await upgraded.close();
        }

        final check = sqlite.sqlite3.open(
          file.path,
          mode: sqlite.OpenMode.readOnly,
        );
        try {
          expect(check.select('PRAGMA user_version').single.values.first, 18);
          expect(
            check.select('PRAGMA integrity_check').single.values.first,
            'ok',
          );
          expect(check.select('PRAGMA foreign_key_check'), isEmpty);
        } finally {
          check.close();
        }
      } finally {
        await directory.delete(recursive: true);
      }
    },
  );

  final migrationCopyPath =
      Platform.environment['TOP_GYM_ALPHA_V11_MIGRATION_COPY'];
  test(
    'actual v10 backup copy upgrades to v11 preserving financial and outbox state',
    () async {
      final file = File(migrationCopyPath!).absolute;
      expect(await file.exists(), isTrue);
      expect(
        file.path.toLowerCase(),
        isNot(contains('top-gym-alpha\\top_gym_alpha.sqlite')),
        reason: 'Only a disposable copy may be migrated by this test.',
      );
      final before = _snapshot(file.path);
      expect(before.version, 10);
      expect(before.integrity, 'ok');

      final upgraded = AppDatabase.forTesting(NativeDatabase(file));
      try {
        await upgraded.customSelect('PRAGMA user_version').getSingle();
        final overrideTable = await upgraded
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type='table' AND name='user_permission_overrides'",
            )
            .getSingleOrNull();
        expect(overrideTable, isNotNull);
      } finally {
        await upgraded.close();
      }

      final after = _snapshot(file.path);
      expect(after.version, 18);
      expect(after.integrity, 'ok');
      expect(after.foreignKeyViolations, 0);
      expect(after.accounts, before.accounts);
      expect(after.members, before.members);
      expect(after.subscriptions, before.subscriptions);
      expect(after.paymentsMinor, before.paymentsMinor);
      expect(after.refundsMinor, before.refundsMinor);
      expect(after.auditLogs, before.auditLogs);
      expect(after.outboxCount, before.outboxCount);
      expect(after.outboxPending, before.outboxPending);
      expect(after.outboxDigest, before.outboxDigest);
    },
    skip: migrationCopyPath == null
        ? 'Set TOP_GYM_ALPHA_V11_MIGRATION_COPY to a disposable v10 backup copy.'
        : false,
  );
}

class _Snapshot {
  const _Snapshot({
    required this.version,
    required this.integrity,
    required this.foreignKeyViolations,
    required this.accounts,
    required this.members,
    required this.subscriptions,
    required this.paymentsMinor,
    required this.refundsMinor,
    required this.auditLogs,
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
  final int auditLogs;
  final int outboxCount;
  final int outboxPending;
  final String outboxDigest;
}

_Snapshot _snapshot(String path) {
  final db = sqlite.sqlite3.open(path, mode: sqlite.OpenMode.readOnly);
  try {
    int count(String table) =>
        db.select('SELECT count(*) AS n FROM $table').single['n'] as int;
    int sum(String table, String column) =>
        db
                .select('SELECT coalesce(sum($column),0) AS n FROM $table')
                .single['n']
            as int;
    final outbox = db
        .select('''
      SELECT operation_id,state,payload_hash FROM sync_outbox ORDER BY sequence
    ''')
        .map((row) => row.values.toList())
        .toList();
    return _Snapshot(
      version: db.select('PRAGMA user_version').single.values.first as int,
      integrity: db.select('PRAGMA integrity_check').single.values.first,
      foreignKeyViolations: db.select('PRAGMA foreign_key_check').length,
      accounts: count('local_staff_accounts'),
      members: count('members'),
      subscriptions: count('subscriptions'),
      paymentsMinor: sum('payments', 'amount_minor'),
      refundsMinor: sum('refunds', 'amount_minor'),
      auditLogs: count('audit_logs'),
      outboxCount: count('sync_outbox'),
      outboxPending:
          db
                  .select(
                    "SELECT count(*) AS n FROM sync_outbox WHERE state='pending'",
                  )
                  .single['n']
              as int,
      outboxDigest: sha256.convert(utf8.encode(jsonEncode(outbox))).toString(),
    );
  } finally {
    db.close();
  }
}
