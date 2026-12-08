import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/features/expenses/data/expenses_repository.dart';
import 'package:top_gym_app/features/programs/data/program_repository.dart';
import 'package:top_gym_app/features/reports/domain/gym_report.dart';
import 'package:top_gym_app/features/sessions/data/sessions_repository.dart';
import 'package:top_gym_app/features/store/data/store_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'branch-scoped search repositories reject an unassigned branch',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await database.seedApprovedPlans();
      final auth = LocalAuthService(database, iterations: 1000);
      final owner = await auth.createFirstOwner(
        username: 'assistant.scope.matrix',
        displayName: 'Assistant Scope Matrix Owner',
        password: 'assistant-scope-matrix-passphrase',
      );
      const foreignBranch = 'branch-not-assigned-to-owner';
      final gym = GymRepository(
        database,
        actorId: owner.id,
        branchId: foreignBranch,
      );
      final expenses = ExpensesRepository(
        database,
        actorId: owner.id,
        branchId: foreignBranch,
      );
      final sessions = SessionsRepository(
        database,
        actorId: owner.id,
        branchId: foreignBranch,
      );
      final programs = ProgramRepository(
        database,
        actorId: owner.id,
        branchId: foreignBranch,
      );
      final store = StoreRepository(
        database,
        actorId: owner.id,
        branchId: foreignBranch,
      );

      final checks = <(String, Future<Object?> Function())>[
        (
          'member',
          () => gym.readReport(
            const GymReportFilter(kind: GymReportKind.members, pageSize: 10),
            actor: owner.id,
          ),
        ),
        (
          'subscription',
          () => gym.searchSubscriptionsForAssistant(
            query: 'member',
            actor: owner.id,
          ),
        ),
        for (final kind in ['plan', 'type', 'price'])
          (
            kind,
            () => gym.readReport(
              GymReportFilter(
                kind: GymReportKind.catalog,
                pageSize: 10,
                catalogKinds: {kind},
              ),
              actor: owner.id,
            ),
          ),
        for (final kind in [
          GymReportKind.attendance,
          GymReportKind.sessions,
          GymReportKind.freezes,
          GymReportKind.subscriptions,
          GymReportKind.collections,
          GymReportKind.refunds,
          GymReportKind.adjustments,
          GymReportKind.balances,
        ])
          (
            'report:${kind.name}',
            () => gym.readReport(
              GymReportFilter(kind: kind, pageSize: 10),
              actor: owner.id,
            ),
          ),
        ('expense', () => expenses.list(pageSize: 10)),
        ('workoutPlan', () => programs.listWorkoutPlans()),
        ('nutritionPlan', () => programs.listNutritionPlans()),
        ('sessionPrice', () => sessions.prices()),
        ('storeProduct', () => store.products(limit: 10)),
        ('storeCustomer', () => store.parties('customer', limit: 10)),
        ('storeSupplier', () => store.parties('supplier', limit: 10)),
        ('storeSale', () => store.documents(kind: 'sale', limit: 10)),
        ('storePurchase', () => store.documents(kind: 'purchase', limit: 10)),
        (
          'storeReturn:sale',
          () => store.documents(kind: 'sale_return', limit: 10),
        ),
        (
          'storeReturn:purchase',
          () => store.documents(kind: 'purchase_return', limit: 10),
        ),
      ];

      // This covers 23 branch-scoped record types, including both Store return
      // kinds. The remaining three types are global by schema: food and exercise
      // library tables have no branch_id column, and employee accounts are
      // owner-scoped rather than branch-owned.
      for (final (entityType, query) in checks) {
        await expectLater(
          query(),
          throwsA(anything),
          reason: '$entityType must not query an unassigned branch',
        );
      }
      expect(checks, hasLength(24));
    },
  );
}
