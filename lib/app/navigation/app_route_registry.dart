import '../../l10n/logic_fit_localizations.dart';
import 'package:flutter/material.dart';

import '../../security/local_auth_service.dart';
import '../../domain/app_brand.dart';
import '../../security/app_permission_catalog.dart';

enum AppRouteId {
  storeDashboard,
  storeProducts,
  storeSales,
  storePurchases,
  storeSuppliers,
  storeInventory,
  storeCustomers,
  storeReturns,
  storeReports,
  dashboard,
  members,
  attendance,
  packages,
  prices,
  membershipTypes,
  activeSubscriptions,
  sessions,
  expenses,
  reports,
  branches,
  settings,
  usersAccess,
  exercises,
  muscles,
  foods,
  workoutPlans,
  nutritionPlans,
}

enum NavigationGroupId { workspace, subscriptions, overview, training, store }

extension NavigationGroupMetadata on NavigationGroupId {
  String get labelKey => switch (this) {
    NavigationGroupId.workspace => 'workspace81c6aa',
    NavigationGroupId.subscriptions => 'memberships004eb9',
    NavigationGroupId.overview => 'overview90a91c',
    NavigationGroupId.training => 'trainingAndNutrition',
    NavigationGroupId.store => 'storeSectionTitle',
  };
  String get groupKey => name;
  String get sectionId => 'sidebar-$name-section';
}

class AppRouteDefinition {
  const AppRouteDefinition({
    required this.id,
    required this.routeName,
    required this.labelKey,
    required this.icon,
    required this.requiredRole,
    this.navigationKey,
    this.primary = false,
    this.identityColor = const Color(0xFFE59500),
  });

  final AppRouteId id;
  final String routeName;
  final String labelKey;
  String get label => L10n.current.message(labelKey);
  final IconData icon;
  final StaffRole requiredRole;

  /// Stable identifier shared by route selection and its sidebar entry.
  /// It defaults to the route enum name when no legacy label key is needed.
  final String? navigationKey;
  String get sidebarKey => navigationKey ?? id.name;
  final bool primary;
  final Color identityColor;

  NavigationGroupId get groupId => switch (id) {
    AppRouteId.dashboard ||
    AppRouteId.members ||
    AppRouteId.attendance => NavigationGroupId.workspace,
    AppRouteId.packages ||
    AppRouteId.prices ||
    AppRouteId.membershipTypes ||
    AppRouteId.activeSubscriptions ||
    AppRouteId.sessions ||
    AppRouteId.expenses => NavigationGroupId.subscriptions,
    AppRouteId.reports ||
    AppRouteId.branches ||
    AppRouteId.settings ||
    AppRouteId.usersAccess => NavigationGroupId.overview,
    AppRouteId.exercises ||
    AppRouteId.muscles ||
    AppRouteId.foods ||
    AppRouteId.workoutPlans ||
    AppRouteId.nutritionPlans => NavigationGroupId.training,
    AppRouteId.storeDashboard ||
    AppRouteId.storeProducts ||
    AppRouteId.storeSales ||
    AppRouteId.storePurchases ||
    AppRouteId.storeSuppliers ||
    AppRouteId.storeInventory ||
    AppRouteId.storeCustomers ||
    AppRouteId.storeReturns ||
    AppRouteId.storeReports => NavigationGroupId.store,
  };

  bool canAccess(StaffRole role) => role.index <= requiredRole.index;

  String get permissionCode => switch (id) {
    AppRouteId.dashboard => AppPermissionCatalog.dashboard,
    AppRouteId.members => AppPermissionCatalog.membersView,
    AppRouteId.attendance => AppPermissionCatalog.attendanceView,
    AppRouteId.packages => AppPermissionCatalog.packagesView,
    AppRouteId.prices => AppPermissionCatalog.pricesView,
    AppRouteId.membershipTypes => AppPermissionCatalog.membershipTypesView,
    AppRouteId.activeSubscriptions => AppPermissionCatalog.subscriptionsView,
    AppRouteId.sessions => AppPermissionCatalog.sessionsView,
    AppRouteId.expenses => AppPermissionCatalog.expensesView,
    AppRouteId.reports => AppPermissionCatalog.reportsView,
    AppRouteId.branches => AppPermissionCatalog.branchesView,
    AppRouteId.settings => AppPermissionCatalog.settingsView,
    AppRouteId.usersAccess => AppPermissionCatalog.usersView,
    AppRouteId.exercises => AppPermissionCatalog.exercisesView,
    AppRouteId.muscles => AppPermissionCatalog.musclesView,
    AppRouteId.foods => AppPermissionCatalog.foodsView,
    AppRouteId.workoutPlans => AppPermissionCatalog.workoutPlansView,
    AppRouteId.nutritionPlans => AppPermissionCatalog.nutritionPlansView,
    _ => 'route.${id.name}.view',
  };
}

