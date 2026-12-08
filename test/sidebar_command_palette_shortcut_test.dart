import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/navigation/assistant_action_registry.dart';
import 'package:top_gym_app/app/navigation/assistant_conversation_store.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/app/theme/top_gym_theme.dart';
import 'package:top_gym_app/app/widgets/assistant_workspace.dart';
import 'package:top_gym_app/app/widgets/workspace_sidebar.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Quick Create dispatches the selected registered action', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final workflow = GuidedWorkflowSession();
    final secretStore = _MemorySecretValues();
    var actionRuns = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: buildTopGymTheme(Brightness.light),
        home: WorkspaceSidebarHost(
          userId: 'sidebar-quick-create-test',
          activeRoute: AppRouteId.dashboard,
          clubName: 'Logic Fit',
          sidebarColor: 0xff18223a,
          primaryColor: 0xff2563eb,
          secondaryColor: 0xff059669,
          onSelect: (_) {},
          permissions: AppPermissionCatalog.allCodes,
          workflowSession: workflow,
          conversationStore: AssistantConversationStore(
            secretValues: secretStore,
          ),
          quickActions: [
            AssistantQuickAction(
              id: 'member.create.form',
              labelAr: 'Add member',
              labelEn: 'Add member',
              icon: Icons.person_add_alt_1_rounded,
              onRun: () async => actionRuns++,
            ),
          ],
          child: const Scaffold(body: Text('Quick create host')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('sidebar-quick-create')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add member'));
    await tester.pumpAndSettle();

    expect(actionRuns, 1);
    expect(find.byKey(const ValueKey('sidebar-quick-create')), findsOneWidget);
    expect(tester.takeException(), isNull);
    workflow.dispose();
  });

  testWidgets('Ctrl+K opens the persistent sidebar command palette', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final workflow = GuidedWorkflowSession();
    final currentRoute = AppRouteId.dashboard;
    final secretStore = _MemorySecretValues();
    var pageBuilds = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTopGymTheme(Brightness.light),
        home: WorkspaceSidebarHost(
          userId: 'sidebar-command-palette-test',
          activeRoute: currentRoute,
          clubName: 'Logic Fit',
          sidebarColor: 0xff18223a,
          primaryColor: 0xff2563eb,
          secondaryColor: 0xff059669,
          onSelect: (_) {},
          permissions: AppPermissionCatalog.allCodes,
          workflowSession: workflow,
          conversationStore: AssistantConversationStore(
            secretValues: secretStore,
          ),
          child: Builder(
            builder: (context) {
              pageBuilds++;
              return const Scaffold(
                body: Center(child: Text('Stable page content')),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final buildsBeforeShortcut = pageBuilds;

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('assistant-search-input')),
      findsOneWidget,
    );
    expect(find.text('Stable page content'), findsOneWidget);
    expect(pageBuilds, buildsBeforeShortcut);
    expect(find.byType(AssistantWorkspaceDialog), findsOneWidget);
    expect(tester.takeException(), isNull);

    workflow.dispose();
  });
}

class _MemorySecretValues implements AssistantSecretValueStore {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);
}
