import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_gym_app/app/navigation/app_route_registry.dart';
import 'package:top_gym_app/app/navigation/assistant_conversation_store.dart';
import 'package:top_gym_app/app/navigation/assistant_local_preferences.dart';
import 'package:top_gym_app/app/navigation/guided_workflow_engine.dart';
import 'package:top_gym_app/app/widgets/workspace_sidebar.dart';
import 'package:top_gym_app/security/app_permission_catalog.dart';

class _FileSecretStore implements AssistantSecretValueStore {
  _FileSecretStore(this.directory);

  final Directory directory;
  bool _closed = false;

  File _fileFor(String key) => File(
    '${directory.path}${Platform.pathSeparator}'
    '${base64Url.encode(utf8.encode(key))}.secret-test',
  );

  void _ensureOpen() {
    if (_closed) throw StateError('The simulated process storage is closed.');
  }

  Future<void> close() async {
    _closed = true;
  }

  @override
  Future<void> delete(String key) async {
    _ensureOpen();
    final file = _fileFor(key);
    if (file.existsSync()) file.deleteSync();
  }

  @override
  Future<String?> read(String key) async {
    _ensureOpen();
    final file = _fileFor(key);
    return file.existsSync() ? file.readAsStringSync() : null;
  }

  @override
  Future<void> write(String key, String value) async {
    _ensureOpen();
    _fileFor(key).writeAsStringSync(value, flush: true);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'shell saves guide progress and restores it paused after restart',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final preferences = AssistantLocalPreferences.instance;
      await preferences.load(userId: 'workflow-resume-user');
      await preferences.setConversationPersistenceEnabled(true);
      final directory = Directory.systemTemp.createTempSync(
        'logic-fit-workflow-restart-',
      );
      final storageBackends = <_FileSecretStore>[];
      addTearDown(() async {
        for (final backend in storageBackends) {
          await backend.close();
        }
        if (directory.existsSync()) directory.deleteSync(recursive: true);
      });
      AssistantConversationStore openStore() {
        final backend = _FileSecretStore(directory);
        storageBackends.add(backend);
        return AssistantConversationStore(secretValues: backend);
      }

      final store = openStore();
      final permissions = AppPermissionCatalog.allCodes;
      final firstSession = GuidedWorkflowSession();

      WorkspaceSidebarHost shell(
        GuidedWorkflowSession session,
        Key key,
        AssistantConversationStore conversationStore,
      ) => WorkspaceSidebarHost(
        key: key,
        clubName: 'Logic Fit',
        sidebarColor: 0,
        primaryColor: 0xff2563eb,
        secondaryColor: 0xff059669,
        activeRoute: AppRouteId.dashboard,
        onSelect: (_) {},
        permissions: permissions,
        userId: 'workflow-resume-user',
        workspaceId: 'branch-a',
        reducedMotion: true,
        workflowSession: session,
        conversationStore: conversationStore,
        child: const SizedBox.expand(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: shell(firstSession, const ValueKey('first-shell'), store),
        ),
      );
      // The persistent shell contains an attention animation in production.
      // Reduced motion disables it here; bounded pumps also keep this test
      // deterministic if another shell ticker is added later.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      final memberWorkflow = GuidedWorkflowRegistry.workflows.singleWhere(
        (workflow) => workflow.id == 'member.registration',
      );
      firstSession.start(memberWorkflow);
      expect(firstSession.completeEvent('member.registration.open'), isTrue);
      await tester.pump(const Duration(milliseconds: 200));

      final saved = await store.loadWorkflowSnapshot(
        userId: 'workflow-resume-user',
        workspaceId: 'branch-a',
        permissions: permissions,
      );
      expect(saved?.workflowId, 'member.registration');
      expect(saved?.stepIndex, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      firstSession.dispose();
      await storageBackends.last.close();
      final restartedStore = openStore();
      final restartedSession = GuidedWorkflowSession();
      await tester.pumpWidget(
        MaterialApp(
          home: shell(
            restartedSession,
            const ValueKey('restarted-shell'),
            restartedStore,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(restartedSession.workflow?.id, 'member.registration');
      expect(restartedSession.stepIndex, 1);
      expect(restartedSession.paused, isTrue);
      expect(restartedSession.active, isFalse);

      await preferences.setConversationPersistenceEnabled(false);
      await tester.pump();
      await tester.pump();
      expect(
        await restartedStore.loadWorkflowSnapshot(
          userId: 'workflow-resume-user',
          workspaceId: 'branch-a',
          permissions: permissions,
        ),
        isNull,
        reason: 'Disabling persistence clears saved guided workflow context.',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      restartedSession.dispose();
    },
  );
}
