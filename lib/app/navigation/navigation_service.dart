import '../../security/local_auth_service.dart';
import '../../security/app_permission_catalog.dart';
import '../../features/reports/domain/gym_report.dart';
import 'app_route_registry.dart';
import 'assistant_action_registry.dart';
import 'guided_workflow_engine.dart';
import 'system_knowledge_registry.dart';

enum AssistantIntentKind {
  explainScreen,
  explainField,
  navigate,
  createMember,
  createExpense,
  recordAttendance,
  recordCheckout,
  createSession,
  diagnoseError,
  unknown,
}

class NavigationResult {
  const NavigationResult({required this.route, required this.score});
  final AppRouteDefinition route;
  final int score;
}

/// A permission-filtered local record match. Search results carry only the
/// minimum display data needed to navigate to the record's existing module.
class AssistantRecordResult {
  const AssistantRecordResult({
    required this.id,
    required this.entityType,
    required this.title,
    required this.subtitle,
    required this.destination,
    required this.categoryAr,
    required this.categoryEn,
    this.reportKind,
    this.parentId,
  });

  final String id;

  /// Stable, untranslated entity identifier used for record-level routing.
  final String entityType;
  final String title;
  final String subtitle;
  final AppRouteId destination;
  final String categoryAr;
  final String categoryEn;
  final GymReportKind? reportKind;

  /// Parent record required by destinations that surface a child record
  /// inside an existing parent details interface.
  final String? parentId;
}

/// A one-shot selection request sent through the existing in-app screen
/// switcher. `requestId` distinguishes repeated selections of the same row.
class AssistantRecordSelection {
  const AssistantRecordSelection({
    required this.id,
    required this.entityType,
    required this.requestId,
    this.reportKind,
    this.parentId,
  });

  final String id;
  final String entityType;
  final int requestId;
  final GymReportKind? reportKind;
  final String? parentId;
}

typedef AssistantRecordSearch =
    Future<List<AssistantRecordResult>> Function(String query);

typedef AssistantMemberReportSearch = Future<GymReport> Function(String query);
typedef AssistantCatalogReportSearch =
    Future<GymReport> Function(String query, Set<String> categoryKinds);
typedef AssistantTrainingLibrarySearch =
    Future<List<AssistantRecordResult>> Function(
      String query,
      Set<String> entityTypes,
    );
typedef AssistantExpenseSearch =
    Future<List<AssistantRecordResult>> Function(String query);
typedef AssistantReportRecordSearch =
    Future<List<AssistantRecordResult>> Function(
      String query,
      Set<GymReportKind> kinds,
    );
typedef AssistantProgramSearch =
    Future<List<AssistantRecordResult>> Function(
      String query,
      Set<String> programTypes,
    );
typedef AssistantEmployeeSearch =
    Future<List<AssistantRecordResult>> Function(String query);
typedef AssistantSessionPriceSearch =
    Future<List<AssistantRecordResult>> Function(String query);
typedef AssistantStoreSearch =
    Future<List<AssistantRecordResult>> Function(
      String query,
      Set<String> entityTypes,
    );
typedef AssistantSubscriptionSearch =
    Future<List<AssistantRecordResult>> Function(String query);

/// Uses the existing branch-scoped report query and exposes only the member
/// name and membership code needed for result selection.
class AssistantRecordSearchService {
  const AssistantRecordSearchService({
    required this.permissions,
    required this.searchMembers,
    required this.searchCatalog,
    this.searchTrainingLibrary,
    this.searchExpenses,
    this.searchReports,
    this.searchPrograms,
    this.searchEmployees,
    this.searchSessionPrices,
    this.searchStore,
    this.searchSubscriptions,
  });

