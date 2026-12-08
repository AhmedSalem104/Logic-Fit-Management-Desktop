import 'dart:io';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/domain/money_rules.dart';
import 'package:top_gym_app/features/sessions/data/sessions_repository.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/features/reports/domain/gym_report.dart';
import 'package:top_gym_app/security/local_auth_service.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';
import 'package:top_gym_app/app/services/logic_fit_print_service.dart';
import 'package:top_gym_app/features/settings/domain/system_settings.dart';
import 'package:top_gym_app/data/local/database_backup_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late SessionsRepository sessions;
  late GymRepository gym;
  late LocalStaffSession owner;
  late String plan, price;
  final clock = BusinessClock();
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.seedApprovedPlans();
    owner = await LocalAuthService(db, iterations: 1000).createFirstOwner(
      username: 'session.owner',
      displayName: 'Session Owner',
      password: 'sessions-test-password',
    );
    sessions = SessionsRepository(
      db,
      branchId: BranchBootstrap.mainId,
      actorId: owner.id,
    );
    gym = GymRepository(db, actorId: owner.id);
    plan = (await db.select(db.membershipPlans).get()).first.id;
    await sessions.savePrice(
      planId: plan,
      priceMinor: 10000,
      active: true,
      makeDefault: true,
    );
    price = (await sessions.prices()).first['price_id'] as String;
  });
  tearDown(() async => db.close());
  Future<String> register({
    String? op,
    int paid = 10000,
    String? reason,
    String method = 'cash',
  }) => sessions.register(
    operationId: op ?? const Uuid().v4(),
    priceId: price,
    expectedPriceMinor: 10000,
    collectedMinor: paid,
    method: method,
    receiptConfirmed: true,
    shortfallReason: reason,
  );
  test(
    'anonymous session atomically uses the existing ledger, no member/subscription/debt',
    () async {
      final id = await register();
      expect(await db.select(db.members).get(), isEmpty);
      expect(await db.select(db.subscriptions).get(), isEmpty);
      final s = await db.select(db.singleSessions).getSingle();
      expect(s.id, id);
      expect(s.traineeName, isNull);
      expect(s.phone, isNull);
      final p = await db.select(db.payments).getSingle();
      expect(p.sessionId, id);
      expect(p.subscriptionId, isNull);
      expect(p.amountMinor, 10000);
      expect(
        (await db.select(db.auditLogs).get()).any((a) => a.entityId == id),
        isTrue,
      );
      expect(
        (await db.select(db.syncOutbox).get()).any((a) => a.entityId == id),
        isTrue,
      );
      final report = await gym.readReport(
        const GymReportFilter(kind: GymReportKind.sessions),
        actor: owner.id,
      );
      expect(report.metrics['sessionDue'], 0);
      expect(report.metrics['sessionCollected'], 10000);
    },
  );
  test(
    'session repository read APIs require effective sessions.view',
    () async {
      const staffId = 'session-reader-without-view';
      final now = DateTime.now().toUtc();
      await db
          .into(db.localStaffAccounts)
          .insert(
            LocalStaffAccountsCompanion.insert(
              id: staffId,
              username: 'session.reader',
              displayName: 'Session Reader',
              role: StaffRole.staff.name,
              passwordSalt: 'isolated-test-salt',
              passwordHash: 'isolated-test-hash',
              createdAt: now,
            ),
          );
      await db
          .into(db.userBranchAssignments)
          .insert(
            UserBranchAssignmentsCompanion.insert(
              userId: staffId,
              branchId: BranchBootstrap.mainId,
              createdAt: now,
              grantedBy: Value(owner.id),
            ),
          );
      await db
          .into(db.userPermissionOverrides)
          .insert(
            UserPermissionOverridesCompanion.insert(
              userId: staffId,
              permissionCode: AppPermissionCatalog.sessionsView,
              isAllowed: false,
              updatedAt: now,
              updatedBy: owner.id,
            ),
          );
      final restricted = SessionsRepository(
        db,
        branchId: BranchBootstrap.mainId,
        actorId: staffId,
      );

      expect(await restricted.reportPriceOptions(), isNotEmpty);
      expect(await restricted.reportStaffOptions(), isEmpty);
      await expectLater(
        restricted.prices(),
        throwsA(
          isA<SessionFailure>().having(
            (error) => error.key,
            'error key',
            'sessionPermissionDenied',
          ),
        ),
      );
      await expectLater(
        restricted.details('unavailable-session'),
        throwsA(
          isA<SessionFailure>().having(
            (error) => error.key,
            'error key',
            'sessionPermissionDenied',
          ),
        ),
      );
      await expectLater(
        restricted.reportDetails('unavailable-session'),
        throwsA(
          isA<SessionFailure>().having(
            (error) => error.key,
            'error key',
            'sessionNotFound',
          ),
        ),
      );
    },
  );
  test(
    'idempotency returns same session; changed request is rejected',
    () async {
      final id = const Uuid().v4();
      await register(op: id);
      await register(op: id);
      expect(await db.select(db.payments).get(), hasLength(1));
      expect(await db.select(db.singleSessions).get(), hasLength(1));
      await expectLater(
        register(op: id, paid: 0, reason: 'uncollected'),
        throwsA(isA<SessionFailure>()),
      );
    },
  );
  test(
    'zero and partial collections create no undocumented receivable',
    () async {
      await register(paid: 0, reason: 'complimentary');
      await register(paid: 2500, reason: 'uncollected');
      expect(await db.select(db.payments).get(), hasLength(1));
      final report = await gym.readReport(
        const GymReportFilter(kind: GymReportKind.sessions),
        actor: owner.id,
      );
      expect(report.metrics['sessionSales'], 20000);
      expect(report.metrics['sessionCollected'], 2500);
      expect(report.metrics['sessionDue'], 0);
      await expectLater(register(paid: 500), throwsA(isA<SessionFailure>()));
    },
  );
  test(
    'price approval, active package, amount bounds and actual receipt enforced',
    () async {
      await expectLater(register(paid: 10001), throwsA(isA<SessionFailure>()));
      await expectLater(
        sessions.register(
          operationId: const Uuid().v4(),
          priceId: price,
          expectedPriceMinor: 10000,
          collectedMinor: 10000,
          method: 'cash',
          receiptConfirmed: false,
        ),
        throwsA(isA<SessionFailure>()),
      );
      await expectLater(
        sessions.register(
          operationId: const Uuid().v4(),
          priceId: 'missing',
          expectedPriceMinor: 0,
          collectedMinor: 0,
          receiptConfirmed: true,
        ),
        throwsA(isA<SessionFailure>()),
      );
      await sessions.savePrice(
        planId: plan,
        priceMinor: 10000,
        active: false,
        makeDefault: false,
      );
      await expectLater(register(), throwsA(isA<SessionFailure>()));
      await sessions.savePrice(
        planId: plan,
        priceMinor: 10000,
        active: true,
        makeDefault: true,
      );
      await (db.update(db.membershipPlans)..where((p) => p.id.equals(plan)))
          .write(const MembershipPlansCompanion(isActive: Value(false)));
      await expectLater(register(), throwsA(isA<SessionFailure>()));
    },
  );
  test(
    'price history and exactly one branch default; old snapshots unchanged',
    () async {
      await register();
      final plans = await db.select(db.membershipPlans).get();
      final second = plans.firstWhere((p) => p.id != plan);
      await sessions.savePrice(
        planId: second.id,
        priceMinor: 12500,
        active: true,
        makeDefault: true,
      );
      expect(
        (await sessions.prices()).where((p) => p['is_default'] == 1),
        hasLength(1),
      );
      await sessions.savePrice(
        planId: plan,
        priceMinor: 15000,
        active: true,
        makeDefault: false,
      );
      expect(
        (await db.select(db.singleSessions).getSingle()).priceMinor,
        10000,
      );
      expect((await sessions.priceHistory()).length, greaterThanOrEqualTo(4));
      await expectLater(register(), throwsA(isA<SessionFailure>()));
    },
  );

  test(
    'session price references archive packages and preserve session history',
    () async {
      await register();
      await gym.deleteOrArchivePackage(actor: owner.id, id: plan);
      final archived = await (db.select(
        db.membershipPlans,
      )..where((p) => p.id.equals(plan))).getSingle();
      expect(archived.archivedAt, isNotNull);
      expect(await db.select(db.singleSessions).get(), hasLength(1));
      await expectLater(register(), throwsA(isA<SessionFailure>()));
    },
  );
  test(
    'finance example: subscriptions 2000 + sessions 300 - refunds 100 = 2200',
    () async {
      final now = clock.nowUtc(), day = clock.cairoDate(clock.nowUtc());
      final member = await gym.registerMember(
        actor: owner.id,
        name: 'Known Member',
        phone: '01012345678',
        registrationDate: day,
        planCode: 'gym_only',
        membershipTypeCode: 'annual',
        startDate: day,
        now: now,
        initialPaymentMinor: 200000,
        paymentMethod: PaymentMethod.cash,
        collectedAt: now,
      );
      final original = (await db.select(db.payments).get()).single;
      for (var i = 0; i < 3; i++) {
        await register(method: i == 0 ? 'transfer' : 'cash');
      }
      await gym.refund(
        paymentId: original.id,
        actor: owner.id,
        amountMinor: 10000,
        method: PaymentMethod.cash,
        reason: 'Actual refund',
        authorized: true,
        refundedAt: now,
      );
      final summary = await gym.getDashboardSummary(
        businessDate: day,
        nowUtc: now,
        dayStartUtc: clock.cairoDayStartUtc(day),
        nextDayStartUtc: clock.cairoNextDayStartUtc(day),
      );
      expect(summary.netCollectionsMinor, 220000);
      final report = await gym.readReport(
        const GymReportFilter(kind: GymReportKind.collections),
        actor: owner.id,
      );
      expect(report.count, 4);
      expect(report.totalMinor, 230000);
      expect(await gym.outstandingMinor(member.subscriptionId), 230000);
      expect(await db.select(db.attendanceVisits).get(), isEmpty);
    },
  );
  test(
    'cancel refunds once, shared reports and Dashboard net reconcile',
    () async {
      final id = await register();
      await sessions.cancel(id, 'Actual return');
      await sessions.cancel(id, 'Actual return');
      expect(await db.select(db.refunds).get(), hasLength(1));
      expect((await db.select(db.refunds).getSingle()).amountMinor, 10000);
      final r = await gym.readReport(
        const GymReportFilter(kind: GymReportKind.sessions),
        actor: owner.id,
      );
      expect(r.metrics['sessionNet'], 0);
      expect(r.metrics['sessionSales'], 0);
      final refunds = await gym.readReport(
        const GymReportFilter(kind: GymReportKind.refunds),
        actor: owner.id,
      );
      expect(refunds.totalMinor, 10000);
    },
  );
  test(
    'outbox failure rolls back sale AND receipt; same operation may retry',
    () async {
      final id = const Uuid().v4();
      await db.customStatement(
        "CREATE TRIGGER fail_session_outbox BEFORE INSERT ON sync_outbox WHEN NEW.operation_type='single_session.register' BEGIN SELECT RAISE(ABORT,'simulated outbox failure'); END",
      );
      await expectLater(register(op: id), throwsA(anything));
      expect(await db.select(db.singleSessions).get(), isEmpty);
      expect(await db.select(db.payments).get(), isEmpty);
      await db.customStatement('DROP TRIGGER fail_session_outbox');
      await register(op: id);
      expect(await db.select(db.payments).get(), hasLength(1));
    },
  );
  test('role and branch authorization are enforced below UI flags', () async {
    await (db.update(db.localStaffAccounts)
          ..where((u) => u.id.equals(owner.id)))
        .write(const LocalStaffAccountsCompanion(role: Value('staff')));
    await expectLater(
      sessions.savePrice(
        planId: plan,
        priceMinor: 1,
        active: true,
        makeDefault: true,
      ),
      throwsA(isA<SessionFailure>()),
    );
    await register();
    await expectLater(
      sessions.cancel((await db.select(db.singleSessions).getSingle()).id, 'x'),
      throwsA(isA<SessionFailure>()),
    );
    final denied = SessionsRepository(
      db,
      branchId: 'unknown-branch',
      actorId: owner.id,
    );
    await expectLater(denied.prices(), throwsStateError);
    await (db.update(db.localStaffAccounts)
          ..where((u) => u.id.equals(owner.id)))
        .write(const LocalStaffAccountsCompanion(enabled: Value(false)));
    await expectLater(register(), throwsStateError);
  });
  test(
    'PDF, date/package/staff filters, backups and restore preserve sessions',
    () async {
      await register();
      final report = await gym.readReport(
        GymReportFilter(
          kind: GymReportKind.sessions,
          planId: plan,
          staffId: owner.id,
          status: 'paid',
        ),
        actor: owner.id,
        exportAll: true,
      );
      expect(report.count, 1);
      final empty = await gym.readReport(
        GymReportFilter(
          kind: GymReportKind.sessions,
          start: DateTime(2000),
          end: DateTime(2000, 1, 2),
        ),
        actor: owner.id,
      );
      expect(empty.count, 0);
      final dir = await Directory.systemTemp.createTemp(
        'logic-fit-sessions-test-',
      );
      try {
        for (final locale in ['ar', 'en']) {
          final pdf = await const LogicFitPrintService().buildReportPdf(
            report: report,
            settings: const SystemSettings().copyWith(locale: locale),
          );
          expect(pdf.length, greaterThan(1000));
          await File('${dir.path}/sessions-$locale.pdf').writeAsBytes(pdf);
        }
        final backup = await DatabaseBackupService.createBackup(
          db,
          destinationPath: '${dir.path}/backup.sqlite',
        );
        final restored = await DatabaseBackupService.restore(
          backupPath: backup.path,
          activeDatabasePath: '${dir.path}/restored.sqlite',
        );
        final reopened = AppDatabase.forTesting(
          NativeDatabase(restored.restoredDatabase),
        );
        expect(
          await reopened.select(reopened.singleSessions).get(),
          hasLength(1),
        );
        expect(await reopened.select(reopened.payments).get(), hasLength(1));
        await reopened.close();
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );

  test(
    'reopening a forward schema marked v7 preserves session receipts and refunds',
    () async {
      final id = await register();
      await sessions.cancel(id, 'Migration regression');
      final dir = await Directory.systemTemp.createTemp(
        'logic-fit-session-reopen-',
      );
      final file = File('${dir.path}/reopen.sqlite');
      try {
        await DatabaseBackupService.createBackup(
          db,
          destinationPath: file.path,
        );
        final raw = sqlite.sqlite3.open(file.path);
        final tables = raw
            .select(
              "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
            )
            .map((r) => r['name'] as String)
            .toList();
        final before = {
          for (final t in tables)
            t: raw
                .select('SELECT * FROM "$t"')
                .map((r) => r.values.toList())
                .toList(),
        };
        raw.execute('PRAGMA user_version=7');
        raw.close();
        final reopened = AppDatabase.forTesting(NativeDatabase(file));
        try {
          expect(
            (await reopened.customSelect('PRAGMA user_version').getSingle())
                .data
                .values
                .single,
            18,
          );
          for (final t in tables) {
            expect(
              (await reopened.customSelect('SELECT * FROM "$t"').get())
                  .map((r) => r.data.values.toList())
                  .toList(),
              before[t],
              reason: t,
            );
          }
          expect(
            await reopened.customSelect('PRAGMA foreign_key_check').get(),
            isEmpty,
          );
          expect(
            (await reopened.select(reopened.payments).getSingle()).sessionId,
            id,
          );
          expect(await reopened.select(reopened.refunds).get(), hasLength(1));
        } finally {
          await reopened.close();
        }
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );

  test(
    'isolated v7 file migrates forward preserving every old column and outbox',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'logic-fit-sessions-migration-',
      );
      final file = File('${dir.path}/legacy.sqlite');
      try {
        await DatabaseBackupService.createBackup(
          db,
          destinationPath: file.path,
        );
        final raw = sqlite.sqlite3.open(file.path);
        raw.execute('PRAGMA foreign_keys=OFF');
        for (final t
            in raw
                .select("SELECT name FROM sqlite_master WHERE type='trigger'")
                .toList()) {
          raw.execute('DROP TRIGGER "${t['name']}"');
        }
        raw.execute('DROP TABLE single_sessions');
        raw.execute('DROP TABLE session_price_changes');
        raw.execute('DROP TABLE session_prices');
        raw.execute('DROP INDEX session_payment_idx');
        raw.execute('ALTER TABLE payments DROP COLUMN session_id');
        raw.execute('PRAGMA user_version=7');
        final before = {
          for (final t in [
            'members',
            'subscriptions',
            'payments',
            'refunds',
            'audit_logs',
            'sync_outbox',
            'app_settings',
            'local_staff_accounts',
          ])
            t: raw
                .select('SELECT * FROM $t')
                .map((r) => r.values.toList())
                .toList(),
        };
        raw.close();
        final upgraded = AppDatabase.forTesting(NativeDatabase(file));
        expect(
          (await upgraded.customSelect('PRAGMA user_version').getSingle())
              .data
              .values
              .single,
          18,
        );
        expect(
          (await upgraded.customSelect('PRAGMA foreign_key_check').get()),
          isEmpty,
        );
        expect(
          (await upgraded.customSelect('PRAGMA integrity_check').getSingle())
              .data
              .values
              .single,
          'ok',
        );
        for (final entry in before.entries) {
          final rows = await upgraded
              .customSelect('SELECT * FROM ${entry.key}')
              .get();
          expect(rows.length, entry.value.length, reason: entry.key);
          for (var i = 0; i < rows.length; i++) {
            expect(
              rows[i].data.entries
                  .where((e) => e.key != 'session_id')
                  .map((e) => e.value)
                  .toList(),
              entry.value[i],
              reason: entry.key,
            );
          }
        }
        await upgraded.close();
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );
}
