import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_gym_app/app/theme/top_gym_motion.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/app/widgets/workspace_sidebar.dart';
import 'package:top_gym_app/app/widgets/workspace_sliding_toggle.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/navigation/assistant_local_preferences.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';

void main() {
  testWidgets('route pages retain state while only one surface is visible', (
    tester,
  ) async {
    var selectedIndex = 0;
    var firstMounts = 0;
    var secondMounts = 0;
    late StateSetter update;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return TopGymMotionStack(
              index: selectedIndex,
              routeIdentity: selectedIndex,
              children: [
                _RouteMountProbe(
                  key: const ValueKey('first-route'),
                  label: 'first route',
                  onMount: () => firstMounts++,
                ),
                _RouteMountProbe(
                  key: const ValueKey('second-route'),
                  label: 'second route',
                  onMount: () => secondMounts++,
                ),
              ],
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(firstMounts, 1);
    expect(secondMounts, 1);
    expect(find.text('first route'), findsOneWidget);
    expect(find.text('second route'), findsNothing);

    update(() => selectedIndex = 1);
    await tester.pumpAndSettle();
    expect(firstMounts, 1);
    expect(secondMounts, 1);
    expect(find.text('second route'), findsOneWidget);
    expect(find.text('first route'), findsNothing);

    update(() => selectedIndex = 0);
    await tester.pumpAndSettle();
    expect(firstMounts, 1, reason: 'visited page state remains mounted');
    expect(secondMounts, 1, reason: 'visited page state remains mounted');
    expect(find.text('first route'), findsOneWidget);
    expect(find.text('second route'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final direction in [TextDirection.rtl, TextDirection.ltr]) {
    testWidgets(
      'sidebar keeps all icon coordinates and row heights stable $direction',
      (tester) async {
        tester.view.physicalSize = const Size(1366, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var collapsed = true, reduced = false;
        late StateSetter update;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTopGymTheme(Brightness.light),
            home: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return TopGymMotionScope(
                  reduceMotion: reduced,
                  child: Directionality(
                    textDirection: direction,
                    child: Row(
                      children: [
                        WorkspaceSidebar(
                          collapsed: collapsed,
                          pinned: !collapsed,
                          expandedWidth: 252,
                          clubName: 'Logic Fit',
                          sidebarColor: 0,
                          primaryColor: 0xff2563eb,
                          secondaryColor: 0xff4338ca,
                          activeSection: 'dashboard',
                          onTogglePinned: () {},
                          onSelect: (_) {},
                          permissions: AppPermissionCatalog.allCodes,
                        ),
                        const Expanded(
                          child: SizedBox(key: ValueKey('content')),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        const ids = [
          'dashboard',
          'members',
          'attendance',
          'packages',
          'prices',
          'membership-types',
          'reports',
          'branches',
          'settings',
        ];
        final positions = {
          for (final id in ids)
            id: tester.getCenter(find.byKey(ValueKey('sidebar-icon-$id'))),
        };
        final elements = {
          for (final id in ids)
            id: tester.element(find.byKey(ValueKey('sidebar-icon-$id'))),
        };
        void checkGeometry() {
          for (final id in ids) {
            final icon = find.byKey(ValueKey('sidebar-icon-$id'));
            expect(icon, findsOneWidget);
            expect(tester.getCenter(icon).dx, closeTo(positions[id]!.dx, .01));
            expect(tester.getCenter(icon).dy, closeTo(positions[id]!.dy, .01));
            expect(identical(elements[id], tester.element(icon)), isTrue);
            expect(
              tester.getSize(find.byKey(ValueKey('workspace-tab-$id'))).height,
              44,
            );
          }
          expect(tester.takeException(), isNull);
        }

        update(() => collapsed = false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 70));
        double previous = tester
            .getSize(find.byKey(const ValueKey('primary-sidebar-width')))
            .width;
        expect(previous, greaterThan(72));
        expect(
          previous,
          lessThan(110),
          reason: 'Expansion should ease in without an abrupt initial shove.',
        );
        checkGeometry();
        for (var frame = 0; frame < 7; frame++) {
          await tester.pump(const Duration(milliseconds: 30));
          final width = tester
              .getSize(find.byKey(const ValueKey('primary-sidebar-width')))
              .width;
          expect(width, greaterThanOrEqualTo(previous));
          expect(width, lessThanOrEqualTo(252));
          checkGeometry();
          previous = width;
        }
        expect(previous, 252);
        expect(TopGymMotion.sidebar, const Duration(milliseconds: 280));
        expect(TopGymMotion.sidebarCurve, const Cubic(.22, 1, .36, 1));
        expect(TopGymMotion.sidebarFlowCurve, Curves.easeInOutCubic);
        for (var i = 0; i < 12; i++) {
          update(() => collapsed = !collapsed);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 45));
          checkGeometry();
        }
        update(() {
          reduced = true;
          collapsed = true;
        });
        await tester.pump();
        expect(
          tester
              .getSize(find.byKey(const ValueKey('primary-sidebar-width')))
              .width,
          72,
        );
        update(() => collapsed = false);
        await tester.pump();
        expect(
          tester
              .getSize(find.byKey(const ValueKey('primary-sidebar-width')))
              .width,
          252,
        );
        checkGeometry();
      },
    );
  }

  testWidgets('one shared sidebar highlight follows rapid navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var active = 'dashboard';
    var reduced = false;
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTopGymTheme(Brightness.light),
        home: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return TopGymMotionScope(
              reduceMotion: reduced,
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Row(
                  children: [
                    WorkspaceSidebar(
                      collapsed: false,
                      pinned: true,
                      clubName: 'Logic Fit',
                      sidebarColor: 0,
                      primaryColor: 0xff2563eb,
                      secondaryColor: 0xff4338ca,
                      activeSection: active,
                      onTogglePinned: () {},
                      onSelect: (id) => setState(() => active = id),
                      permissions: AppPermissionCatalog.allCodes,
                    ),
                    const Expanded(child: SizedBox()),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final indicator = find.byKey(
      const ValueKey('sidebar-shared-selection-indicator'),
    );
    final dashboardCenter = tester
        .getCenter(find.byKey(const ValueKey('sidebar-icon-dashboard')))
        .dy;
    expect(tester.getCenter(indicator).dy, closeTo(dashboardCenter, .1));
    expect(indicator, findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('workspace-tab-members')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final inFlightY = tester.getCenter(indicator).dy;
    final membersY = tester
        .getCenter(find.byKey(const ValueKey('sidebar-icon-members')))
        .dy;
    expect(inFlightY, greaterThan(dashboardCenter));
    expect(inFlightY, lessThan(membersY));

    await tester.tap(find.byKey(const ValueKey('workspace-tab-attendance')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    await tester.pumpAndSettle();
    final attendanceY = tester
        .getCenter(find.byKey(const ValueKey('sidebar-icon-attendance')))
        .dy;
    expect(tester.getCenter(indicator).dy, closeTo(attendanceY, .1));
    expect(
      find.byKey(const ValueKey('sidebar-shared-side-marker')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    update(() {
      reduced = true;
      active = 'dashboard';
    });
    await tester.pump();
    expect(tester.getCenter(indicator).dy, closeTo(dashboardCenter, .1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('language/theme thumb slides and honors reduced motion', (
    tester,
  ) async {
    var selected = 0, reduced = false;
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return TopGymMotionScope(
              reduceMotion: reduced,
              child: Center(
                child: WorkspaceSlidingToggle(
                  id: 'test',
                  selectedIndex: selected,
                  children: const [SizedBox(width: 36), SizedBox(width: 36)],
                ),
              ),
            );
          },
        ),
      ),
    );
    final thumb = find.byKey(const ValueKey('test-thumb'));
    final left = tester.getCenter(thumb).dx;
    update(() => selected = 1);
    await tester.pump();
    expect(tester.getCenter(thumb).dx, left);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getCenter(thumb).dx, greaterThan(left));
    expect(tester.getCenter(thumb).dx, lessThan(left + 36));
    await tester.pumpAndSettle();
    expect(tester.getCenter(thumb).dx, closeTo(left + 34, 2));
    update(() {
      reduced = true;
      selected = 0;
    });
    await tester.pump();
    expect(tester.getCenter(thumb).dx, left);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every sidebar route has one matching selected item', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const sidebarRoutes = [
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
      AppRouteId.exercises,
      AppRouteId.muscles,
      AppRouteId.foods,
      AppRouteId.workoutPlans,
      AppRouteId.nutritionPlans,
      AppRouteId.storeDashboard,
      AppRouteId.storeProducts,
      AppRouteId.storeSales,
      AppRouteId.storePurchases,
      AppRouteId.storeSuppliers,
      AppRouteId.storeInventory,
      AppRouteId.storeCustomers,
      AppRouteId.storeReturns,
      AppRouteId.storeReports,
    ];
    final navigationKeys = sidebarRoutes
        .map((route) => AppRouteRegistry.of(route).sidebarKey)
        .toList();
    expect(navigationKeys.toSet().length, navigationKeys.length);

    for (final route in sidebarRoutes) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTopGymTheme(Brightness.light),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: WorkspaceSidebar(
              collapsed: false,
              pinned: true,
              clubName: 'Logic Fit',
              sidebarColor: 0,
              primaryColor: 0xff2563eb,
              secondaryColor: 0xff4338ca,
              activeSection: AppRouteRegistry.of(route).sidebarKey,
              onTogglePinned: () {},
              onSelect: (_) {},
              permissions: AppPermissionCatalog.allCodes,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final selectedItems = tester
          .widgetList<Semantics>(find.byType(Semantics))
          .where((semantics) => semantics.properties.selected == true)
          .length;
      expect(
        selectedItems,
        1,
        reason: '${route.name} must have one active item',
      );
      expect(
        tester
            .widget<Semantics>(
              find.byKey(
                ValueKey(
                  'sidebar-semantic-${AppRouteRegistry.of(route).sidebarKey}',
                ),
              ),
            )
            .properties
            .selected,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('hover expansion leaves workspace width and subtree stable', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var pageBuilds = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTopGymTheme(Brightness.light),
        home: WorkspaceSidebarHost(
          clubName: 'Logic Fit',
          sidebarColor: 0,
          primaryColor: 0xff2563eb,
          secondaryColor: 0xff4338ca,
          activeRoute: AppRouteId.dashboard,
          onSelect: (_) {},
          permissions: AppPermissionCatalog.allCodes,
          child: Builder(
            builder: (context) {
              pageBuilds++;
              return LayoutBuilder(
                builder: (context, constraints) => SizedBox(
                  key: const ValueKey('hover-test-page-width'),
                  width: constraints.maxWidth,
                  height: 40,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final content = find.byKey(const ValueKey('hover-test-page-width'));
    final initialWidth = tester.getSize(content).width;
    final initialBuilds = pageBuilds;
    final sidebarWidth = find.byKey(const ValueKey('primary-sidebar-width'));
    expect(tester.getSize(sidebarWidth).width, 72);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(20, 110));
    await mouse.moveTo(const Offset(20, 110));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 119));
    expect(tester.getSize(sidebarWidth).width, 72);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 280));
    expect(tester.getSize(sidebarWidth).width, 270);
    expect(tester.getSize(content).width, initialWidth);
    expect(pageBuilds, initialBuilds);

    await mouse.moveTo(const Offset(500, 110));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 219));
    expect(tester.getSize(sidebarWidth).width, 270);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 280));
    expect(tester.getSize(sidebarWidth).width, 72);
    expect(tester.getSize(content).width, initialWidth);
    expect(pageBuilds, initialBuilds);

    final preferences = await SharedPreferences.getInstance();
    const pinPreferenceKey = 'logic_fit_sidebar_pinned_bG9jYWw_v1';
    expect(preferences.getBool(pinPreferenceKey), isNull);
    await tester.tap(find.byKey(const ValueKey('sidebar-pin-toggle')));
    await tester.pumpAndSettle();
    expect(tester.getSize(sidebarWidth).width, 270);
    expect(preferences.getBool(pinPreferenceKey), isTrue);
    final pinnedContentWidth = tester.getSize(content).width;
    expect(pinnedContentWidth, lessThan(initialWidth));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getSize(sidebarWidth).width, 270);
    await tester.tap(find.byKey(const ValueKey('sidebar-pin-toggle')));
    await tester.pumpAndSettle();
    expect(tester.getSize(sidebarWidth).width, 72);
    expect(preferences.getBool(pinPreferenceKey), isFalse);
    expect(tester.takeException(), isNull);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('sidebar resize bounds, compact mode, and focus restore work', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    SharedPreferences.setMockInitialValues({
      'logic_fit_sidebar_pinned_bG9jYWw_v1': true,
    });
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    const userId = 'local';
    final preferences = AssistantLocalPreferences.instance;
    await preferences.load(userId: userId);
    await preferences.setLauncherMotion(false);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTopGymTheme(Brightness.light),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: WorkspaceSidebarHost(
            clubName: 'Logic Fit',
            sidebarColor: 0,
            primaryColor: 0xff2563eb,
            secondaryColor: 0xff059669,
            activeRoute: AppRouteId.dashboard,
            onSelect: (_) {},
            permissions: AppPermissionCatalog.allCodes,
            userId: userId,
            child: const SizedBox.expand(key: ValueKey('resize-content')),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 20));
    expect(
      tester.getSize(find.byKey(const ValueKey('primary-sidebar-width'))).width,
      270,
    );

    final resizeHandle = find.byKey(const ValueKey('sidebar-resize-handle'));
    await tester.drag(resizeHandle, const Offset(-100, 0));
    await tester.pump(const Duration(milliseconds: 20));
    expect(
      tester.getSize(find.byKey(const ValueKey('primary-sidebar-width'))).width,
      340,
      reason: 'RTL resize is clamped to the maximum expanded width.',
    );
    await tester.drag(resizeHandle, const Offset(120, 0));
    await tester.pump(const Duration(milliseconds: 20));
    expect(
      tester.getSize(find.byKey(const ValueKey('primary-sidebar-width'))).width,
      240,
      reason: 'RTL resize is clamped to the minimum expanded width.',
    );
    expect(preferences.sidebarWidth, 240);

    await preferences.setCompact(true);
    await tester.pump();
    expect(
      tester
          .getSize(find.byKey(const ValueKey('workspace-tab-dashboard')))
          .height,
      42,
    );
    await tester.tap(find.byKey(const ValueKey('sidebar-focus-mode')));
    await tester.pump();
    expect(find.byKey(const ValueKey('primary-sidebar')), findsNothing);
    final restore = find.byKey(
      const ValueKey('restore-sidebar-from-focus-mode'),
    );
    expect(restore, findsOneWidget);
    await tester.tap(restore);
    await tester.pump();
    expect(find.byKey(const ValueKey('primary-sidebar')), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
    expect(tester.takeException(), isNull);
  });
}

class _RouteMountProbe extends StatefulWidget {
  const _RouteMountProbe({
    super.key,
    required this.label,
    required this.onMount,
  });

  final String label;
  final VoidCallback onMount;

  @override
  State<_RouteMountProbe> createState() => _RouteMountProbeState();
}

class _RouteMountProbeState extends State<_RouteMountProbe> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => Text(widget.label);
}
