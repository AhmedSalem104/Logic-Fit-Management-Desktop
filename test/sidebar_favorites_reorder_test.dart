import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/navigation/assistant_local_preferences.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/app/widgets/workspace_sidebar.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'sidebar favorites reorder by drag-list callback and persist per user',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});

      const userId = 'sidebar-favorites-reorder-acceptance';
      final preferences = AssistantLocalPreferences.instance;
      await preferences.load(userId: userId);
      await preferences.toggleFavorite(AppRouteId.reports.name);
      await preferences.toggleFavorite(AppRouteId.members.name);
      expect(preferences.favorites, [
        AppRouteId.members.name,
        AppRouteId.reports.name,
      ]);

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SizedBox(
                width: 300,
                height: 900,
                child: AnimatedBuilder(
                  animation: preferences,
                  builder: (context, _) => WorkspaceSidebar(
                    collapsed: false,
                    pinned: true,
                    clubName: 'Logic Fit',
                    sidebarColor: 0xff18223a,
                    primaryColor: 0xff2563eb,
                    secondaryColor: 0xff059669,
                    activeSection: AppRouteRegistry.of(
                      AppRouteId.dashboard,
                    ).sidebarKey,
                    onTogglePinned: () {},
                    onSelect: (_) {},
                    permissions: {
                      for (final route in AppRouteRegistry.routes)
                        route.permissionCode,
                    },
                    favoriteRouteIds: preferences.favorites,
                    onReorderFavorites: preferences.reorderFavorites,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final reorderList = tester.widget<ReorderableListView>(
        find.byKey(const ValueKey('sidebar-favorites-reorder')),
      );
      expect(reorderList.itemCount, 2);
      expect(
        find.byIcon(Icons.drag_indicator_rounded),
        findsNWidgets(2),
        reason: 'Favorite entries expose a visible drag handle.',
      );
      final membersRow = find.byKey(
        const ValueKey('workspace-tab-favorite-members'),
      );
      final reportsRow = find.byKey(
        const ValueKey('workspace-tab-favorite-reports'),
      );
      expect(
        tester.getTopLeft(membersRow).dy,
        lessThan(tester.getTopLeft(reportsRow).dy),
      );

      await tester.drag(
        find.byKey(const ValueKey('sidebar-favorite-drag-handle')).first,
        const Offset(0, 44),
      );
      await tester.pumpAndSettle();
      expect(preferences.favorites, [
        AppRouteId.reports.name,
        AppRouteId.members.name,
      ]);
      expect(
        tester.getTopLeft(reportsRow).dy,
        lessThan(tester.getTopLeft(membersRow).dy),
      );

      await preferences.load(userId: 'sidebar-favorites-other-user');
      expect(preferences.favorites, isEmpty);
      await preferences.load(userId: userId);
      expect(preferences.favorites, [
        AppRouteId.reports.name,
        AppRouteId.members.name,
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'recent pages are absent from the sidebar and grouped navigation stays independent',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});

      final preferences = AssistantLocalPreferences.instance;
      await preferences.load(userId: 'sidebar-recents-acceptance');
      await preferences.recordVisit(AppRouteId.members.name);
      await preferences.recordVisit(AppRouteId.reports.name);
      final collapsedGroups = <String>{};
      String? selectedRoute;
      var syncStatusOpened = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => SizedBox(
                  width: 300,
                  height: 900,
                  child: WorkspaceSidebar(
                    collapsed: false,
                    pinned: true,
                    clubName: 'Logic Fit',
                    sidebarColor: 0xff18223a,
                    primaryColor: 0xff2563eb,
                    secondaryColor: 0xff059669,
                    activeSection: AppRouteRegistry.of(
                      AppRouteId.dashboard,
                    ).sidebarKey,
                    onTogglePinned: () {},
                    onSelect: (route) => selectedRoute = route,
                    permissions: {
                      AppPermissionCatalog.dashboard,
                      AppPermissionCatalog.membersView,
                    },
                    collapsedGroupIds: collapsedGroups.toList(),
                    syncStatusLabel: 'Pending synchronization',
                    pendingSyncOperations: 3,
                    onOpenSyncStatus: () => syncStatusOpened = true,
                    onToggleGroup: (groupId, expanded) => setState(() {
                      if (expanded) {
                        collapsedGroups.remove(groupId);
                      } else {
                        collapsedGroups.add(groupId);
                      }
                    }),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final recentMembers = find.byKey(
        const ValueKey('workspace-tab-recent-members'),
      );
      expect(recentMembers, findsNothing);
      final membersRow = find.byKey(const ValueKey('workspace-tab-members'));
      expect(membersRow, findsOneWidget);
      expect(
        find.byKey(const ValueKey('workspace-tab-reports')),
        findsNothing,
        reason: 'A route without permission must not be exposed.',
      );
      expect(find.byKey(const ValueKey('sidebar-sync-status')), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('sidebar-sync-status')));
      expect(syncStatusOpened, isTrue);
      await tester.tap(membersRow);
      expect(selectedRoute, AppRouteRegistry.of(AppRouteId.members).sidebarKey);

      final workspaceGroup = find.byKey(
        const ValueKey('sidebar-workspace-section-slot'),
      );
      await tester.tap(workspaceGroup);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('workspace-tab-dashboard')),
        findsNothing,
      );
      expect(
        recentMembers,
        findsNothing,
        reason: 'Recently visited pages do not appear as a sidebar section.',
      );
      expect(collapsedGroups, contains(NavigationGroupId.workspace.name));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'pinned sidebar mode survives host recreation and remains account-scoped',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});

      const firstUser = 'sidebar-pinned-restart-first';
      const secondUser = 'sidebar-pinned-restart-second';
      final permissions = {
        for (final route in AppRouteRegistry.routes) route.permissionCode,
      };

      Widget host(String userId) => MaterialApp(
        home: WorkspaceSidebarHost(
          userId: userId,
          clubName: 'Logic Fit',
          sidebarColor: 0xff18223a,
          primaryColor: 0xff2563eb,
          secondaryColor: 0xff059669,
          activeRoute: AppRouteId.dashboard,
          onSelect: (_) {},
          permissions: permissions,
          child: const ColoredBox(color: Colors.white),
        ),
      );

      await tester.pumpWidget(host(firstUser));
      await tester.pumpAndSettle();
      final sidebarWidth = find.byKey(const ValueKey('primary-sidebar-width'));
      expect(sidebarWidth, findsOneWidget);
      expect(tester.getSize(sidebarWidth).width, 72);

      await tester.tap(find.byKey(const ValueKey('sidebar-pin-toggle')));
      await tester.pumpAndSettle();
      expect(tester.getSize(sidebarWidth).width, 270);

      // Removing and recreating the shell exercises the persisted preference
      // loading path used on an application restart.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(host(firstUser));
      await tester.pumpAndSettle();
      expect(tester.getSize(sidebarWidth).width, 270);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(host(secondUser));
      await tester.pumpAndSettle();
      expect(tester.getSize(sidebarWidth).width, 72);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'active guide is canceled immediately when an effective permission is revoked',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});

      final preferences = AssistantLocalPreferences.instance;
      await preferences.load(userId: 'sidebar-guide-revocation');
      await preferences.setConversationPersistenceEnabled(false);
      final workflow = GuidedWorkflowSession();
      addTearDown(workflow.dispose);
      final registration = GuidedWorkflowRegistry.workflows.singleWhere(
        (item) => item.id == 'member.registration',
      );
      workflow.start(registration);
      final initialPermissions = {
        AppPermissionCatalog.membersView,
        AppPermissionCatalog.membersCreate,
        AppPermissionCatalog.subscriptionCreate,
      };

      Widget host(Set<String> permissions) => MaterialApp(
        home: WorkspaceSidebarHost(
          userId: 'sidebar-guide-revocation',
          clubName: 'Logic Fit',
          sidebarColor: 0xff18223a,
          primaryColor: 0xff2563eb,
          secondaryColor: 0xff059669,
          activeRoute: AppRouteId.members,
          onSelect: (_) {},
          permissions: permissions,
          reducedMotion: true,
          workflowSession: workflow,
          child: const ColoredBox(color: Colors.white),
        ),
      );

      await tester.pumpWidget(host(initialPermissions));
      // The guide deliberately shows a waiting indicator until its actual
      // screen target is registered, so settle on a fixed frame rather than
      // waiting for an intentionally indeterminate progress animation.
      await tester.pump();
      expect(workflow.active, isTrue);

      await tester.pumpWidget(host({AppPermissionCatalog.membersView}));
      await tester.pump(const Duration(milliseconds: 300));
      expect(workflow.active, isFalse);
      expect(workflow.workflow, isNull);
      expect(tester.takeException(), isNull);
    },
  );
}