abstract final class AppRouteRegistry {
  static const routes = <AppRouteDefinition>[
    AppRouteDefinition(
      id: AppRouteId.storeDashboard,
      routeName: '/store',
      labelKey: 'storeDashboard',
      icon: Icons.storefront_outlined,
      requiredRole: StaffRole.manager,
    ),
    AppRouteDefinition(
      id: AppRouteId.storeProducts,
      routeName: '/store/products',
      labelKey: 'storeProducts',
      icon: Icons.inventory_2_outlined,
      requiredRole: StaffRole.staff,
    ),
    AppRouteDefinition(
      id: AppRouteId.storeSales,
      routeName: '/store/sales',
      labelKey: 'storeSales',
      icon: Icons.point_of_sale,
      requiredRole: StaffRole.staff,
    ),
    AppRouteDefinition(
      id: AppRouteId.storePurchases,
      routeName: '/store/purchases',
      labelKey: 'storePurchases',
      icon: Icons.shopping_cart_outlined,
      requiredRole: StaffRole.manager,
    ),
    AppRouteDefinition(
      id: AppRouteId.storeSuppliers,
      routeName: '/store/suppliers',
      labelKey: 'storeSuppliers',
      icon: Icons.local_shipping_outlined,
      requiredRole: StaffRole.manager,
    ),
    AppRouteDefinition(
      id: AppRouteId.storeInventory,
      routeName: '/store/inventory',
      labelKey: 'storeInventory',
      icon: Icons.warehouse_outlined,
      requiredRole: StaffRole.manager,
    ),
    AppRouteDefinition(
      id: AppRouteId.storeCustomers,
      routeName: '/store/customers',
      labelKey: 'storeCustomers',
      icon: Icons.account_balance_wallet_outlined,
      requiredRole: StaffRole.staff,
    ),
    AppRouteDefinition(
      id: AppRouteId.storeReturns,
      routeName: '/store/returns',
      labelKey: 'storeReturns',
      icon: Icons.assignment_return_outlined,
      requiredRole: StaffRole.manager,
    ),
    AppRouteDefinition(
      id: AppRouteId.storeReports,
      routeName: '/store/reports',
      labelKey: 'storeReports',
      icon: Icons.query_stats,
      requiredRole: StaffRole.manager,
    ),
    AppRouteDefinition(
      id: AppRouteId.sessions,
      routeName: '/sessions',
      labelKey: 'sessionsTitle',
      icon: Icons.confirmation_number_outlined,
      requiredRole: StaffRole.staff,
    ),
    AppRouteDefinition(
      id: AppRouteId.expenses,
      routeName: '/expenses',
      labelKey: 'expensesTitle',
      icon: Icons.receipt_long_outlined,
      requiredRole: StaffRole.staff,
    ),
    AppRouteDefinition(
      id: AppRouteId.dashboard,
      routeName: '/dashboard',
      labelKey: 'dashboard2d36ae',
      icon: Icons.space_dashboard_rounded,
      requiredRole: StaffRole.staff,
      primary: true,
      identityColor: Color(0xFFE59500),
    ),
    AppRouteDefinition(
      id: AppRouteId.members,
      routeName: '/members',
      labelKey: 'members65a78e',
      icon: Icons.groups_rounded,
      requiredRole: StaffRole.staff,
      primary: true,
      identityColor: Color(0xFFE59500),
    ),
    AppRouteDefinition(
      id: AppRouteId.attendance,
      routeName: '/attendance',
      labelKey: 'attendanceCheckout9e99a9',
      icon: Icons.qr_code_scanner_rounded,
      requiredRole: StaffRole.staff,
      primary: true,
      identityColor: Color(0xFFE59500),
    ),
    AppRouteDefinition(
      id: AppRouteId.packages,
      routeName: '/packages',
      labelKey: 'packagesbb94fc',
      icon: Icons.inventory_2_outlined,
      requiredRole: StaffRole.staff,
      primary: true,
      identityColor: Color(0xFFE59500),
    ),
    AppRouteDefinition(
      id: AppRouteId.prices,
      routeName: '/prices',
      labelKey: 'pricesd3d452',
      icon: Icons.sell_outlined,
      requiredRole: StaffRole.staff,
      primary: true,
      identityColor: Color(0xFFE59500),
    ),
    AppRouteDefinition(
      id: AppRouteId.membershipTypes,
      routeName: '/membership-types',
      labelKey: 'membershipTypes07f04a',
      icon: Icons.calendar_month_outlined,
      requiredRole: StaffRole.staff,
      primary: true,
      navigationKey: 'membership-types',
      identityColor: Color(0xFFE59500),
    ),
    AppRouteDefinition(
      id: AppRouteId.activeSubscriptions,
      routeName: '/subscriptions/active',
      labelKey: 'activeMemberships66c56f',
      icon: Icons.check_circle_outline_rounded,
      requiredRole: StaffRole.staff,
      navigationKey: 'active-subscriptions',
    ),
    AppRouteDefinition(
      id: AppRouteId.reports,
      routeName: '/reports',
      labelKey: 'reportsFinanceb47f7d',
      icon: Icons.analytics_outlined,
      requiredRole: StaffRole.staff,
    ),
    AppRouteDefinition(
      id: AppRouteId.branches,
      routeName: '/branches',
      labelKey: 'branchesSectionsbbfe90',
      icon: Icons.account_tree_outlined,
      requiredRole: StaffRole.staff,
    ),
    AppRouteDefinition(
      id: AppRouteId.settings,
      routeName: '/settings',
      labelKey: 'settings90b6c8',
      icon: Icons.settings_outlined,
      requiredRole: StaffRole.staff,
    ),
    AppRouteDefinition(
      id: AppRouteId.usersAccess,
      routeName: '/users-access',
      labelKey: 'usersAndAccess',
      icon: Icons.manage_accounts_outlined,
      requiredRole: StaffRole.owner,
      navigationKey: 'users-access',
    ),
    AppRouteDefinition(
      id: AppRouteId.exercises,
      routeName: '/training/exercises',
      labelKey: 'trainingExercises',
      icon: Icons.fitness_center_rounded,
      requiredRole: StaffRole.staff,
      navigationKey: 'exercises',
    ),
    AppRouteDefinition(
      id: AppRouteId.muscles,
      routeName: '/training/muscles',
      labelKey: 'trainingMuscles',
      icon: Icons.accessibility_new_rounded,
      requiredRole: StaffRole.staff,
    ),
    AppRouteDefinition(
      id: AppRouteId.foods,
      routeName: '/training/foods',
      labelKey: 'trainingFoods',
      icon: Icons.restaurant_menu_rounded,
      requiredRole: StaffRole.staff,
    ),
    AppRouteDefinition(
      id: AppRouteId.workoutPlans,
      routeName: '/programs/workout',
      labelKey: 'workoutPlansTitle',
      icon: Icons.fitness_center_rounded,
      requiredRole: StaffRole.staff,
      navigationKey: 'workout-plans',
    ),
    AppRouteDefinition(
      id: AppRouteId.nutritionPlans,
      routeName: '/programs/nutrition',
      labelKey: 'nutritionPlansTitle',
      icon: Icons.restaurant_outlined,
      requiredRole: StaffRole.staff,
      navigationKey: 'nutrition-plans',
    ),
  ];

