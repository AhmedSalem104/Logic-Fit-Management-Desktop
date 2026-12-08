import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/domain/business_clock.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/features/expenses/data/expenses_repository.dart';
import 'package:top_gym_app/features/reports/domain/gym_report.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  late AppDatabase db;
  late LocalStaffSession owner;
  late ExpensesRepository expenses;
  final now = DateTime.utc(2026, 11, 26, 12);

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
      username: 'expense.owner',
      displayName: 'Expense Owner',
      password: 'expense-test-password',
    );
    expenses = ExpensesRepository(
      db,
      branchId: BranchBootstrap.mainId,
      actorId: owner.id,
    );
  });

  tearDown(() => db.close());

  test(
    'create, update and void preserve an auditable financial history',
    () async {
      const id = 'expense-idempotent-001';
      await expenses.create(
        idempotencyKey: id,
        description: 'Electricity bill',
        amountMinor: 125050,
        method: 'cash',
        expenseAt: now,
        notes: 'November',
      );
      // Replaying the same key and data cannot create another expense.
      await expenses.create(
        idempotencyKey: id,
        description: 'Electricity bill',
        amountMinor: 125050,
        method: 'cash',
        expenseAt: now,
        notes: 'November',
      );
      final first = await expenses.details(id);
      expect(first.amountMinor, 125050);
      expect(first.rowVersion, 1);

      await expenses.update(
        id: id,
        expectedVersion: first.rowVersion,
        description: 'Electricity and water',
        amountMinor: 135050,
        method: 'transfer',
        expenseAt: now,
      );
      final updated = await expenses.details(id);
      expect(updated.rowVersion, 2);
      expect(updated.method, 'transfer');
      expect((await expenses.list()).totalMinor, 135050);

      await expenses.voidExpense(id: id, reason: 'Duplicate entry');
      expect((await expenses.list()).count, 0);
      final history = await expenses.list(status: '');
      expect(history.count, 1);
      expect(history.totalMinor, 0);
      expect((await expenses.details(id)).voidReason, 'Duplicate entry');
      expect(
        await db
            .customSelect(
              "SELECT count(*) n FROM audit_logs WHERE entity_type='expense'",
            )
            .getSingle()
            .then((r) => r.read<int>('n')),
        3,
      );
      expect(
        await db
            .customSelect(
              "SELECT count(*) n FROM sync_outbox WHERE operation_type LIKE 'expenses.%'",
            )
            .getSingle()
            .then((r) => r.read<int>('n')),
        3,
      );
    },
  );

  test(
    'outbox failure rolls back expense and audit in the same transaction',
    () async {
      await db.customStatement('''
      CREATE TRIGGER fail_expense_outbox BEFORE INSERT ON sync_outbox
      WHEN NEW.operation_type='expenses.create'
      BEGIN SELECT RAISE(ABORT, 'simulated outbox failure'); END
    ''');
      await expectLater(
        expenses.create(
          idempotencyKey: 'expense-rollback',
          description: 'Rollback test',
          amountMinor: 10000,
          method: 'cash',
          expenseAt: now,
        ),
        throwsA(isA<Object>()),
      );
      expect(
        await db
            .customSelect('SELECT count(*) n FROM expenses')
            .getSingle()
            .then((r) => r.read<int>('n')),
        0,
      );
      expect(
        await db
            .customSelect(
              "SELECT count(*) n FROM audit_logs WHERE entity_type='expense'",
            )
            .getSingle()
            .then((r) => r.read<int>('n')),
        0,
      );
    },
  );

  test(
    'staff cannot create expenses even if the UI invokes the repository',
    () async {
      const staffId = 'expense-staff-id';
      await db
          .into(db.localStaffAccounts)
          .insert(
            LocalStaffAccountsCompanion.insert(
              id: staffId,
              username: 'expense.staff',
              displayName: 'Expense Staff',
              role: StaffRole.staff.name,
              passwordSalt: 'fixture-salt',
              passwordHash: 'fixture-hash',
              hashIterations: const Value(10),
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
            ),
          );
      final staffRepository = ExpensesRepository(
        db,
        branchId: BranchBootstrap.mainId,
        actorId: staffId,
      );
      await expectLater(
        staffRepository.create(
          idempotencyKey: 'staff-expense',
          description: 'Not authorized',
          amountMinor: 100,
          method: 'cash',
          expenseAt: now,
        ),
        throwsA(isA<ExpenseFailure>()),
      );
      expect(
        AppPermissionCatalog.defaultsForRole(
          'staff',
        ).contains(AppPermissionCatalog.expensesCreate),
        isFalse,
      );
      expect(
        AppPermissionCatalog.defaultsForRole(
          'staff',
        ).contains(AppPermissionCatalog.expensesView),
        isFalse,
      );
      expect(
        AppPermissionCatalog.defaultsForRole(
          'manager',
        ).contains(AppPermissionCatalog.expensesCreate),
        isTrue,
      );
    },
  );

  test(
    'expense totals reduce dashboard net flow and appear in report queries',
    () async {
      await expenses.create(
        idempotencyKey: 'dashboard-expense',
        description: 'Cleaning supplies',
        amountMinor: 23000,
        method: 'cash',
        expenseAt: now,
      );
      final clock = BusinessClock();
      final day = clock.cairoDate(now);
      final gym = GymRepository(
        db,
        branchId: BranchBootstrap.mainId,
        actorId: owner.id,
      );
      final summary = await gym.getDashboardSummary(
        businessDate: day,
        nowUtc: now,
        dayStartUtc: clock.cairoDayStartUtc(day),
        nextDayStartUtc: clock.cairoNextDayStartUtc(day),
      );
      expect(summary.expensesMinor, 23000);
      expect(summary.netCollectionsMinor, -23000);

      final report = await gym.readReport(
        const GymReportFilter(kind: GymReportKind.expenses),
        actor: owner.id,
      );
      expect(report.count, 1);
      expect(report.totalMinor, 23000);
      expect(report.rows.single.cells[0], 'Cleaning supplies');
      final ranged = await gym.readReport(
        GymReportFilter(
          kind: GymReportKind.expenses,
          start: day,
          end: day,
          status: 'cash',
        ),
        actor: owner.id,
      );
      expect(ranged.count, 1);
      expect(ranged.totalMinor, 23000);
    },
  );

  test('v11 file migration adds the ledger without changing existing records', () async {
    final directory = await Directory.systemTemp.createTemp(
      'logic-fit-expense-v12-',
    );
    final file = File(
      '${directory.path}${Platform.pathSeparator}migration.sqlite',
    );
    try {
      final source = AppDatabase.forTesting(NativeDatabase(file));
      final auth = LocalAuthService(source, iterations: 10);
      final migratedOwner = await auth.createFirstOwner(
        username: 'expense.migration.owner',
        displayName: 'Migration Owner',
        password: 'expense-migration-password',
      );
      await GymRepository(source).createMember(
        actor: migratedOwner.id,
        memberCode: 'EXP-MIGRATION-1',
        name: 'Migration Member',
        phone: '01012345678',
        createdAt: now,
      );
      final memberCount = await source
          .customSelect('SELECT count(*) n FROM members')
          .getSingle()
          .then((r) => r.read<int>('n'));
      final outbox = await source
          .customSelect(
            'SELECT operation_id,state,payload_hash FROM sync_outbox ORDER BY sequence',
          )
          .get();
      final digest = outbox
          .map(
            (row) =>
                '${row.read<String>('operation_id')}:${row.read<String>('state')}:${row.read<String>('payload_hash')}',
          )
          .toList();
      await source.close();

      final legacy = sqlite.sqlite3.open(file.path);
      legacy.execute('DROP TABLE expenses');
      legacy.execute('PRAGMA user_version=11');
      legacy.close();

      final upgraded = AppDatabase.forTesting(NativeDatabase(file));
      try {
        expect(
          (await upgraded.customSelect('PRAGMA user_version').getSingle())
              .data
              .values
              .first,
          18,
        );
        expect(
          await upgraded
              .customSelect(
                "SELECT name FROM sqlite_master WHERE type='table' AND name='expenses'",
              )
              .getSingleOrNull(),
          isNotNull,
        );
        expect(
          await upgraded
              .customSelect('SELECT count(*) n FROM members')
              .getSingle()
              .then((r) => r.read<int>('n')),
          memberCount,
        );
        final outboxAfter = await upgraded
            .customSelect(
              'SELECT operation_id,state,payload_hash FROM sync_outbox ORDER BY sequence',
            )
            .get();
        expect(
          outboxAfter
              .map(
                (row) =>
                    '${row.read<String>('operation_id')}:${row.read<String>('state')}:${row.read<String>('payload_hash')}',
              )
              .toList(),
          digest,
        );
        expect(
          await upgraded
              .customSelect('PRAGMA integrity_check')
              .getSingle()
              .then((r) => r.data.values.first),
          'ok',
        );
        expect(
          await upgraded.customSelect('PRAGMA foreign_key_check').get(),
          isEmpty,
        );
      } finally {
        await upgraded.close();
      }
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
