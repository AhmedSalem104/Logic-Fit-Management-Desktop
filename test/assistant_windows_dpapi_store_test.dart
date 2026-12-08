import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_gym_app/app/navigation/assistant_conversation_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Windows assistant secret store protects content with DPAPI', () async {
    if (!Platform.isWindows) return;
    SharedPreferences.setMockInitialValues({});
    const store = PlatformAssistantSecretValueStore();
    const key = 'account-and-branch-scoped-test-record';
    const sensitivePayload = 'member phone 01012345678';

    await store.write(key, sensitivePayload);
    final preferences = await SharedPreferences.getInstance();
    final persistedStrings = preferences.getKeys().map(
      (name) => preferences.getString(name) ?? '',
    );
    expect(
      persistedStrings.every((value) => !value.contains(sensitivePayload)),
      isTrue,
    );
    expect(await store.read(key), sensitivePayload);
    await store.delete(key);
    expect(await store.read(key), isNull);
  });
}
