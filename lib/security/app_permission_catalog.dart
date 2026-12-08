import 'package:drift/drift.dart';

import '../data/local/app_database.dart';

/// Stable permission identifiers shared by the access UI, route registry and
/// repository authorization checks. Unknown identifiers are denied.
class AppPermissionScreen {
  const AppPermissionScreen({
    required this.routeId,
    required this.viewCode,
    required this.actions,
    this.ownerOnly = false,
  });

  final String routeId;
  final String viewCode;
  final List<String> actions;
  final bool ownerOnly;
}

abstract final class AppPermissionCatalog {
  static const dashboard = 'route.dashboard.view';
  static const membersView = 'route.members.view';
  static const attendanceView = 'route.attendance.view';
  static const packagesView = 'route.packages.view';
  static const pricesView = 'route.prices.view';
  static const membershipTypesView = 'route.membershipTypes.view';
  static const subscriptionsView = 'route.activeSubscriptions.view';
  static const sessionsView = 'route.sessions.view';
  static const expensesView = 'route.expenses.view';
  static const reportsView = 'route.reports.view';
  static const branchesView = 'route.branches.view';
  static const settingsView = 'route.settings.view';
  static const usersView = 'route.usersAccess.view';
  static const exercisesView = 'route.exercises.view';
  static const musclesView = 'route.muscles.view';
  static const foodsView = 'route.foods.view';
  static const workoutPlansView = 'route.workoutPlans.view';
  static const nutritionPlansView = 'route.nutritionPlans.view';

  static const membersCreate = 'members.create';
  static const membersEdit = 'members.edit';
  static const membersDetails = 'members.details';
  static const membersRenew = 'members.renew';
  static const membersPayment = 'members.payment';
  static const membersDiscount = 'members.discount';
  static const membersRefund = 'members.refund';
  static const membersAdjustment = 'members.adjustment';
  static const membersFreeze = 'members.freeze';
  static const membersFreezeCancel = 'members.freeze.cancel';
  static const membersSubscriptionCancel = 'members.subscription.cancel';
  static const membersSubscriptionRestore = 'members.subscription.restore';
  static const membersArchive = 'members.archive';
  static const membersRestore = 'members.restore';
  static const membersPrint = 'members.print';
  static const membersQr = 'members.qr';
  static const subscriptionCreate = 'subscriptions.create';
  static const subscriptionCorrect = 'subscriptions.correct';
  static const subscriptionChangeDates = 'subscriptions.changeDates';

  static const attendanceCheckIn = 'attendance.checkIn';
  static const attendanceCheckOut = 'attendance.checkOut';
  static const attendanceOverride = 'attendance.override';
  static const attendanceHistory = 'attendance.history';

  static const packagesCreate = 'packages.create';
  static const packagesEdit = 'packages.edit';
  static const packagesStatus = 'packages.status';
  static const packagesDeleteArchive = 'packages.deleteArchive';
  static const pricesCreate = 'prices.create';
  static const pricesEdit = 'prices.edit';
  static const pricesStatus = 'prices.status';
  static const pricesDeleteArchive = 'prices.deleteArchive';
  static const typesCreate = 'membershipTypes.create';
  static const typesEdit = 'membershipTypes.edit';
  static const typesStatus = 'membershipTypes.status';
  static const typesDeleteArchive = 'membershipTypes.deleteArchive';

  static const sessionsCreate = 'sessions.create';
  static const sessionsCollect = 'sessions.collect';
  static const sessionsPriceManage = 'sessions.prices.manage';
  static const sessionsCancel = 'sessions.cancel';
  static const sessionsPrint = 'sessions.print';
  static const expensesCreate = 'expenses.create';
  static const expensesEdit = 'expenses.edit';
  static const expensesDelete = 'expenses.void';
  static const reportsFinancial = 'reports.financial';
  static const reportsExport = 'reports.export';
  static const branchesManage = 'branches.manage';
  static const branchesClassify = 'branches.classifyMembers';
  static const settingsManage = 'settings.manage';
  static const syncRepair = 'settings.sync.repair';