  final Set<String> permissions;
  final AssistantMemberReportSearch searchMembers;
  final AssistantCatalogReportSearch searchCatalog;
  final AssistantTrainingLibrarySearch? searchTrainingLibrary;
  final AssistantExpenseSearch? searchExpenses;
  final AssistantReportRecordSearch? searchReports;
  final AssistantProgramSearch? searchPrograms;
  final AssistantEmployeeSearch? searchEmployees;
  final AssistantSessionPriceSearch? searchSessionPrices;
  final AssistantStoreSearch? searchStore;
  final AssistantSubscriptionSearch? searchSubscriptions;

  Future<List<AssistantRecordResult>> search(String query) async {
    if (NavigationService.normalize(query).length < 2) {
      return const [];
    }

    // Start independent, permission-filtered repository reads together. The
    // former implementation awaited each module in sequence, multiplying the
    // latency of a broad search. Fixed slots preserve deterministic round-robin
    // ordering even when repositories complete in a different order.
    final reportBase = 5;
    final programBase = reportBase + GymReportKind.values.length;
    final employeeIndex = programBase + 2;
    final sessionPriceIndex = employeeIndex + 1;
    final storeBase = sessionPriceIndex + 1;
    final subscriptionIndex = storeBase + 6;
    final resultGroups = List<List<AssistantRecordResult>>.generate(
      subscriptionIndex + 1,
      (_) => <AssistantRecordResult>[],
      growable: false,
    );
    final searches = <Future<void>>[];
    final normalizedQuery = query.trim();

    if (permissions.contains(AppPermissionCatalog.membersView)) {
      searches.add(() async {
        final report = await searchMembers(normalizedQuery);
        resultGroups[0] = [
          for (final row in report.rows.take(10))
            if (row.cells.isNotEmpty && row.cells.first.trim().isNotEmpty)
              AssistantRecordResult(
                id: row.id,
                entityType: 'member',
                title: row.cells.first,
                subtitle: row.cells.length > 1 ? row.cells[1] : row.id,
                destination: AppRouteId.members,
                categoryAr: '\\u0639\\u0636\\u0648',
                categoryEn: 'Member',
              ),
        ];
      }());
    }

    final canSearchPackages = permissions.contains(
      AppPermissionCatalog.packagesView,
    );
    final canSearchTypes = permissions.contains(
      AppPermissionCatalog.membershipTypesView,
    );
    final canSearchPrices = permissions.contains(
      AppPermissionCatalog.pricesView,
    );
    final allowedCatalogKinds = <String>{
      if (canSearchPackages) 'plan',
      if (canSearchTypes) 'type',
      if (canSearchPrices) 'price',
    };
    if (allowedCatalogKinds.isNotEmpty) {
      searches.add(() async {
        final report = await searchCatalog(
          normalizedQuery,
          allowedCatalogKinds,
        );
        final catalogResults = <AssistantRecordResult>[];
        for (final row in report.rows) {
          if (row.cells.isEmpty) continue;
          final kind = row.category;
          final (route, categoryAr, categoryEn, allowed) = switch (kind) {
            'plan' => (
              AppRouteId.packages,
              '\\u0628\\u0627\\u0642\\u0629',
              'Package',
              canSearchPackages,
            ),
            'type' => (
              AppRouteId.membershipTypes,
              '\\u0646\\u0648\\u0639 \\u0627\\u0634\\u062a\\u0631\\u0627\\u0643',
              'Membership type',
              canSearchTypes,
            ),
            'price' => (
              AppRouteId.prices,
              '\\u0633\\u0639\\u0631',
              'Price',
              canSearchPrices,
            ),
            _ => (null, '', '', false),
          };
          if (!allowed || route == null) continue;
          catalogResults.add(
            AssistantRecordResult(
              id: row.id,
              entityType: kind,
              title: row.cells[0],
              subtitle: row.cells.length > 1 ? row.cells[1] : row.id,
              destination: route,
              categoryAr: categoryAr,
              categoryEn: categoryEn,
            ),
          );
        }
        resultGroups[1] = catalogResults;
      }());
    }

    final canSearchExercises = permissions.contains(
      AppPermissionCatalog.exercisesView,
    );
    final canSearchFoods = permissions.contains(AppPermissionCatalog.foodsView);
    final allowedTrainingKinds = <String>{
      if (canSearchExercises) 'exercise',
      if (canSearchFoods) 'food',
    };
    final trainingSearch = searchTrainingLibrary;
    if (allowedTrainingKinds.isNotEmpty && trainingSearch != null) {
      searches.add(() async {
        final libraryResults = await trainingSearch(
          normalizedQuery,
          allowedTrainingKinds,
        );
        resultGroups[2] = [
          for (final result in libraryResults)
            if (canSearchExercises &&
                result.entityType == 'exercise' &&
                result.destination == AppRouteId.exercises)
              result,
        ];
        resultGroups[3] = [
          for (final result in libraryResults)
            if (canSearchFoods &&
                result.entityType == 'food' &&
                result.destination == AppRouteId.foods)
              result,
        ];
      }());
    }

    final expenseSearch = searchExpenses;
    if (permissions.contains(AppPermissionCatalog.expensesView) &&
        expenseSearch != null) {
      searches.add(() async {
        final expenseResults = await expenseSearch(normalizedQuery);
        resultGroups[4] = [
          for (final result in expenseResults)
            if (result.entityType == 'expense' &&
                result.destination == AppRouteId.expenses)
              result,
        ];
      }());
    }

    final canSearchReports = permissions.contains(
      AppPermissionCatalog.reportsView,
    );
    final permittedReportKinds = <GymReportKind>{
      if (canSearchReports &&
          permissions.contains(AppPermissionCatalog.attendanceView))
        GymReportKind.attendance,
      if (canSearchReports &&
          permissions.contains(AppPermissionCatalog.sessionsView))
        GymReportKind.sessions,
      if (canSearchReports &&
          permissions.contains(AppPermissionCatalog.membersView))
        GymReportKind.freezes,
      if (canSearchReports &&
          permissions.contains(AppPermissionCatalog.reportsFinancial)) ...{
        GymReportKind.subscriptions,
        GymReportKind.collections,
        GymReportKind.refunds,
        GymReportKind.adjustments,
        GymReportKind.balances,
      },
    };
    final reportSearch = searchReports;
    if (permittedReportKinds.isNotEmpty && reportSearch != null) {
      searches.add(() async {
        final reportResults = await reportSearch(
          normalizedQuery,
          permittedReportKinds,
        );
        for (final kind in permittedReportKinds) {
          resultGroups[reportBase + kind.index] = [
            for (final result in reportResults)
              if (result.destination == AppRouteId.reports &&
                  result.reportKind == kind &&
                  result.entityType == 'report:${kind.name}')
                result,
          ];
        }
      }());
    }

    final canSearchWorkoutPlans = permissions.contains(
      AppPermissionCatalog.workoutPlansView,
    );
    final canSearchNutritionPlans = permissions.contains(
      AppPermissionCatalog.nutritionPlansView,
    );
    final permittedProgramTypes = <String>{
      if (canSearchWorkoutPlans) 'workoutPlan',
      if (canSearchNutritionPlans) 'nutritionPlan',
    };
    final programSearch = searchPrograms;
    if (permittedProgramTypes.isNotEmpty && programSearch != null) {
      searches.add(() async {
        final programResults = await programSearch(
          normalizedQuery,
          permittedProgramTypes,
        );
        for (final type in ['workoutPlan', 'nutritionPlan']) {
          if (!permittedProgramTypes.contains(type)) continue;
          final destination = type == 'workoutPlan'
              ? AppRouteId.workoutPlans
              : AppRouteId.nutritionPlans;
          final index = type == 'workoutPlan' ? programBase : programBase + 1;
          resultGroups[index] = [
            for (final result in programResults)
              if (result.entityType == type &&
                  result.destination == destination)
                result,
          ];
        }
      }());
    }

    final employeeSearch = searchEmployees;
    if (permissions.contains(AppPermissionCatalog.usersView) &&
        employeeSearch != null) {
      searches.add(() async {
        final employeeResults = await employeeSearch(normalizedQuery);
        resultGroups[employeeIndex] = [
          for (final result in employeeResults)
            if (result.entityType == 'employee' &&
                result.destination == AppRouteId.usersAccess)
              result,
        ];
      }());
    }

    final sessionPriceSearch = searchSessionPrices;
    if (permissions.contains(AppPermissionCatalog.sessionsView) &&
        sessionPriceSearch != null) {
      searches.add(() async {
        final sessionPriceResults = await sessionPriceSearch(normalizedQuery);
        resultGroups[sessionPriceIndex] = [
          for (final result in sessionPriceResults)
            if (result.entityType == 'sessionPrice' &&
                result.destination == AppRouteId.sessions)
              result,
        ];
      }());
    }

    final storeSearch = searchStore;
    final storeEntityPermissions = <String, Set<String>>{
      'storeProduct': {
        AppRouteRegistry.of(AppRouteId.storeProducts).permissionCode,
      },
      'storeCustomer': {
        AppRouteRegistry.of(AppRouteId.storeCustomers).permissionCode,
      },
      'storeSupplier': {
        AppRouteRegistry.of(AppRouteId.storeSuppliers).permissionCode,
        AppPermissionCatalog.storePurchases,
      },
      'storeSale': {
        AppRouteRegistry.of(AppRouteId.storeSales).permissionCode,
        AppPermissionCatalog.storeSales,
      },
      'storePurchase': {
        AppRouteRegistry.of(AppRouteId.storePurchases).permissionCode,
        AppPermissionCatalog.storePurchases,
        AppPermissionCatalog.storeReports,
      },
      'storeReturn': {
        AppRouteRegistry.of(AppRouteId.storeReturns).permissionCode,
        AppPermissionCatalog.storeReturns,
        AppPermissionCatalog.storeReports,
      },
    };
    final storeDestinations = <String, AppRouteId>{
      'storeProduct': AppRouteId.storeProducts,
      'storeCustomer': AppRouteId.storeCustomers,
      'storeSupplier': AppRouteId.storeSuppliers,
      'storeSale': AppRouteId.storeSales,
      'storePurchase': AppRouteId.storePurchases,
      'storeReturn': AppRouteId.storeReturns,
    };
    final permittedStoreTypes = storeEntityPermissions.entries
        .where((entry) => entry.value.every(permissions.contains))
        .map((entry) => entry.key)
        .toSet();
    if (storeSearch != null && permittedStoreTypes.isNotEmpty) {
      searches.add(() async {
        final storeResults = await storeSearch(
          normalizedQuery,
          permittedStoreTypes,
        );
        for (var index = 0; index < storeDestinations.length; index++) {
          final type = storeDestinations.keys.elementAt(index);
          if (!permittedStoreTypes.contains(type)) continue;
          resultGroups[storeBase + index] = [
            for (final result in storeResults)
              if (result.entityType == type &&
                  storeDestinations[type] == result.destination)
                result,
          ];
        }
      }());
    }

    final subscriptionSearch = searchSubscriptions;
    if (permissions.contains(AppPermissionCatalog.subscriptionsView) &&
        permissions.contains(AppPermissionCatalog.membersDetails) &&
        subscriptionSearch != null) {
      searches.add(() async {
        final subscriptionResults = await subscriptionSearch(normalizedQuery);
        resultGroups[subscriptionIndex] = [
          for (final result in subscriptionResults)
            if (result.entityType == 'subscription' &&
                result.destination == AppRouteId.activeSubscriptions &&
                result.parentId != null &&
                result.parentId!.isNotEmpty)
              result,
        ];
      }());
    }

    await Future.wait(searches);

    // Round-robin the bounded repositories so a broad match in one table does
    // not hide every result from the other authorized entity types.
    final offsets = List<int>.filled(resultGroups.length, 0);
    final results = <AssistantRecordResult>[];
    var foundMore = true;
    while (results.length < 10 && foundMore) {
      foundMore = false;
      for (var index = 0; index < resultGroups.length; index++) {
        final group = resultGroups[index];
        final offset = offsets[index];
        if (offset >= group.length) continue;
        results.add(group[offset]);
        offsets[index] = offset + 1;
        foundMore = true;
        if (results.length == 10) break;
      }
    }
    return results;
  }
}

