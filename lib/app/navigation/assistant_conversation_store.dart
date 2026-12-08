import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:win32/win32.dart';

abstract interface class AssistantSecretValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class PlatformAssistantSecretValueStore implements AssistantSecretValueStore {
  const PlatformAssistantSecretValueStore();

  static const _prefix = 'logic_fit_assistant_secret_dpapi_v1_';

  String _storageKey(String key) =>
      '$_prefix${sha256.convert(utf8.encode(key)).toString()}';

  @override
  Future<String?> read(String key) async {
    _ensureSupportedPlatform();
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getString(_storageKey(key));
    if (stored == null) return null;
    if (!stored.startsWith('dpapi-v1:')) {
      await preferences.remove(_storageKey(key));
      throw const FormatException('Unsupported protected assistant data.');
    }
    final protected = base64Decode(stored.substring('dpapi-v1:'.length));
    final clear = _unprotect(protected, _entropyFor(key));
    return utf8.decode(clear);
  }

  @override
  Future<void> write(String key, String value) async {
    _ensureSupportedPlatform();
    final protected = _protect(utf8.encode(value), _entropyFor(key));
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _storageKey(key),
      'dpapi-v1:${base64Encode(protected)}',
    );
  }

  @override
  Future<void> delete(String key) async {
    _ensureSupportedPlatform();
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_storageKey(key));
  }

  void _ensureSupportedPlatform() {
    if (!Platform.isWindows) {
      throw UnsupportedError(
        'Protected assistant persistence currently requires Windows DPAPI.',
      );
    }
  }

  Uint8List _entropyFor(String key) =>
      Uint8List.fromList(utf8.encode('LogicFitAssistantConversation:v1:$key'));

  Uint8List _protect(List<int> clear, Uint8List entropy) =>
      _crypt(clear, entropy, protect: true);

  Uint8List _unprotect(List<int> protected, Uint8List entropy) =>
      _crypt(protected, entropy, protect: false);

  Uint8List _crypt(
    List<int> bytes,
    Uint8List entropy, {
    required bool protect,
  }) {
    final input = calloc.allocate<CRYPT_INTEGER_BLOB>(
      sizeOf<CRYPT_INTEGER_BLOB>(),
    );
    final optionalEntropy = calloc.allocate<CRYPT_INTEGER_BLOB>(
      sizeOf<CRYPT_INTEGER_BLOB>(),
    );
    final output = calloc.allocate<CRYPT_INTEGER_BLOB>(
      sizeOf<CRYPT_INTEGER_BLOB>(),
    );
    final inputBytes = calloc.allocate<Uint8>(bytes.length);
    final entropyBytes = calloc.allocate<Uint8>(entropy.length);
    final description = 'Logic Fit assistant local data'.toNativeUtf16();
    try {
      input.ref
        ..cbData = bytes.length
        ..pbData = inputBytes;
      optionalEntropy.ref
        ..cbData = entropy.length
        ..pbData = entropyBytes;
      inputBytes.asTypedList(bytes.length).setAll(0, bytes);
      entropyBytes.asTypedList(entropy.length).setAll(0, entropy);
      final succeeded = protect
          ? CryptProtectData(
              input,
              description,
              optionalEntropy,
              nullptr,
              nullptr,
              1, // CRYPTPROTECT_UI_FORBIDDEN
              output,
            )
          : CryptUnprotectData(
              input,
              nullptr,
              optionalEntropy,
              nullptr,
              nullptr,
              1, // CRYPTPROTECT_UI_FORBIDDEN
              output,
            );
      if (succeeded != TRUE) {
        throw WindowsException(HRESULT_FROM_WIN32(GetLastError()));
      }
      return Uint8List.fromList(
        output.ref.pbData.asTypedList(output.ref.cbData),
      );
    } finally {
      if (output.ref.pbData.address != 0) LocalFree(output.ref.pbData.cast());
      calloc.free(inputBytes);
      calloc.free(entropyBytes);
      calloc.free(description);
      calloc.free(output);
      calloc.free(optionalEntropy);
      calloc.free(input);
    }
  }
}

