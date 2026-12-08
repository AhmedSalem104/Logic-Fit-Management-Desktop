import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/navigation/assistant_action_registry.dart';
import 'package:top_gym_app/app/navigation/assistant_local_preferences.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/app/navigation/navigation_service.dart';
import 'package:top_gym_app/app/widgets/assistant_workspace.dart';
import 'package:top_gym_app/features/reports/domain/gym_report.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'subscription record search requires both view permissions and keeps the parent ID',
    () async {
      var calls = 0;
      final record = AssistantRecordResult(
        id: 'subscription-exact',
        parentId: 'member-parent',
        entityType: 'subscription',
        title: 'Member name',
        subtitle: 'Package · Monthly',
        destination: AppRouteId.activeSubscriptions,
        categoryAr: 'اشتراك',
        categoryEn: 'Subscription',
      );
      final allowed = AssistantRecordSearchService(
        permissions: {
          AppPermissionCatalog.subscriptionsView,
          AppPermissionCatalog.membersDetails,
        },
        searchMembers: (_) async => const GymReport(
          filter: GymReportFilter(kind: GymReportKind.members),
          rows: [],
          count: 0,
          branchName: 'Main',
        ),
        searchCatalog: (_, _) async => throw StateError('not authorized'),
        searchSubscriptions: (query) async {
          calls++;
          expect(query, 'Monthly');
          return [record];
        },
      );
      final results = await allowed.search('Monthly');
      expect(calls, 1);
      expect(results, contains(record));
      expect(results.single.id, 'subscription-exact');
      expect(results.single.parentId, 'member-parent');
      expect(results.single.destination, AppRouteId.activeSubscriptions);

      final denied = AssistantRecordSearchService(
        permissions: {AppPermissionCatalog.subscriptionsView},
        searchMembers: (_) async => throw StateError('not authorized'),
        searchCatalog: (_, _) async => throw StateError('not authorized'),
        searchSubscriptions: (_) async => throw StateError('must not query'),
      );
      expect(await denied.search('Monthly'), isEmpty);
    },
  );

  test('record search is permission gated and minimizes member data', () async {
    var calls = 0;
    final report = GymReport(
      filter: const GymReportFilter(kind: GymReportKind.members),
      rows: const [
        GymReportRow('member-1', ['Mona Adel', 'LF-104', '01000000000']),
      ],
      count: 1,
      branchName: 'Main',
    );
    final service = AssistantRecordSearchService(
      permissions: {AppPermissionCatalog.membersView},
      searchMembers: (query) async {
        calls++;
        expect(query, 'Mona');
        return report;
      },
      searchCatalog: (_, _) async => throw StateError('catalog not authorized'),
    );

    expect(await service.search('M'), isEmpty);
    expect(calls, 0);
    final results = await service.search(' Mona ');
    expect(calls, 1);
    expect(results, hasLength(1));
    expect(results.single.title, 'Mona Adel');
    expect(results.single.subtitle, 'LF-104');
    expect(results.single.subtitle, isNot(contains('01000000000')));
    expect(results.single.destination, AppRouteId.members);

    final restricted = AssistantRecordSearchService(
      permissions: const {},
      searchMembers: (_) async => throw StateError('must not query'),
      searchCatalog: (_, _) async => throw StateError('must not query'),
    );
    expect(await restricted.search('Mona'), isEmpty);

    final packageSearch = AssistantRecordSearchService(
      permissions: {AppPermissionCatalog.packagesView},
      searchMembers: (_) async => throw StateError('member search not allowed'),
      searchCatalog: (_, categories) async {
        expect(categories, {'plan'});
        return GymReport(
          filter: const GymReportFilter(kind: GymReportKind.catalog),
          rows: const [
            GymReportRow(
              'package-1',
              ['Standard', 'standard', 'Package', 'Active', 'date', ''],
              rawCells: ['Standard', 'standard', 'plan', null, null, null],
              category: 'plan',
            ),
          ],
          count: 1,
          branchName: 'Main',
        );
      },
    );
    final packages = await packageSearch.search('Standard');
    expect(packages, hasLength(1));
    expect(packages.single.destination, AppRouteId.packages);
    expect(packages.single.categoryEn, 'Package');

    final librarySearch = AssistantRecordSearchService(
      permissions: {AppPermissionCatalog.exercisesView},
      searchMembers: (_) async => throw StateError('member search not allowed'),
      searchCatalog: (_, _) async => throw StateError('catalog not allowed'),
      searchTrainingLibrary: (query, entityTypes) async {
        expect(query, 'squat');
        expect(entityTypes, {'exercise'});
        return const [
          AssistantRecordResult(
            id: 'exercise-1',
            entityType: 'exercise',
            title: 'Squat',
            subtitle: 'Legs · Barbell',
            destination: AppRouteId.exercises,
            categoryAr: 'تمرين',
            categoryEn: 'Exercise',
          ),
          AssistantRecordResult(
            id: 'food-unauthorized',
            entityType: 'food',
            title: 'Unauthorized item',
            subtitle: '',
            destination: AppRouteId.foods,
            categoryAr: 'طعام',
            categoryEn: 'Food',
          ),
        ];
      },
    );
    final libraryResults = await librarySearch.search('squat');
    expect(libraryResults, hasLength(1));
    expect(libraryResults.single.id, 'exercise-1');
    expect(libraryResults.single.entityType, 'exercise');
  });

  test('independent authorized record queries start concurrently', () async {
    final memberResponse = Completer<GymReport>();
    final catalogResponse = Completer<GymReport>();
    final expenseResponse = Completer<List<AssistantRecordResult>>();
    final started = <String>{};
    final service = AssistantRecordSearchService(
      permissions: {
        AppPermissionCatalog.membersView,
        AppPermissionCatalog.packagesView,
        AppPermissionCatalog.expensesView,
      },
      searchMembers: (_) {
        started.add('members');
        return memberResponse.future;
      },
      searchCatalog: (_, _) {
        started.add('catalog');
        return catalogResponse.future;
      },
      searchExpenses: (_) {
        started.add('expenses');
        return expenseResponse.future;
      },
    );

    final pending = service.search('member');
    await Future<void>.delayed(Duration.zero);
    expect(started, {'members', 'catalog', 'expenses'});

    memberResponse.complete(
      const GymReport(
        filter: GymReportFilter(kind: GymReportKind.members),
        rows: [],
        count: 0,
        branchName: 'Main',
      ),
    );
    catalogResponse.complete(
      const GymReport(
        filter: GymReportFilter(kind: GymReportKind.catalog),
        rows: [],
        count: 0,
        branchName: 'Main',
      ),
    );
    expenseResponse.complete(const []);
    expect(await pending, isEmpty);
  });

  test(
    'expense record search requires permission and rejects bad routes',
    () async {
      var calls = 0;
      final authorized = AssistantRecordSearchService(
        permissions: {AppPermissionCatalog.expensesView},
        searchMembers: (_) async => throw StateError('not authorized'),
        searchCatalog: (_, _) async => throw StateError('not authorized'),
        searchExpenses: (query) async {
          calls++;
          expect(query, 'Rent');
          return const [
            AssistantRecordResult(
              id: 'expense-1',
              entityType: 'expense',
              title: 'Rent',
              subtitle: 'cash',
              destination: AppRouteId.expenses,
              categoryAr: 'Ù…ØµØ±ÙˆÙ',
              categoryEn: 'Expense',
            ),
            AssistantRecordResult(
              id: 'unexpected',
              entityType: 'expense',
              title: 'Should be rejected',
              subtitle: '',
              destination: AppRouteId.dashboard,
              categoryAr: '',
              categoryEn: 'Expense',
            ),
          ];
        },
      );
      final results = await authorized.search('Rent');
      expect(calls, 1);
      expect(results, hasLength(1));
      expect(results.single.id, 'expense-1');

      final restricted = AssistantRecordSearchService(
        permissions: const {},
        searchMembers: (_) async => throw StateError('must not query'),
        searchCatalog: (_, _) async => throw StateError('must not query'),
        searchExpenses: (_) async => throw StateError('must not query'),
      );
      expect(await restricted.search('Rent'), isEmpty);
    },
  );

  test('report record search is permission filtered by report kind', () async {
    Set<GymReportKind>? requestedKinds;
    final service = AssistantRecordSearchService(
      permissions: {
        AppPermissionCatalog.reportsView,
        AppPermissionCatalog.attendanceView,
        AppPermissionCatalog.reportsFinancial,
      },
      searchMembers: (_) async => throw StateError('not authorized'),
      searchCatalog: (_, _) async => throw StateError('not authorized'),
      searchReports: (_, kinds) async {
        requestedKinds = kinds;
        return const [
          AssistantRecordResult(
            id: 'visit-1',
            entityType: 'report:attendance',
            title: 'Mona',
            subtitle: 'Main',
            destination: AppRouteId.reports,
            categoryAr: '\u062d\u0636\u0648\u0631',
            categoryEn: 'attendance',
            reportKind: GymReportKind.attendance,
          ),
          AssistantRecordResult(
            id: 'refund-1',
            entityType: 'report:refunds',
            title: 'Mona',
            subtitle: 'Cash',
            destination: AppRouteId.reports,
            categoryAr: '\u0627\u0633\u062a\u0631\u062f\u0627\u062f',
            categoryEn: 'refunds',
            reportKind: GymReportKind.refunds,
          ),
          AssistantRecordResult(
            id: 'session-unauthorized',
            entityType: 'report:sessions',
            title: 'Unauthorized session',
            subtitle: '',
            destination: AppRouteId.reports,
            categoryAr: '',
            categoryEn: 'sessions',
            reportKind: GymReportKind.sessions,
          ),
        ];
      },
    );

    final results = await service.search('Mona');
    expect(requestedKinds, contains(GymReportKind.attendance));
    expect(requestedKinds, contains(GymReportKind.refunds));
    expect(requestedKinds, isNot(contains(GymReportKind.sessions)));
    expect(results.map((result) => result.id).toSet(), {'visit-1', 'refund-1'});
    expect(
      results.every((result) => result.destination == AppRouteId.reports),
      isTrue,
    );
  });

  test(
    'program search returns only the authorized program kind and route',
    () async {
      Set<String>? requestedTypes;
      final service = AssistantRecordSearchService(
        permissions: {AppPermissionCatalog.workoutPlansView},
        searchMembers: (_) async => throw StateError('not authorized'),
        searchCatalog: (_, _) async => throw StateError('not authorized'),
        searchPrograms: (_, types) async {
          requestedTypes = types;
          return const [
            AssistantRecordResult(
              id: 'workout-1',
              entityType: 'workoutPlan',
              title: 'Strength block',
              subtitle: 'active',
              destination: AppRouteId.workoutPlans,
              categoryAr: 'ØªØ¯Ø±ÙŠØ¨',
              categoryEn: 'Workout plan',
            ),
            AssistantRecordResult(
              id: 'nutrition-unauthorized',
              entityType: 'nutritionPlan',
              title: 'Restricted nutrition plan',
              subtitle: '',
              destination: AppRouteId.nutritionPlans,
              categoryAr: 'ØºØ°Ø§Ø¡',
              categoryEn: 'Nutrition plan',
            ),
          ];
        },
      );

      final results = await service.search('Strength');
      expect(requestedTypes, {'workoutPlan'});
      expect(results, hasLength(1));
      expect(results.single.id, 'workout-1');
    },
  );

  test(
    'employee search is owner-permission filtered and route checked',
    () async {
      final service = AssistantRecordSearchService(
        permissions: {AppPermissionCatalog.usersView},
        searchMembers: (_) async => throw StateError('not authorized'),
        searchCatalog: (_, _) async => throw StateError('not authorized'),
        searchEmployees: (_) async => const [
          AssistantRecordResult(
            id: 'employee-1',
            entityType: 'employee',
            title: 'Branch Manager',
            subtitle: 'manager',
            destination: AppRouteId.usersAccess,
            categoryAr: 'Ù…ÙˆØ¸Ù',
            categoryEn: 'Employee',
          ),
        ],
      );
      final results = await service.search('Branch');
      expect(results, hasLength(1));
      expect(results.single.id, 'employee-1');
      expect(results.single.destination, AppRouteId.usersAccess);

      final denied = AssistantRecordSearchService(
        permissions: const {},
        searchMembers: (_) async => throw StateError('not authorized'),
        searchCatalog: (_, _) async => throw StateError('not authorized'),
        searchEmployees: (_) async => throw StateError('not authorized'),
      );
      expect(await denied.search('Branch'), isEmpty);
    },
  );

  test(
    'session price search is route-permission gated and record-addressable',
    () async {
      var calls = 0;
      final authorized = AssistantRecordSearchService(
        permissions: {AppPermissionCatalog.sessionsView},
        searchMembers: (_) async => throw StateError('not authorized'),
        searchCatalog: (_, _) async => throw StateError('not authorized'),
        searchSessionPrices: (query) async {
          calls++;
          expect(query, 'Monthly');
          return const [
            AssistantRecordResult(
              id: 'session-price-1',
              entityType: 'sessionPrice',
              title: 'Monthly package',
              subtitle: 'EGP 100.00',
              destination: AppRouteId.sessions,
              categoryAr: 'سعر حصة',
              categoryEn: 'Session price',
            ),
            AssistantRecordResult(
              id: 'wrong-route',
              entityType: 'sessionPrice',
              title: 'Invalid destination',
              subtitle: '',
              destination: AppRouteId.dashboard,
              categoryAr: '',
              categoryEn: 'Session price',
            ),
          ];
        },
      );
      final results = await authorized.search('Monthly');
      expect(calls, 1);
      expect(results, hasLength(1));
      expect(results.single.id, 'session-price-1');
      expect(results.single.destination, AppRouteId.sessions);

      final restricted = AssistantRecordSearchService(
        permissions: const {},
        searchMembers: (_) async => throw StateError('not authorized'),
        searchCatalog: (_, _) async => throw StateError('not authorized'),
        searchSessionPrices: (_) async => throw StateError('must not query'),
      );
      expect(await restricted.search('Monthly'), isEmpty);
    },
  );

  testWidgets(
    'command palette debounces search and opens the selected record',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final preferences = AssistantLocalPreferences.instance;
      await preferences.load(userId: 'record-search-widget-test');
      final currentRoute = ValueNotifier(AppRouteId.dashboard);
      final workflow = GuidedWorkflowSession();
      var searchCalls = 0;
      AppRouteId? selectedRoute;
      AssistantRecordResult? selectedRecord;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showAssistantWorkspace(
                    context: context,
                    userId: 'record-search-widget-test',
                    currentRoute: currentRoute,
                    permissions: const {AppPermissionCatalog.membersView},
                    onNavigate: (route) {
                      selectedRoute = route;
                      currentRoute.value = route;
                    },
                    onOpenRecord: (record) => selectedRecord = record,
                    quickActions: const <AssistantQuickAction>[],
                    preferences: preferences,
                    workflowSession: workflow,
                    commandMode: true,
                    recordSearch: (query) async {
                      searchCalls++;
                      expect(query, 'Mona');
                      return const [
                        AssistantRecordResult(
                          id: 'member-1',
                          entityType: 'member',
                          title: 'Mona Adel',
                          subtitle: 'LF-104',
                          destination: AppRouteId.members,
                          categoryAr: 'عضو',
                          categoryEn: 'Member',
                        ),
                      ];
                    },
                  ),
                  child: const Text('Open command palette'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open command palette'));
      await tester.pumpAndSettle();
      final recordsFilter = find.byType(ChoiceChip).at(3);
      await tester.ensureVisible(recordsFilter);
      await tester.pumpAndSettle();
      await tester.tap(recordsFilter);
      await tester.pump();
      expect(tester.widget<ChoiceChip>(recordsFilter).selected, isTrue);
      await tester.enterText(
        find.byKey(const ValueKey('assistant-search-input')),
        'Mona',
      );
      await tester.pump(const Duration(milliseconds: 249));
      expect(searchCalls, 0);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();
      expect(searchCalls, 1);
      expect(
        find.byKey(const ValueKey('assistant-record-members-member-1')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('assistant-record-members-member-1')),
      );
      await tester.pumpAndSettle();
      expect(selectedRecord?.id, 'member-1');
      expect(selectedRecord?.entityType, 'member');
      expect(selectedRoute, isNull);

      workflow.dispose();
      currentRoute.dispose();
    },
  );
}
