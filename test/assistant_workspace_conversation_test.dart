import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/navigation/assistant_conversation_store.dart';
import 'package:top_gym_app/app/navigation/assistant_local_preferences.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/app/widgets/assistant_workspace.dart';

class _MemorySecretStore implements AssistantSecretValueStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Arabic assistant copy is readable and explains Outbox conflicts', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = AssistantLocalPreferences.instance;
    await preferences.load(userId: 'assistant-arabic-error-user');
    await preferences.setConversationPersistenceEnabled(false);
    final currentRoute = ValueNotifier(AppRouteId.dashboard);
    final workflow = GuidedWorkflowSession();
    final conversationStore = AssistantConversationStore(
      secretValues: _MemorySecretStore(),
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showAssistantWorkspace(
                  context: context,
                  userId: 'assistant-arabic-error-user',
                  workspaceId: 'branch-a',
                  currentRoute: currentRoute,
                  permissions: const {'route.dashboard.view'},
                  onNavigate: (_) {},
                  quickActions: const [],
                  preferences: preferences,
                  workflowSession: workflow,
                  conversationStore: conversationStore,
                ),
                child: const Text('Open assistant'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open assistant'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('\u0645\u0631\u062d\u0628\u064b\u0627!'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('assistant-search-input')),
      'SQLiteException(2067): UNIQUE constraint failed: sync_outbox.sequence',
    );
    await tester.tap(find.byTooltip('\u0625\u0631\u0633\u0627\u0644'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        '\u062a\u0639\u0627\u0631\u0636 \u0641\u064a \u0627\u0644\u0631\u0642\u0645 \u0627\u0644\u062a\u0633\u0644\u0633\u0644\u064a',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('This points to a local Outbox sequence collision'),
      findsNothing,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    currentRoute.dispose();
    workflow.dispose();
  });

  testWidgets('paused saved guide can be resumed from assistant context', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = AssistantLocalPreferences.instance;
    await preferences.load(userId: 'assistant-resume-user');
    final currentRoute = ValueNotifier(AppRouteId.dashboard);
    final workflow = GuidedWorkflowSession();
    final definition = GuidedWorkflowRegistry.workflows.singleWhere(
      (item) => item.id == 'member.registration',
    );
    expect(workflow.restorePaused(definition, 2), isTrue);
    AppRouteId? navigated;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showAssistantWorkspace(
                  context: context,
                  userId: 'assistant-resume-user',
                  workspaceId: 'branch-a',
                  currentRoute: currentRoute,
                  permissions: {
                    'route.members.view',
                    'members.create',
                    'subscriptions.create',
                  },
                  onNavigate: (route) => navigated = route,
                  quickActions: const [],
                  preferences: preferences,
                  workflowSession: workflow,
                  conversationStore: AssistantConversationStore(
                    secretValues: _MemorySecretStore(),
                  ),
                ),
                child: const Text('Open assistant'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open assistant'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('assistant-resumable-workflow-card')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('assistant-resume-saved-workflow')),
    );
    await tester.pumpAndSettle();
    expect(workflow.active, isTrue);
    expect(navigated, AppRouteId.members);
    await tester.pumpWidget(const SizedBox.shrink());
    currentRoute.dispose();
    workflow.dispose();
  });

  testWidgets('conversation history supports resume, new, delete, and clear', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = AssistantLocalPreferences.instance;
    await preferences.load(userId: 'assistant-history-user');
    await preferences.setConversationPersistenceEnabled(true);
    final secretValues = _MemorySecretStore();
    final conversationStore = AssistantConversationStore(
      secretValues: secretValues,
    );
    final currentRoute = ValueNotifier(AppRouteId.dashboard);
    final workflow = GuidedWorkflowSession();

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showAssistantWorkspace(
                  context: context,
                  userId: 'assistant-history-user',
                  workspaceId: 'branch-a',
                  currentRoute: currentRoute,
                  permissions: const {'route.dashboard.view'},
                  onNavigate: (_) {},
                  quickActions: const [],
                  preferences: preferences,
                  workflowSession: workflow,
                  conversationStore: conversationStore,
                ),
                child: const Text('Open assistant'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open assistant'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('logic-fit-assistant-dialog')),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.help_outline_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('assistant-history-button')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('assistant-history-dialog')),
      findsOneWidget,
    );
    expect(
      find.byKey(
        ValueKey(
          'assistant-history-${_firstConversationId(secretValues, conversationStore, 'assistant-history-user', 'branch-a')}',
        ),
      ),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(
        ValueKey(
          'assistant-history-${_firstConversationId(secretValues, conversationStore, 'assistant-history-user', 'branch-a')}',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('assistant-new-conversation-button')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('assistant-history-button')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('assistant-history-dialog')),
        matching: find.byType(ListTile),
      ),
      findsNWidgets(2),
    );

    final deleteButtons = find.byIcon(Icons.delete_outline_rounded);
    await tester.tap(deleteButtons.first);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('assistant-history-button')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('assistant-history-dialog')),
        matching: find.byType(ListTile),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('assistant-clear-all-history')));
    await tester.pumpAndSettle();
    expect(secretValues.values.values, isEmpty);

    currentRoute.dispose();
    workflow.dispose();
  });

  testWidgets(
    'disabled persistence clears saved history and prevents new writes',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final preferences = AssistantLocalPreferences.instance;
      await preferences.load(userId: 'assistant-no-persist-user');
      await preferences.setConversationPersistenceEnabled(false);
      final secrets = _MemorySecretStore();
      final store = AssistantConversationStore(secretValues: secrets);
      final currentRoute = ValueNotifier(AppRouteId.dashboard);
      final workflow = GuidedWorkflowSession();

      Future<void> openAssistant() async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showAssistantWorkspace(
                      context: context,
                      userId: 'assistant-no-persist-user',
                      workspaceId: 'branch-a',
                      currentRoute: currentRoute,
                      permissions: const {'route.dashboard.view'},
                      onNavigate: (_) {},
                      quickActions: const [],
                      preferences: preferences,
                      workflowSession: workflow,
                      conversationStore: store,
                    ),
                    child: const Text('Open assistant'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open assistant'));
        await tester.pumpAndSettle();
      }

      Future<void> send(String prompt) async {
        await tester.enterText(
          find.byKey(const ValueKey('assistant-search-input')),
          prompt,
        );
        await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 400));
      }

      await openAssistant();
      await send('Explain the dashboard');
      expect(secrets.values, isEmpty);

      await preferences.setConversationPersistenceEnabled(true);
      await send('Show dashboard help');
      expect(secrets.values, isNotEmpty);

      await preferences.setConversationPersistenceEnabled(false);
      await tester.pump();
      await tester.pump();
      expect(
        secrets.values,
        isEmpty,
        reason:
            'Disabling persistence must remove prior saved assistant state.',
      );
      await send('Find the members screen');
      expect(
        secrets.values,
        isEmpty,
        reason:
            'Messages created after disabling persistence must stay in memory.',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      final reopenedStore = AssistantConversationStore(secretValues: secrets);
      expect(
        await reopenedStore.load(
          userId: 'assistant-no-persist-user',
          workspaceId: 'branch-a',
          permissions: const {'route.dashboard.view'},
        ),
        isEmpty,
      );
      currentRoute.dispose();
      workflow.dispose();
    },
  );
}

String _firstConversationId(
  _MemorySecretStore secretValues,
  AssistantConversationStore store,
  String userId,
  String workspaceId,
) {
  final key = store.testStorageKey(userId: userId, workspaceId: workspaceId);
  final raw = secretValues.values[key];
  if (raw == null) return 'not-saved';
  final document = jsonDecode(raw) as Map<String, Object?>;
  final items = document['items'] as List<Object?>;
  return (items.first as Map<String, Object?>)['id']! as String;
}