/// Shared permission-aware route search and local intent classification.
/// Route execution remains delegated to the existing app screen switcher.
class NavigationService {
  const NavigationService();

  bool canOpen(AppRouteDefinition route, Set<String> permissions) =>
      permissions.contains(route.permissionCode);

  List<NavigationResult> search(
    String query,
    Set<String> permissions, {
    AppRouteId? currentRoute,
  }) {
    final term = normalize(query);
    if (term.isEmpty) return const [];
    final results = <NavigationResult>[];
    for (final route in AppRouteRegistry.routes) {
      if (!canOpen(route, permissions)) continue;
      final knowledge = SystemKnowledgeRegistry.forRoute(route.id);
      final candidates = <String>[
        route.label,
        route.routeName,
        route.sidebarKey,
        ...?knowledge?.aliasesAr,
        ...?knowledge?.aliasesEn,
      ].map(normalize).toList(growable: false);
      var score = 0;
      for (final candidate in candidates) {
        if (candidate == term) score = score < 100 ? 100 : score;
        if (candidate.startsWith(term) && score < 80) score = 80;
        if (candidate.contains(term) && score < 60) score = 60;
        if (term.contains(candidate) && candidate.length > 2 && score < 45) {
          score = 45;
        }
      }
      if (score == 0) {
        final words = term.split(' ').where((word) => word.length > 1);
        final matches = words
            .where(
              (word) => candidates.any((candidate) => candidate.contains(word)),
            )
            .length;
        if (matches > 0) score = 15 + matches * 10;
      }
      if (score > 0) {
        if (route.id == currentRoute) score += 3;
        results.add(NavigationResult(route: route, score: score));
      }
    }
    results.sort((a, b) => b.score.compareTo(a.score));
    return results;
  }