class AssistantConversationMessage {
  const AssistantConversationMessage(this.text, this.fromUser);

  final String text;
  final bool fromUser;

  Map<String, Object?> toJson() => {'text': text, 'fromUser': fromUser};

  static AssistantConversationMessage? fromJson(Object? value) {
    if (value is! Map) return null;
    final text = value['text'];
    final fromUser = value['fromUser'];
    if (text is! String || fromUser is! bool || text.length > 6000) {
      return null;
    }
    return AssistantConversationMessage(text, fromUser);
  }
}

class AssistantConversation {
  AssistantConversation({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.permissionScope,
    required this.messages,
  });

  final String id;
  String title;
  DateTime updatedAt;
  final String permissionScope;
  final List<AssistantConversationMessage> messages;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'permissionScope': permissionScope,
    'messages': messages.take(100).map((message) => message.toJson()).toList(),
  };

  static AssistantConversation? fromJson(
    Object? value, {
    required String expectedPermissionScope,
  }) {
    if (value is! Map) return null;
    final id = value['id'];
    final title = value['title'];
    final updatedAt = value['updatedAt'];
    final permissionScope = value['permissionScope'];
    final rawMessages = value['messages'];
    if (id is! String ||
        id.isEmpty ||
        title is! String ||
        updatedAt is! String ||
        permissionScope != expectedPermissionScope ||
        rawMessages is! List) {
      return null;
    }
    final parsedDate = DateTime.tryParse(updatedAt);
    if (parsedDate == null) return null;
    final messages = rawMessages
        .take(100)
        .map(AssistantConversationMessage.fromJson)
        .whereType<AssistantConversationMessage>()
        .toList(growable: true);
    return AssistantConversation(
      id: id,
      title: title,
      updatedAt: parsedDate,
      permissionScope: permissionScope as String,
      messages: messages,
    );
  }
}

/// Minimal resumable guidance state. Completion events are deliberately not
/// persisted: a restored guide is paused and revalidates its current step in
/// the live UI before it can advance.
class AssistantWorkflowSnapshot {
  const AssistantWorkflowSnapshot({
    required this.workflowId,
    required this.stepIndex,
    required this.permissionScope,
    required this.savedAt,
  });

  final String workflowId;
  final int stepIndex;
  final String permissionScope;
  final DateTime savedAt;

  Map<String, Object?> toJson() => {
    'workflowId': workflowId,
    'stepIndex': stepIndex,
    'permissionScope': permissionScope,
    'savedAt': savedAt.toUtc().toIso8601String(),
  };

  static AssistantWorkflowSnapshot? fromJson(
    Object? value, {
    required String expectedPermissionScope,
  }) {
    if (value is! Map ||
        value['workflowId'] is! String ||
        (value['workflowId'] as String).isEmpty ||
        value['stepIndex'] is! int ||
        (value['stepIndex'] as int) < 0 ||
        value['permissionScope'] != expectedPermissionScope ||
        value['savedAt'] is! String) {
      return null;
    }
    final savedAt = DateTime.tryParse(value['savedAt'] as String);
    if (savedAt == null) return null;
    return AssistantWorkflowSnapshot(
      workflowId: value['workflowId'] as String,
      stepIndex: value['stepIndex'] as int,
      permissionScope: expectedPermissionScope,
      savedAt: savedAt,
    );
  }
}

/// Stores bounded assistant transcripts as DPAPI-encrypted values. Windows
/// user-scoped encryption and per-record entropy protect content at rest;
/// SharedPreferences contains ciphertext only. No conversation data enters
/// the business database or Sync Outbox.
class AssistantConversationStore {
  const AssistantConversationStore({required this.secretValues});

  static const maxConversations = 30;
  static const maxMessagesPerConversation = 100;

  static const instance = AssistantConversationStore(
    secretValues: PlatformAssistantSecretValueStore(),
  );

  final AssistantSecretValueStore secretValues;