  static const storeProductsManage = 'store.products.manage';
  static const storeSales = 'store.sales.sell';
  static const storeCollect = 'store.sales.collect';
  static const storePurchases = 'store.purchases.manage';
  static const storeInventory = 'store.inventory.manage';
  static const storeCustomers = 'store.customers.manage';
  static const storeReturns = 'store.returns.manage';
  static const storeReports = 'store.reports.export';
  static const exercisesCreate = 'training.exercises.create';
  static const exercisesEdit = 'training.exercises.edit';
  static const exercisesDelete = 'training.exercises.delete';
  static const musclesCreate = 'training.muscles.create';
  static const musclesEdit = 'training.muscles.edit';
  static const musclesDelete = 'training.muscles.delete';
  static const foodsCreate = 'training.foods.create';
  static const foodsEdit = 'training.foods.edit';
  static const foodsDelete = 'training.foods.delete';
  static const workoutPlansCreate = 'workoutPlans.create';
  static const workoutPlansEdit = 'workoutPlans.edit';
  static const workoutPlansArchive = 'workoutPlans.archive';
  static const workoutPlansDelete = 'workoutPlans.delete';
  static const workoutPlansPrint = 'workoutPlans.print';
  static const nutritionPlansCreate = 'nutritionPlans.create';
  static const nutritionPlansEdit = 'nutritionPlans.edit';
  static const nutritionPlansArchive = 'nutritionPlans.archive';
  static const nutritionPlansDelete = 'nutritionPlans.delete';
  static const nutritionPlansPrint = 'nutritionPlans.print';

  static const screens = <AppPermissionScreen>[
    AppPermissionScreen(
      routeId: 'dashboard',
      viewCode: dashboard,
      actions: [
        'dashboard.addMember',
        'dashboard.addSession',
        'dashboard.quickCheckIn',
      ],
    ),
    AppPermissionScreen(
      routeId: 'members',
      viewCode: membersView,
      actions: [
        membersCreate,
        membersEdit,
        membersDetails,
        membersRenew,
        membersPayment,
        membersDiscount,
        membersRefund,
        membersAdjustment,
        membersFreeze,
        membersFreezeCancel,
        membersSubscriptionCancel,
        membersSubscriptionRestore,
        membersArchive,
        membersRestore,
        membersPrint,
        membersQr,
        subscriptionCreate,
        subscriptionCorrect,
        subscriptionChangeDates,
      ],
    ),
    AppPermissionScreen(
      routeId: 'attendance',
      viewCode: attendanceView,
      actions: [
        attendanceCheckIn,
        attendanceCheckOut,
        attendanceOverride,
        attendanceHistory,
      ],
    ),
    AppPermissionScreen(
      routeId: 'packages',
      viewCode: packagesView,
      actions: [
        packagesCreate,
        packagesEdit,
        packagesStatus,
        packagesDeleteArchive,
      ],
    ),
    AppPermissionScreen(
      routeId: 'prices',
      viewCode: pricesView,
      actions: [pricesCreate, pricesEdit, pricesStatus, pricesDeleteArchive],
    ),
    AppPermissionScreen(
      routeId: 'membershipTypes',
      viewCode: membershipTypesView,
      actions: [typesCreate, typesEdit, typesStatus, typesDeleteArchive],
    ),
    AppPermissionScreen(
      routeId: 'activeSubscriptions',
      viewCode: subscriptionsView,
      actions: [
        subscriptionCreate,
        subscriptionCorrect,
        subscriptionChangeDates,
        membersRenew,
        membersPayment,
        membersRefund,
        membersAdjustment,
        membersSubscriptionCancel,
        membersSubscriptionRestore,
      ],
    ),
    AppPermissionScreen(
      routeId: 'sessions',
      viewCode: sessionsView,
      actions: [
        sessionsCreate,
        sessionsCollect,
        sessionsPriceManage,
        sessionsCancel,
        sessionsPrint,
      ],
    ),
    AppPermissionScreen(
      routeId: 'expenses',
      viewCode: expensesView,
      actions: [expensesCreate, expensesEdit, expensesDelete],
    ),
    AppPermissionScreen(
      routeId: 'reports',
      viewCode: reportsView,
      actions: [reportsFinancial, reportsExport, storeReports],
    ),
    AppPermissionScreen(
      routeId: 'branches',
      viewCode: branchesView,
      actions: [branchesManage, branchesClassify],
    ),
    AppPermissionScreen(
      routeId: 'settings',
      viewCode: settingsView,
      actions: [settingsManage, syncRepair],
    ),
    AppPermissionScreen(
      routeId: 'usersAccess',
      viewCode: usersView,
      actions: [
        'users.accounts.manage',
        'users.permissions.manage',
        'users.audit.view',
      ],
      ownerOnly: true,
    ),
    AppPermissionScreen(
      routeId: 'exercises',
      viewCode: exercisesView,
      actions: [exercisesCreate, exercisesEdit, exercisesDelete],
    ),
    AppPermissionScreen(
      routeId: 'muscles',
      viewCode: musclesView,
      actions: [musclesCreate, musclesEdit, musclesDelete],
    ),
    AppPermissionScreen(
      routeId: 'foods',
      viewCode: foodsView,
      actions: [foodsCreate, foodsEdit, foodsDelete],
    ),
    AppPermissionScreen(
      routeId: 'workoutPlans',
      viewCode: workoutPlansView,
      actions: [
        workoutPlansCreate,
        workoutPlansEdit,
        workoutPlansArchive,
        workoutPlansDelete,
        workoutPlansPrint,
      ],
    ),
    AppPermissionScreen(
      routeId: 'nutritionPlans',
      viewCode: nutritionPlansView,
      actions: [
        nutritionPlansCreate,
        nutritionPlansEdit,
        nutritionPlansArchive,
        nutritionPlansDelete,
        nutritionPlansPrint,
      ],
    ),
    AppPermissionScreen(
      routeId: 'storeDashboard',
      viewCode: 'route.storeDashboard.view',
      actions: [storeSales, storeCollect, storeReports],
    ),
    AppPermissionScreen(
      routeId: 'storeProducts',
      viewCode: 'route.storeProducts.view',
      actions: [storeProductsManage],
    ),
    AppPermissionScreen(
      routeId: 'storeSales',
      viewCode: 'route.storeSales.view',
      actions: [storeSales, storeCollect],
    ),
    AppPermissionScreen(
      routeId: 'storePurchases',
      viewCode: 'route.storePurchases.view',
      actions: [storePurchases],
    ),
    AppPermissionScreen(
      routeId: 'storeSuppliers',
      viewCode: 'route.storeSuppliers.view',
      actions: [storePurchases],
    ),
    AppPermissionScreen(
      routeId: 'storeInventory',
      viewCode: 'route.storeInventory.view',
      actions: [storeInventory],
    ),
    AppPermissionScreen(
      routeId: 'storeCustomers',
      viewCode: 'route.storeCustomers.view',
      actions: [storeCustomers, storeCollect],
    ),
    AppPermissionScreen(
      routeId: 'storeReturns',
      viewCode: 'route.storeReturns.view',
      actions: [storeReturns],
    ),
    AppPermissionScreen(
      routeId: 'storeReports',
      viewCode: 'route.storeReports.view',
      actions: [storeReports],
    ),
  ];

