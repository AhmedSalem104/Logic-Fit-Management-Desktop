import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_gym_app/app/navigation/assistant_local_preferences.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sidebar settings persist and remain isolated by account', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = AssistantLocalPreferences.instance;
    const firstUser = 'sidebar-preferences-first-user';
    const secondUser = 'sidebar-preferences-second-user';

    await preferences.load(userId: firstUser);
    await preferences.setCompact(true);
    await preferences.setSidebarWidth(312);
    await preferences.setShowFavorites(false);
    await preferences.setShowRecent(false);
    await preferences.setHoverExpansion(false);
    await preferences.toggleFavorite(AppRouteId.reports.name);
    await preferences.toggleFavorite(AppRouteId.members.name);
    await preferences.reorderFavorites(0, 1);
    await preferences.recordVisit(AppRouteId.dashboard.name);
    await preferences.recordVisit(AppRouteId.reports.name);
    await preferences.setGroupExpanded('overview', false);

    expect(preferences.favorites, [
      AppRouteId.reports.name,
      AppRouteId.members.name,
    ]);
    expect(preferences.recent, [
      AppRouteId.reports.name,
      AppRouteId.dashboard.name,
    ]);
    expect(preferences.isGroupExpanded('overview'), isFalse);

    await preferences.load(userId: secondUser);
    expect(preferences.compact, isFalse);
    expect(preferences.sidebarWidth, 270);
    expect(preferences.showFavorites, isTrue);
    expect(preferences.showRecent, isTrue);
    expect(preferences.hoverExpansion, isTrue);
    expect(preferences.favorites, isEmpty);
    expect(preferences.recent, isEmpty);
    expect(preferences.isGroupExpanded('overview'), isTrue);

    // Loading the first account again simulates restoring its local settings
    // after another account has used the application.
    await preferences.load(userId: firstUser);
    expect(preferences.compact, isTrue);
    expect(preferences.sidebarWidth, 312);
    expect(preferences.showFavorites, isFalse);
    expect(preferences.showRecent, isFalse);
    expect(preferences.hoverExpansion, isFalse);
    expect(preferences.favorites, [
      AppRouteId.reports.name,
      AppRouteId.members.name,
    ]);
    expect(preferences.recent, [
      AppRouteId.reports.name,
      AppRouteId.dashboard.name,
    ]);
    expect(preferences.isGroupExpanded('overview'), isFalse);
  });
}