  String _key({required String userId, required String workspaceId}) {
    final scope = '${userId.trim()}\u0000${workspaceId.trim()}';
    final digest = sha256.convert(utf8.encode(scope));
    return 'logic_fit_assistant_conversations_v1_${digest.toString()}';
  }

  String _workflowKey({required String userId, required String workspaceId}) =>
      '${_key(userId: userId, workspaceId: workspaceId)}_workflow_v1';

  @visibleForTesting
  String testStorageKey({
    required String userId,
    required String workspaceId,
  }) => _key(userId: userId, workspaceId: workspaceId);

  String permissionScope(Iterable<String> permissions) {
    final canonical = permissions.toSet().toList()..sort();
    return sha256.convert(utf8.encode(canonical.join('\u0000'))).toString();
  }

  Future<List<AssistantConversation>> load({
    required String userId,
    required String workspaceId,
    required Iterable<String> permissions,
  }) async {
    final key = _key(userId: userId, workspaceId: workspaceId);
    final permissionDigest = permissionScope(permissions);
    final raw = await secretValues.read(key);
    if (raw == null || raw.isEmpty) return <AssistantConversation>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map ||
          decoded['schema'] != 1 ||
          decoded['items'] is! List) {
        return <AssistantConversation>[];
      }
      final conversations = (decoded['items'] as List)
          .take(maxConversations)
          .map(
            (item) => AssistantConversation.fromJson(
              item,
              expectedPermissionScope: permissionDigest,
            ),
          )
          .whereType<AssistantConversation>()
          .toList();
      conversations.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return conversations;
    } on FormatException {
      return <AssistantConversation>[];
    }
  }

  Future<void> save({
    required String userId,
    required String workspaceId,
    required Iterable<String> permissions,
    required Iterable<AssistantConversation> conversations,
  }) async {
    final permissionDigest = permissionScope(permissions);
    final bounded =
        conversations
            .where(
              (conversation) =>
                  conversation.permissionScope == permissionDigest,
            )
            .map((conversation) {
              final messages = conversation.messages
                  .take(maxMessagesPerConversation)
                  .toList(growable: false);
              return AssistantConversation(
                id: conversation.id,
                title: conversation.title,
                updatedAt: conversation.updatedAt,
                permissionScope: conversation.permissionScope,
                messages: messages,
              );
            })
            .toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final payload = jsonEncode({
      'schema': 1,
      'items': bounded
          .take(maxConversations)
          .map((item) => item.toJson())
          .toList(),
    });
    await secretValues.write(
      _key(userId: userId, workspaceId: workspaceId),
      payload,
    );
  }

  Future<void> clear({required String userId, required String workspaceId}) =>
      secretValues.delete(_key(userId: userId, workspaceId: workspaceId));

  Future<AssistantWorkflowSnapshot?> loadWorkflowSnapshot({
    required String userId,
    required String workspaceId,
    required Iterable<String> permissions,
  }) async {
    final key = _workflowKey(userId: userId, workspaceId: workspaceId);
    final raw = await secretValues.read(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['schema'] != 1) return null;
      final snapshot = AssistantWorkflowSnapshot.fromJson(
        decoded['snapshot'],
        expectedPermissionScope: permissionScope(permissions),
      );
      if (snapshot == null) await secretValues.delete(key);
      return snapshot;
    } on FormatException {
      await secretValues.delete(key);
      return null;
    }
  }

  Future<void> saveWorkflowSnapshot({
    required String userId,
    required String workspaceId,
    required Iterable<String> permissions,
    required AssistantWorkflowSnapshot snapshot,
  }) async {
    final permissionDigest = permissionScope(permissions);
    if (snapshot.permissionScope != permissionDigest) return;
    await secretValues.write(
      _workflowKey(userId: userId, workspaceId: workspaceId),
      jsonEncode({'schema': 1, 'snapshot': snapshot.toJson()}),
    );
  }

  Future<void> clearWorkflowSnapshot({
    required String userId,
    required String workspaceId,
  }) => secretValues.delete(
    _workflowKey(userId: userId, workspaceId: workspaceId),
  );
}