  AssistantIntentKind classify(String input) {
    final value = normalize(input);
    if (_matches(value, [
      'اشرح الشاشة',
      'الشاشة دي بتعمل ايه',
      'explain this screen',
      'what is this screen',
    ])) {
      return AssistantIntentKind.explainScreen;
    }
    if (_matches(value, [
      'اشرح الحقل',
      'الزر ده',
      'مش فاهم الحقل',
      'explain this field',
      'what does this button',
    ])) {
      return AssistantIntentKind.explainField;
    }
    if (_matches(value, [
      'ليه العملية',
      'مش بتتحفظ',
      'خطا',
      'خطأ',
      'unique constraint',
      'sync_outbox',
      'sequence collision',
      '2067',
      'error',
      'failed',
      'not saving',
    ])) {
      return AssistantIntentKind.diagnoseError;
    }
    if (_matches(value, [
      'عايز اضيف عضو',
      'محتاج اضيف عضو',
      'عايز اسجل عضو',
      'اضيف عضو',
      'اضافة عضو',
      'إضافة عضو',
      'عضو جديد',
      'مشترك جديد',
      'add member',
      'new member',
    ])) {
      return AssistantIntentKind.createMember;
    }
    if (_matches(value, [
      'عايز اضيف مصروف',
      'محتاج اضيف مصروف',
      'عايز اسجل مصروف',
      'اضيف مصروف',
      'إضافة مصروف',
      'مصروف جديد',
      'add expense',
      'new expense',
    ])) {
      return AssistantIntentKind.createExpense;
    }
    if (_matches(value, [
      '\u0627\u0636\u064a\u0641 \u062d\u0635\u0629',
      '\u0627\u0636\u0627\u0641\u0629 \u062d\u0635\u0629',
      '\u0633\u062c\u0644 \u062d\u0635\u0629',
      '\u062a\u0633\u062c\u064a\u0644 \u062d\u0635\u0629',
      'add session',
      'new session',
      'record session',
    ])) {
      return AssistantIntentKind.createSession;
    }
    if (_matches(value, [
      '\u0633\u062c\u0644 \u062d\u0636\u0648\u0631',
      '\u0627\u0633\u062c\u0644 \u062d\u0636\u0648\u0631',
      '\u062a\u0633\u062c\u064a\u0644 \u062d\u0636\u0648\u0631',
      '\u062f\u062e\u0648\u0644 \u0639\u0636\u0648',
      'record attendance',
      'member check in',
      'check in',
    ])) {
      return AssistantIntentKind.recordAttendance;
    }
    if (_matches(value, [
      '\u0633\u062c\u0644 \u0627\u0646\u0635\u0631\u0627\u0641',
      '\u0627\u0633\u062c\u0644 \u0627\u0646\u0635\u0631\u0627\u0641',
      '\u062a\u0633\u062c\u064a\u0644 \u0627\u0646\u0635\u0631\u0627\u0641',
      '\u062e\u0631\u0648\u062c \u0639\u0636\u0648',
      'record check out',
      'member check out',
      'check out',
    ])) {
      return AssistantIntentKind.recordCheckout;
    }
    if (_matches(value, [
      'افتح',
      'اذهب',
      'وصلني',
      'عايز',
      'اريد',
      'أريد',
      'open ',
      'go to ',
      'show me',
    ])) {
      return AssistantIntentKind.navigate;
    }
    return AssistantIntentKind.unknown;
  }