  static List<AppRouteDefinition> get primaryRoutes =>
      routes.where((route) => route.primary).toList(growable: false);

  static AppRouteDefinition of(AppRouteId id) =>
      routes.firstWhere((route) => route.id == id);

  static List<AppRouteDefinition> inGroup(NavigationGroupId group) {
    final order = WorkspaceLandingResolver.navigationOrder;
    final matches = routes.where((route) => route.groupId == group).toList();
    matches.sort((a, b) => order.indexOf(a.id).compareTo(order.indexOf(b.id)));
    return matches;
  }

  static AppRouteDefinition byLegacyId(String id) {
    for (final route in routes) {
      if (route.sidebarKey == id || route.id.name == id) return route;
    }
    if (id == 'pricing') return of(AppRouteId.prices);
    throw ArgumentError.value(id, 'id', 'Unknown ${AppBrand.name} route');
  }
}

/// Resolves the first workspace page a staff member is allowed to open.
/// Sidebar order is intentional: if a preferred landing page is hidden, the
/// first visible item in the actual navigation order becomes the landing page.
abstract final class WorkspaceLandingResolver {
  static const navigationOrder = <AppRouteId>[
    AppRouteId.dashboard,
    AppRouteId.members,
    AppRouteId.attendance,
    AppRouteId.packages,
    AppRouteId.prices,
    AppRouteId.sessions,
    AppRouteId.expenses,
    AppRouteId.membershipTypes,
    AppRouteId.reports,
    AppRouteId.branches,
    AppRouteId.settings,
    AppRouteId.usersAccess,
    AppRouteId.storeDashboard,
    AppRouteId.storeProducts,
    AppRouteId.storeSales,
    AppRouteId.storePurchases,
    AppRouteId.storeSuppliers,
    AppRouteId.storeInventory,
    AppRouteId.storeCustomers,
    AppRouteId.storeReturns,
    AppRouteId.storeReports,
    AppRouteId.exercises,
    AppRouteId.muscles,
    AppRouteId.foods,
    AppRouteId.workoutPlans,
    AppRouteId.nutritionPlans,
  ];

  static AppRouteId? resolve(
    Set<String> permissionCodes, {
    String? preferredPageId,
  }) {
    final preferred = _preferredRoute(preferredPageId);
    if (preferred != null && _isVisible(preferred, permissionCodes)) {
      return preferred;
    }
    for (final routeId in navigationOrder) {
      if (_isVisible(routeId, permissionCodes)) return routeId;
    }
    return null;
  }

  static bool _isVisible(AppRouteId id, Set<String> permissionCodes) =>
      permissionCodes.contains(AppRouteRegistry.of(id).permissionCode);

  static AppRouteId? _preferredRoute(String? pageId) => switch (pageId) {
    'dashboard' => AppRouteId.dashboard,
    'members' => AppRouteId.members,
    'attendance' => AppRouteId.attendance,
    'packages' => AppRouteId.packages,
    'prices' => AppRouteId.prices,
    'membership-types' => AppRouteId.membershipTypes,
    'settings' => AppRouteId.settings,
    _ => null,
  };
}