  static final allCodes = <String>{
    for (final screen in screens) screen.viewCode,
    for (final screen in screens) ...screen.actions,
  };

  static AppPermissionScreen? screenFor(String routeId) {
    for (final screen in screens) {
      if (screen.routeId == routeId) return screen;
    }
    return null;
  }

  static bool isOwnerOnly(String code) =>
      code == usersView ||
      code.startsWith('users.') ||
      code == syncRepair ||
      code == branchesManage ||
      code == exercisesDelete ||
      code == musclesDelete ||
      code == foodsDelete;

  static Set<String> defaultsForRole(String role) {
    if (role != 'owner' && role != 'manager' && role != 'staff') {
      return <String>{};
    }
    return {
      for (final screen in screens)
        if (_screenAllowed(screen, role)) screen.viewCode,
      for (final screen in screens)
        for (final action in screen.actions)
          if (_actionAllowed(screen.routeId, action, role)) action,
    };
  }

  static bool _screenAllowed(AppPermissionScreen screen, String role) {
    if (screen.ownerOnly) return role == 'owner';
    if (screen.routeId == 'expenses') {
      return role == 'owner' || role == 'manager';
    }
    if (screen.routeId == 'storeDashboard' ||
        screen.routeId == 'storePurchases' ||
        screen.routeId == 'storeSuppliers' ||
        screen.routeId == 'storeInventory' ||
        screen.routeId == 'storeReturns' ||
        screen.routeId == 'storeReports') {
      return role != 'staff';
    }
    return role == 'owner' || role == 'manager' || role == 'staff';
  }