  static bool _matches(String input, List<String> phrases) =>
      phrases.any((phrase) => input.contains(normalize(phrase)));

  static String normalize(String input) {
    var value = input.toLowerCase().trim();
    const diacritics = '\u064B\u064C\u064D\u064E\u064F\u0650\u0651\u0652\u0670';
    value = value.replaceAll(RegExp('[$diacritics]'), '');
    value = value
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    for (final filler in ['عايز', 'عاوزه', 'اريد', 'لو سمحت', 'من فضلك']) {
      value = value.replaceAll(
        RegExp(r'(^| )' + RegExp.escape(filler) + r'(?= |$)'),
        ' ',
      );
    }
    return value.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}

/// Effective permissions are provided by the application session, never
/// inferred from the role label alone.
extension AssistantPermissionAccess on LocalStaffSession {
  bool canOpenRoute(AppRouteDefinition route) =>
      hasPermission(route.permissionCode);
}

abstract final class AssistantKnowledgeCoverage {
  static Map<String, Object> report() {
    final routes = AppRouteRegistry.routes;
    final documented = routes
        .where((route) => SystemKnowledgeRegistry.screens.containsKey(route.id))
        .length;
    return {
      'knowledgeVersion': SystemKnowledgeRegistry.version,
      'discoveredRoutes': routes.length,
      'documentedRouteDestinations': documented,
      'registeredQuickActions': AssistantActionRegistry.definitions.length,
      'registeredGuidedWorkflows': GuidedWorkflowRegistry.workflows.length,
      'registeredGuideTargets':
          GuidedWorkflowRegistry.registeredTargetIds.length,
      'routePermissionMappings': routes
          .map((route) => route.permissionCode)
          .toSet()
          .length,
      'routeCoveragePercent': routes.isEmpty
          ? 100
          : documented * 100 / routes.length,
      'undocumentedRouteIds': SystemKnowledgeRegistry.uncoveredRoutes
          .map((route) => route.id.name)
          .toList(growable: false),
      'fieldCoverage':
          'Not exhaustive; ${GuidedWorkflowRegistry.registeredTargetIds.length} stable targets are registered across member and expense registration.',
      'actionCoverage':
          'Not exhaustive; ${AssistantActionRegistry.definitions.length} allow-listed Quick Create/navigation actions are registered.',
      'workflowCoverage':
          'Not exhaustive; ${GuidedWorkflowRegistry.workflows.length} workflows are instrumented end-to-end; remaining operations require target and completion registration.',
    };
  }
}
