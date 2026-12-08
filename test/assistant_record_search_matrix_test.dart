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
    'all 26 searchable record types fail closed across permission matrix',
    () async {
      final cases = _recordSearchCases();
      expect(cases, hasLength(26));

      for (final recordCase in cases) {
        final allowed = await _serviceFor(
          recordCase,
          recordCase.permissions,
        ).search('matrix query');
        expect(
          allowed.map((result) => result.id).toSet(),
          recordCase.expectedIds,
          reason: '${recordCase.entityType}: authorized exact result(s)',
        );
        expect(
          allowed.every(
            (result) =>
                result.entityType == recordCase.entityType &&
                result.destination == recordCase.destination,
          ),
          isTrue,
          reason: '${recordCase.entityType}: stable type and registered route',
        );

        for (final missingPermission in recordCase.permissions) {
          final denied = Set<String>.of(recordCase.permissions)
            ..remove(missingPermission);
          expect(
            await _serviceFor(recordCase, denied).search('matrix query'),
            isEmpty,
            reason:
                '${recordCase.entityType}: missing $missingPermission must deny search',
          );
        }

        expect(
          await _serviceFor(
            recordCase,
            recordCase.permissions,
            missingRecord: true,
          ).search('matrix query'),
          isEmpty,
          reason:
              '${recordCase.entityType}: deleted, unavailable, or out-of-scope rows are absent from the authoritative query',
        );
      }
    },
  );

  testWidgets(
    'a late stale record-search response cannot replace current results',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final preferences = AssistantLocalPreferences.instance;
      await preferences.load(userId: 'record-search-stale-matrix');
      final oldResponse = Completer<List<AssistantRecordResult>>();
      final currentRoute = ValueNotifier(AppRouteId.dashboard);
      final workflow = GuidedWorkflowSession();
      final effectivePermissions = <String>{AppPermissionCatalog.membersView};
      var openedRecords = 0;
      final stale = _testRecord('stale-member', 'member', AppRouteId.members);
      final current = _testRecord(
        'current-member',
        'member',
        AppRouteId.members,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showAssistantWorkspace(
                    context: context,
                    userId: 'record-search-stale-matrix',
                    currentRoute: currentRoute,
                    permissions: effectivePermissions,
                    onNavigate: (_) {},
                    onOpenRecord: (_) => openedRecords++,
                    quickActions: const <AssistantQuickAction>[],
                    preferences: preferences,
                    workflowSession: workflow,
                    commandMode: true,
                    recordSearch: (query) => query == 'older query'
                        ? oldResponse.future
                        : Future.value([current]),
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
      await tester.tap(recordsFilter);
      await tester.pump();
      final search = find.byKey(const ValueKey('assistant-search-input'));
      await tester.enterText(search, 'older query');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(oldResponse.isCompleted, isFalse);

      await tester.enterText(search, 'current query');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(
        find.byKey(const ValueKey('assistant-record-members-current-member')),
        findsOneWidget,
      );

      oldResponse.complete([stale]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(
        find.byKey(const ValueKey('assistant-record-members-current-member')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('assistant-record-members-stale-member')),
        findsNothing,
      );

      // A result can outlive an effective-permission change. Selection must
      // recheck the current permission set before invoking the record opener.
      effectivePermissions.clear();
      await tester.tap(
        find.byKey(const ValueKey('assistant-record-members-current-member')),
      );
      await tester.pump();
      expect(openedRecords, 0);
      expect(tester.takeException(), isNull);

      workflow.dispose();
      currentRoute.dispose();
    },
  );
}

class _RecordSearchCase {
  const _RecordSearchCase({
    required this.entityType,
    required this.destination,
    required this.permissions,
    required this.expectedIds,
    this.reportKind,
    this.catalogKind,
  });

  final String entityType;
  final AppRouteId destination;
  final Set<String> permissions;
  final Set<String> expectedIds;
  final GymReportKind? reportKind;
  final String? catalogKind;
}

List<_RecordSearchCase> _recordSearchCases() {
  final reports = <_RecordSearchCase>[
    _reportCase(GymReportKind.attendance, AppPermissionCatalog.attendanceView),
    _reportCase(GymReportKind.sessions, AppPermissionCatalog.sessionsView),
    _reportCase(GymReportKind.freezes, AppPermissionCatalog.membersView),
    _reportCase(
      GymReportKind.subscriptions,
      AppPermissionCatalog.reportsFinancial,
    ),
    _reportCase(
      GymReportKind.collections,
      AppPermissionCatalog.reportsFinancial,
    ),
    _reportCase(GymReportKind.refunds, AppPermissionCatalog.reportsFinancial),
    _reportCase(
      GymReportKind.adjustments,
      AppPermissionCatalog.reportsFinancial,
    ),
    _reportCase(GymReportKind.balances, AppPermissionCatalog.reportsFinancial),
  ];
  final store = <_RecordSearchCase>[
    _storeCase('storeProduct', AppRouteId.storeProducts, const {}, const {
      'store-product',
    }),
    _storeCase('storeCustomer', AppRouteId.storeCustomers, const {}, const {
      'store-customer',
    }),
    _storeCase(
      'storeSupplier',
      AppRouteId.storeSuppliers,
      {AppPermissionCatalog.storePurchases},
      const {'store-supplier'},
    ),
    _storeCase(
      'storeSale',
      AppRouteId.storeSales,
      {AppPermissionCatalog.storeSales},
      const {'store-sale'},
    ),
    _storeCase(
      'storePurchase',
      AppRouteId.storePurchases,
      {AppPermissionCatalog.storePurchases, AppPermissionCatalog.storeReports},
      const {'store-purchase'},
    ),
    _storeCase(
      'storeReturn',
      AppRouteId.storeReturns,
      {AppPermissionCatalog.storeReturns, AppPermissionCatalog.storeReports},
      const {'store-sale-return', 'store-purchase-return'},
    ),
  ];

  return [
    _RecordSearchCase(
      entityType: 'member',
      destination: AppRouteId.members,
      permissions: {AppPermissionCatalog.membersView},
      expectedIds: const {'member-exact'},
    ),
    _RecordSearchCase(
      entityType: 'subscription',
      destination: AppRouteId.activeSubscriptions,
      permissions: {
        AppPermissionCatalog.subscriptionsView,
        AppPermissionCatalog.membersDetails,
      },
      expectedIds: const {'subscription-exact'},
    ),
    _catalogCase(
      'plan',
      AppRouteId.packages,
      AppPermissionCatalog.packagesView,
    ),
    _catalogCase(
      'type',
      AppRouteId.membershipTypes,
      AppPermissionCatalog.membershipTypesView,
    ),
    _catalogCase('price', AppRouteId.prices, AppPermissionCatalog.pricesView),
    _RecordSearchCase(
      entityType: 'exercise',
      destination: AppRouteId.exercises,
      permissions: {AppPermissionCatalog.exercisesView},
      expectedIds: const {'exercise-exact'},
    ),
    _RecordSearchCase(
      entityType: 'food',
      destination: AppRouteId.foods,
      permissions: {AppPermissionCatalog.foodsView},
      expectedIds: const {'food-exact'},
    ),
    _RecordSearchCase(
      entityType: 'expense',
      destination: AppRouteId.expenses,
      permissions: {AppPermissionCatalog.expensesView},
      expectedIds: const {'expense-exact'},
    ),
    ...reports,
    _RecordSearchCase(
      entityType: 'workoutPlan',
      destination: AppRouteId.workoutPlans,
      permissions: {AppPermissionCatalog.workoutPlansView},
      expectedIds: const {'workoutPlan-exact'},
    ),
    _RecordSearchCase(
      entityType: 'nutritionPlan',
      destination: AppRouteId.nutritionPlans,
      permissions: {AppPermissionCatalog.nutritionPlansView},
      expectedIds: const {'nutritionPlan-exact'},
    ),
    _RecordSearchCase(
      entityType: 'employee',
      destination: AppRouteId.usersAccess,
      permissions: {AppPermissionCatalog.usersView},
      expectedIds: const {'employee-exact'},
    ),
    _RecordSearchCase(
      entityType: 'sessionPrice',
      destination: AppRouteId.sessions,
      permissions: {AppPermissionCatalog.sessionsView},
      expectedIds: const {'sessionPrice-exact'},
    ),
    ...store,
  ];
}

_RecordSearchCase _reportCase(GymReportKind kind, String specificPermission) =>
    _RecordSearchCase(
      entityType: 'report:${kind.name}',
      destination: AppRouteId.reports,
      permissions: {AppPermissionCatalog.reportsView, specificPermission},
      expectedIds: {'report-${kind.name}-exact'},
      reportKind: kind,
    );

_RecordSearchCase _catalogCase(
  String kind,
  AppRouteId destination,
  String permission,
) => _RecordSearchCase(
  entityType: kind,
  destination: destination,
  permissions: {permission},
  expectedIds: {'$kind-exact'},
  catalogKind: kind,
);

_RecordSearchCase _storeCase(
  String entityType,
  AppRouteId route,
  Set<String> additionalPermissions,
  Set<String> ids,
) => _RecordSearchCase(
  entityType: entityType,
  destination: route,
  permissions: {
    AppRouteRegistry.of(route).permissionCode,
    ...additionalPermissions,
  },
  expectedIds: ids,
);

AssistantRecordSearchService _serviceFor(
  _RecordSearchCase recordCase,
  Set<String> permissions, {
  bool missingRecord = false,
}) {
  final records = missingRecord
      ? <AssistantRecordResult>[]
      : [
          for (final id in recordCase.expectedIds)
            _testRecord(
              id,
              recordCase.entityType,
              recordCase.destination,
              reportKind: recordCase.reportKind,
              parentId: recordCase.entityType == 'subscription'
                  ? 'member-parent'
                  : null,
            ),
        ];
  GymReport report(GymReportKind kind, {GymReportRow? row}) => GymReport(
    filter: GymReportFilter(kind: kind),
    rows: row == null ? const [] : [row],
    count: row == null ? 0 : 1,
    branchName: 'Test branch',
  );

  final catalogKind = recordCase.catalogKind;
  final catalogRow = catalogKind == null || missingRecord
      ? null
      : GymReportRow(
          '$catalogKind-exact',
          const ['Exact catalog record', 'record-code'],
          rawCells: ['Exact catalog record', 'record-code', catalogKind],
          category: catalogKind,
        );
  final memberRow = recordCase.entityType == 'member' && !missingRecord
      ? const GymReportRow('member-exact', ['Exact member', 'LF-MATRIX'])
      : null;
  return AssistantRecordSearchService(
    permissions: permissions,
    searchMembers: (_) async => report(GymReportKind.members, row: memberRow),
    searchCatalog: (_, kinds) async => report(
      GymReportKind.catalog,
      row: kinds.contains(catalogKind) ? catalogRow : null,
    ),
    searchTrainingLibrary: (_, kinds) async => [
      for (final record in records)
        if (kinds.contains(record.entityType)) record,
    ],
    searchExpenses: (_) async =>
        recordCase.entityType == 'expense' ? records : const [],
    searchReports: (_, kinds) async => [
      for (final record in records)
        if (record.reportKind != null && kinds.contains(record.reportKind))
          record,
    ],
    searchPrograms: (_, kinds) async => [
      for (final record in records)
        if (kinds.contains(record.entityType)) record,
    ],
    searchEmployees: (_) async =>
        recordCase.entityType == 'employee' ? records : const [],
    searchSessionPrices: (_) async =>
        recordCase.entityType == 'sessionPrice' ? records : const [],
    searchStore: (_, _) async => records,
    searchSubscriptions: (_) async =>
        recordCase.entityType == 'subscription' ? records : const [],
  );
}

AssistantRecordResult _testRecord(
  String id,
  String entityType,
  AppRouteId destination, {
  GymReportKind? reportKind,
  String? parentId,
}) => AssistantRecordResult(
  id: id,
  entityType: entityType,
  title: 'Exact $entityType',
  subtitle: 'Test branch',
  destination: destination,
  categoryAr: entityType,
  categoryEn: entityType,
  reportKind: reportKind,
  parentId: parentId,
);
