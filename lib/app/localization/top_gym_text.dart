import 'package:flutter/widgets.dart';
import '../../l10n/logic_fit_localizations.dart';

bool topGymIsEnglish(BuildContext context) => L10n.of(context).isEnglish;
String topGymKnownText(BuildContext context, String text) =>
    L10n.of(context).known(text);

String topGymRouteLabel(BuildContext context, String routeId) =>
    switch (routeId) {
      'storeDashboard' ||
      'storeProducts' ||
      'storeSales' ||
      'storePurchases' ||
      'storeSuppliers' ||
      'storeInventory' ||
      'storeCustomers' ||
      'storeReturns' ||
      'storeReports' => L10n.tr(context, routeId),
      'dashboard' => L10n.tr(context, 'dashboard2d36ae'),
      'members' => L10n.tr(context, 'members8beec9'),
      'attendance' => L10n.tr(context, 'attendanceCheckout9e99a9'),
      'active-subscriptions' => L10n.tr(context, 'activeMemberships66c56f'),
      'subscriptions' => L10n.tr(context, 'memberships004eb9'),
      'packages' => L10n.tr(context, 'packagesbb94fc'),
      'prices' => L10n.tr(context, 'pricesd3d452'),
      'sessions' => L10n.tr(context, 'sessionsTitle'),
      'expenses' => L10n.tr(context, 'expensesTitle'),
      'membership-types' => L10n.tr(context, 'membershipTypes07f04a'),
      'membershipTypes' => L10n.tr(context, 'membershipTypes07f04a'),
      'reports' => L10n.tr(context, 'reportsAnalytics610438'),
      'settings' => L10n.tr(context, 'settings90b6c8'),
      'branches' => L10n.tr(context, 'branchesSectionsbbfe90'),
      'users-access' => L10n.tr(context, 'usersAndAccess'),
      'usersAccess' => L10n.tr(context, 'usersAndAccess'),
      'exercises' => L10n.tr(context, 'trainingExercises'),
      'muscles' => L10n.tr(context, 'trainingMuscles'),
      'foods' => L10n.tr(context, 'trainingFoods'),
      'workout-plans' => L10n.tr(context, 'workoutPlansTitle'),
      'nutrition-plans' => L10n.tr(context, 'nutritionPlansTitle'),
      _ => routeId,
    };
