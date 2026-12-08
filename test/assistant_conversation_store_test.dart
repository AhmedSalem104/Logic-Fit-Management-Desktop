import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/navigation/assistant_conversation_store.dart';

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

/// Durable test backend used to model a real process boundary. Each reopened
/// instance reads the same isolated files but has no shared in-memory state.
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
    if (await file.exists()) await file.delete();
  }

  @override
  Future<String?> read(String key) async {
    _ensureOpen();
    final file = _fileFor(key);
    return await file.exists() ? file.readAsString() : null;
  }

  @override
  Future<void> write(String key, String value) async {
    _ensureOpen();
    await _fileFor(key).writeAsString(value, flush: true);
  }
}

void main() {
  group('AssistantConversationStore', () {
    late _MemorySecretStore secrets;
    late AssistantConversationStore store;

    setUp(() {
      secrets = _MemorySecretStore();
      store = AssistantConversationStore(secretValues: secrets);
    });

    test(
      'restores bounded messages only for the same account and branch',
      () async {
        final permissions = {'members.view', 'members.create'};
        final permissionScope = store.permissionScope(permissions);
        final conversation = AssistantConversation(
          id: 'conversation-1',
          title: 'Register a member',
          updatedAt: DateTime.utc(2026, 12, 2),
          permissionScope: permissionScope,
          messages: const [
            AssistantConversationMessage('Add a member', true),
            AssistantConversationMessage('Open the member form', false),
          ],
        );

        await store.save(
          userId: 'user-a',
          workspaceId: 'branch-a',
          permissions: permissions,
          conversations: [conversation],
        );

        final reopenedStore = AssistantConversationStore(secretValues: secrets);
        final restored = await reopenedStore.load(
          userId: 'user-a',
          workspaceId: 'branch-a',
          permissions: permissions,
        );
        expect(restored.single.title, 'Register a member');
        expect(restored.single.messages.map((message) => message.text), [
          'Add a member',
          'Open the member form',
        ]);
        expect(
          await store.load(
            userId: 'user-b',
            workspaceId: 'branch-a',
            permissions: permissions,
          ),
          isEmpty,
        );
        expect(
          await store.load(
            userId: 'user-a',
            workspaceId: 'branch-b',
            permissions: permissions,
          ),
          isEmpty,
        );
      },
    );

    test(
      'does not restore a transcript after effective permissions change',
      () async {
        final conversation = AssistantConversation(
          id: 'conversation-1',
          title: 'Financial report',
          updatedAt: DateTime.utc(2026, 12, 2),
          permissionScope: store.permissionScope({
            'reports.view',
            'reports.financial',
          }),
          messages: const [
            AssistantConversationMessage('Balance report', true),
          ],
        );
        await store.save(
          userId: 'finance-user',
          workspaceId: 'branch-a',
          permissions: {'reports.view', 'reports.financial'},
          conversations: [conversation],
        );

        expect(
          await store.load(
            userId: 'finance-user',
            workspaceId: 'branch-a',
            permissions: {'reports.view'},
          ),
          isEmpty,
        );
      },
    );

    test('deletes only the selected account and workspace history', () async {
      const permissions = {'dashboard.view'};
      final permissionScope = store.permissionScope(permissions);
      final conversation = AssistantConversation(
        id: 'conversation-1',
        title: 'Dashboard',
        updatedAt: DateTime.utc(2026, 12, 2),
        permissionScope: permissionScope,
        messages: const [
          AssistantConversationMessage('Explain dashboard', true),
        ],
      );
      await store.save(
        userId: 'user-a',
        workspaceId: 'branch-a',
        permissions: permissions,
        conversations: [conversation],
      );
      await store.save(
        userId: 'user-a',
        workspaceId: 'branch-b',
        permissions: permissions,
        conversations: [conversation],
      );

      await store.clear(userId: 'user-a', workspaceId: 'branch-a');
      expect(
        await store.load(
          userId: 'user-a',
          workspaceId: 'branch-a',
          permissions: permissions,
        ),
        isEmpty,
      );
      expect(
        await store.load(
          userId: 'user-a',
          workspaceId: 'branch-b',
          permissions: permissions,
        ),
        hasLength(1),
      );
    });

    test('ignores malformed secure-store payload without crashing', () async {
      final permissions = {'members.view'};
      final key = store.testStorageKey(
        userId: 'user-a',
        workspaceId: 'branch-a',
      );
      secrets.values[key] = '{broken';
      expect(
        await store.load(
          userId: 'user-a',
          workspaceId: 'branch-a',
          permissions: permissions,
        ),
        isEmpty,
      );
    });

    test(
      'restores only a paused workflow snapshot for the same permission scope',
      () async {
        const permissions = {'members.create', 'subscription.create'};
        final snapshot = AssistantWorkflowSnapshot(
          workflowId: 'member.registration',
          stepIndex: 2,
          permissionScope: store.permissionScope(permissions),
          savedAt: DateTime.utc(2026, 12, 2),
        );
        await store.saveWorkflowSnapshot(
          userId: 'user-a',
          workspaceId: 'branch-a',
          permissions: permissions,
          snapshot: snapshot,
        );

        final restored = await store.loadWorkflowSnapshot(
          userId: 'user-a',
          workspaceId: 'branch-a',
          permissions: permissions,
        );
        expect(restored?.workflowId, 'member.registration');
        expect(restored?.stepIndex, 2);
        expect(
          await store.loadWorkflowSnapshot(
            userId: 'user-b',
            workspaceId: 'branch-a',
            permissions: permissions,
          ),
          isNull,
        );
        expect(
          await store.loadWorkflowSnapshot(
            userId: 'user-a',
            workspaceId: 'branch-a',
            permissions: {'members.create'},
          ),
          isNull,
          reason: 'A permission change invalidates the saved guide context.',
        );
      },
    );

    test(
      'reopens stored history after process restart with isolation and safe guide context',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'logic-fit-assistant-restart-',
        );
        final permissions = {
          'route.members.view',
          'members.create',
          'subscriptions.create',
        };
        final scope = store.permissionScope(permissions);
        final conversations = [
          AssistantConversation(
            id: 'member-guide',
            title: 'Register a member',
            updatedAt: DateTime.utc(2026, 12, 3, 10),
            permissionScope: scope,
            messages: const [
              AssistantConversationMessage('عايز أضيف عضو', true),
              AssistantConversationMessage('افتح نموذج تسجيل العضو', false),
            ],
          ),
          AssistantConversation(
            id: 'dashboard-help',
            title: 'Dashboard help',
            updatedAt: DateTime.utc(2026, 12, 3, 9),
            permissionScope: scope,
            messages: const [
              AssistantConversationMessage('Explain dashboard', true),
            ],
          ),
        ];
        final firstProcessStorage = _FileSecretStore(directory);
        final firstProcessStore = AssistantConversationStore(
          secretValues: firstProcessStorage,
        );

        try {
          await firstProcessStore.save(
            userId: 'account-a',
            workspaceId: 'branch-a',
            permissions: permissions,
            conversations: conversations,
          );
          await firstProcessStore.saveWorkflowSnapshot(
            userId: 'account-a',
            workspaceId: 'branch-a',
            permissions: permissions,
            snapshot: AssistantWorkflowSnapshot(
              workflowId: 'member.registration',
              stepIndex: 2,
              permissionScope: scope,
              savedAt: DateTime.utc(2026, 12, 3, 10),
            ),
          );
          await firstProcessStorage.close();

          // A new backend and service instance simulate process restart.
          final reopenedStorage = _FileSecretStore(directory);
          final reopenedStore = AssistantConversationStore(
            secretValues: reopenedStorage,
          );
          final restored = await reopenedStore.load(
            userId: 'account-a',
            workspaceId: 'branch-a',
            permissions: permissions,
          );
          expect(restored.map((conversation) => conversation.id), [
            'member-guide',
            'dashboard-help',
          ]);
          expect(restored.first.messages.first.text, 'عايز أضيف عضو');

          expect(
            await reopenedStore.load(
              userId: 'account-b',
              workspaceId: 'branch-a',
              permissions: permissions,
            ),
            isEmpty,
          );
          expect(
            await reopenedStore.load(
              userId: 'account-a',
              workspaceId: 'branch-b',
              permissions: permissions,
            ),
            isEmpty,
          );
          expect(
            await reopenedStore.load(
              userId: 'account-a',
              workspaceId: 'branch-a',
              permissions: {'route.members.view'},
            ),
            isEmpty,
            reason:
                'Restored history must be invalidated after permissions change.',
          );

          final restoredWorkflow = await reopenedStore.loadWorkflowSnapshot(
            userId: 'account-a',
            workspaceId: 'branch-a',
            permissions: permissions,
          );
          expect(restoredWorkflow?.workflowId, 'member.registration');
          expect(restoredWorkflow?.stepIndex, 2);
          expect(
            await reopenedStore.loadWorkflowSnapshot(
              userId: 'account-b',
              workspaceId: 'branch-a',
              permissions: permissions,
            ),
            isNull,
          );
          expect(
            await reopenedStore.loadWorkflowSnapshot(
              userId: 'account-a',
              workspaceId: 'branch-a',
              permissions: {'route.members.view'},
            ),
            isNull,
            reason: 'A saved guide is never resumed with stale permissions.',
          );

          // Persist the UI's deletion result, then prove it survives another
          // process boundary. Clearing history must also remove saved guidance.
          await reopenedStore.save(
            userId: 'account-a',
            workspaceId: 'branch-a',
            permissions: permissions,
            conversations: [conversations.last],
          );
          await reopenedStorage.close();
          final thirdProcessStore = AssistantConversationStore(
            secretValues: _FileSecretStore(directory),
          );
          expect(
            (await thirdProcessStore.load(
              userId: 'account-a',
              workspaceId: 'branch-a',
              permissions: permissions,
            )).map((conversation) => conversation.id),
            ['dashboard-help'],
          );
          await thirdProcessStore.clear(
            userId: 'account-a',
            workspaceId: 'branch-a',
          );
          await thirdProcessStore.clearWorkflowSnapshot(
            userId: 'account-a',
            workspaceId: 'branch-a',
          );
          final finalProcessStore = AssistantConversationStore(
            secretValues: _FileSecretStore(directory),
          );
          expect(
            await finalProcessStore.load(
              userId: 'account-a',
              workspaceId: 'branch-a',
              permissions: permissions,
            ),
            isEmpty,
          );
          expect(
            await finalProcessStore.loadWorkflowSnapshot(
              userId: 'account-a',
              workspaceId: 'branch-a',
              permissions: permissions,
            ),
            isNull,
          );
          await (finalProcessStore.secretValues as _FileSecretStore).close();
        } finally {
          await firstProcessStorage.close();
          if (await directory.exists()) await directory.delete(recursive: true);
        }
      },
    );
  });
}
