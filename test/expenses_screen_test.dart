import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/providers.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/features/expenses/data/expenses_repository.dart';
import 'package:top_gym_app/features/expenses/presentation/expenses_screen.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('expense edit guide completes after repository update', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
        username: 'expense.edit.guide.owner',
        displayName: 'Expense Edit Guide Owner',
        password: 'expense-widget-test-password',
      );
      final repository = ExpensesRepository(
        db,
        branchId: BranchBootstrap.mainId,
        actorId: owner.id,
      );
      final id = await repository.create(
        idempotencyKey: 'expense-edit-guide-seed',
        description: 'Original office supplies',
        amountMinor: 12000,
        method: 'cash',
        expenseAt: DateTime.now(),
      );
      final session = AssistantWorkflowRuntime.session
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (workflow) => workflow.id == 'expense.update',
          ),
        );
      addTearDown(session.cancel);
      await tester.binding.setSurfaceSize(const Size(1366, 768));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [expensesRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            home: Scaffold(
              body: ExpensesScreen(
                canCreate: true,
                canEdit: true,
                canVoid: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(session.step?.targetId, 'expenses.list');
      await tester.ensureVisible(find.byKey(ValueKey('expense-edit-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('expense-edit-$id')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(session.step?.targetId, 'expense.form.description');
      await tester.enterText(
        find.byKey(const ValueKey('expense-form-description')),
        'Updated office supplies',
      );
      await tester.pump();
      expect(session.step?.targetId, 'expense.form.amount');
      await tester.enterText(
        find.byKey(const ValueKey('expense-form-amount')),
        '145.25',
      );
      await tester.pump();
      expect(session.step?.targetId, 'expense.form.save');
      await tester.tap(find.byKey(const ValueKey('expense-form-save')));
      await tester.pumpAndSettle();

      expect(session.completed, isTrue);
      final updated = await repository.details(id);
      expect(updated.description, 'Updated office supplies');
      expect(updated.amountMinor, 14525);
    } finally {
      await tester.binding.setSurfaceSize(null);
      await db.close();
    }
  });

  testWidgets('expense void guide validates reason and waits for repository', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
        username: 'expense.void.guide.owner',
        displayName: 'Expense Void Guide Owner',
        password: 'expense-widget-test-password',
      );
      final repository = ExpensesRepository(
        db,
        branchId: BranchBootstrap.mainId,
        actorId: owner.id,
      );
      final id = await repository.create(
        idempotencyKey: 'expense-void-guide-seed',
        description: 'Duplicate entry',
        amountMinor: 5500,
        method: 'transfer',
        expenseAt: DateTime.now(),
      );
      final session = AssistantWorkflowRuntime.session
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (workflow) => workflow.id == 'expense.void',
          ),
        );
      addTearDown(session.cancel);
      await tester.binding.setSurfaceSize(const Size(1366, 768));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [expensesRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            home: Scaffold(
              body: ExpensesScreen(
                canCreate: true,
                canEdit: true,
                canVoid: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(session.step?.targetId, 'expenses.list');
      await tester.ensureVisible(find.byKey(ValueKey('expense-void-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('expense-void-$id')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(session.step?.targetId, 'expense.void.reason');
      await tester.enterText(
        find.byKey(const ValueKey('expense-void-reason')),
        'Duplicate entry recorded in error',
      );
      await tester.pump();
      expect(session.step?.targetId, 'expense.void.confirm');
      expect(session.completed, isFalse);
      await tester.tap(find.byKey(const ValueKey('expense-void-confirm')));
      await tester.pumpAndSettle();

      expect(session.completed, isTrue);
      final voided = await repository.details(id);
      expect(voided.isVoided, isTrue);
      expect(voided.voidReason, 'Duplicate entry recorded in error');
    } finally {
      await tester.binding.setSurfaceSize(null);
      await db.close();
    }
  });

  testWidgets('expense registration guide completes only after local save', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
        username: 'expense.widget.owner',
        displayName: 'Expense Widget Owner',
        password: 'expense-widget-test-password',
      );
      final repository = ExpensesRepository(
        db,
        branchId: BranchBootstrap.mainId,
        actorId: owner.id,
      );
      final session = AssistantWorkflowRuntime.session
        ..start(
          GuidedWorkflowRegistry.workflows.singleWhere(
            (workflow) => workflow.id == 'expense.registration',
          ),
        );
      addTearDown(session.cancel);
      await tester.binding.setSurfaceSize(const Size(1366, 768));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [expensesRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            home: Scaffold(
              body: ExpensesScreen(
                canCreate: true,
                canEdit: true,
                canVoid: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('expenses-title')), findsOneWidget);
      expect(session.step?.targetId, 'expenses.add');
      await tester.tap(find.byKey(const ValueKey('expenses-add-button')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(session.step?.targetId, 'expense.form.description');
      await tester.enterText(
        find.byKey(const ValueKey('expense-form-description')),
        'Cleaning materials',
      );
      await tester.pump();
      expect(session.step?.targetId, 'expense.form.amount');
      await tester.enterText(
        find.byKey(const ValueKey('expense-form-amount')),
        '150.75',
      );
      await tester.pump();
      expect(session.step?.targetId, 'expense.form.method');
      expect(session.advanceEducationalStep(), isTrue);
      await tester.pump();
      expect(session.step?.targetId, 'expense.form.date');
      expect(session.advanceEducationalStep(), isTrue);
      await tester.pump();
      expect(session.step?.targetId, 'expense.form.save');
      expect(session.completed, isFalse);
      await tester.tap(find.byKey(const ValueKey('expense-form-save')));
      await tester.pumpAndSettle();
      expect((await repository.list()).count, 1);
      expect(find.text('Cleaning materials'), findsOneWidget);
      expect(session.completed, isTrue);
    } finally {
      await tester.binding.setSurfaceSize(null);
      await db.close();
    }
  });
}