  static bool _actionAllowed(String routeId, String code, String role) {
    if (role == 'owner') return true;
    if (isOwnerOnly(code)) return false;
    if (code == settingsManage) return false;
    if (code.startsWith('users.')) return false;
    if (code == branchesManage ||
        code == branchesClassify ||
        code == settingsManage ||
        code == subscriptionCorrect ||
        code == subscriptionChangeDates ||
        code == sessionsPriceManage ||
        code == sessionsCancel ||
        code == expensesCreate ||
        code == expensesEdit ||
        code == expensesDelete ||
        code == storePurchases ||
        code == storeInventory ||
        code == storeReturns ||
        code == storeProductsManage ||
        code == storeCustomers ||
        code == storeReports ||
        code == reportsFinancial ||
        code == reportsExport ||
        code == membersEdit ||
        code == membersRenew ||
        code == membersPayment ||
        code == membersDiscount ||
        code == membersRefund ||
        code == membersAdjustment ||
        code == membersFreeze ||
        code == attendanceOverride ||
        code == membersFreezeCancel ||
        code == membersSubscriptionCancel ||
        code == membersSubscriptionRestore ||
        code == membersArchive ||
        code == membersRestore ||
        code == subscriptionCreate ||
        code == packagesCreate ||
        code == packagesEdit ||
        code == packagesStatus ||
        code == packagesDeleteArchive ||
        code == pricesCreate ||
        code == pricesEdit ||
        code == pricesStatus ||
        code == pricesDeleteArchive ||
        code == typesCreate ||
        code == typesEdit ||
        code == typesStatus ||
        code == typesDeleteArchive ||
        code == exercisesCreate ||
        code == exercisesEdit ||
        code == musclesCreate ||
        code == musclesEdit ||
        code == foodsCreate ||
        code == foodsEdit) {
      return role == 'manager';
    }
    if (code == workoutPlansCreate ||
        code == workoutPlansEdit ||
        code == workoutPlansArchive ||
        code == nutritionPlansCreate ||
        code == nutritionPlansEdit ||
        code == nutritionPlansArchive) {
      return role == 'manager';
    }
    if (code == workoutPlansDelete || code == nutritionPlansDelete) {
      // Irreversible plan deletion is delegated explicitly by an owner.
      return false;
    }
    return role == 'manager' || role == 'staff';
  }
}

class PermissionAuthorizationService {
  PermissionAuthorizationService(this.db);

  final AppDatabase db;

  Future<bool> hasPermission(String userId, String permissionCode) async {
    if (!AppPermissionCatalog.allCodes.contains(permissionCode)) return false;
    final account =
        await (db.select(
              db.localStaffAccounts,
            )..where((row) => row.id.equals(userId) & row.enabled.equals(true)))
            .getSingleOrNull();
    if (account == null) return false;
    if (account.role == 'owner') return true;
    if (AppPermissionCatalog.isOwnerOnly(permissionCode)) return false;
    final override =
        await (db.select(db.userPermissionOverrides)..where(
              (row) =>
                  row.userId.equals(userId) &
                  row.permissionCode.equals(permissionCode),
            ))
            .getSingleOrNull();
    return override?.isAllowed ??
        AppPermissionCatalog.defaultsForRole(
          account.role,
        ).contains(permissionCode);
  }

  Future<void> require(String userId, String permissionCode) async {
    if (!await hasPermission(userId, permissionCode)) {
      throw StateError('This account is not authorized for $permissionCode.');
    }
  }

  Future<Set<String>> effectivePermissions(String userId) async {
    final account =
        await (db.select(
              db.localStaffAccounts,
            )..where((row) => row.id.equals(userId) & row.enabled.equals(true)))
            .getSingleOrNull();
    if (account == null) return const <String>{};
    if (account.role == 'owner') return AppPermissionCatalog.allCodes;
    final allowed = AppPermissionCatalog.defaultsForRole(account.role);
    allowed.removeWhere(AppPermissionCatalog.isOwnerOnly);
    final overrides = await (db.select(
      db.userPermissionOverrides,
    )..where((row) => row.userId.equals(userId))).get();
    for (final override in overrides) {
      // Defend against stale/corrupt rows as well as writes through the
      // repository. Unknown and protected permissions must never appear in a
      // non-owner session's effective permission set.
      if (!AppPermissionCatalog.allCodes.contains(override.permissionCode) ||
          AppPermissionCatalog.isOwnerOnly(override.permissionCode)) {
        continue;
      }
      if (override.isAllowed) {
        allowed.add(override.permissionCode);
      } else {
        allowed.remove(override.permissionCode);
      }
    }
    return allowed;
  }
}
