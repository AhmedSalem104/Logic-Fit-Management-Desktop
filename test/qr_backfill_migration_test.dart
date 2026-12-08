import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';

void main() {
  test('schema v6 assigns stable opaque QR IDs to existing members', () async {
    final directory = await Directory.systemTemp.createTemp('top-gym-qr-v6-');
    addTearDown(() => directory.delete(recursive: true));
    final path = '${directory.path}${Platform.pathSeparator}qr.sqlite';

    final beforeUpgrade = AppDatabase.forTesting(NativeDatabase(File(path)));
    await beforeUpgrade
        .into(beforeUpgrade.members)
        .insert(
          MembersCompanion.insert(
            id: 'member-null',
            memberCode: 'TG-NULL',
            name: 'Member Null QR',
            phone: '01000000001',
            createdAt: DateTime.utc(2026, 1, 1),
          ),
        );
    await beforeUpgrade
        .into(beforeUpgrade.members)
        .insert(
          MembersCompanion.insert(
            id: 'member-empty',
            memberCode: 'TG-EMPTY',
            name: 'Member Empty QR',
            phone: '01000000002',
            createdAt: DateTime.utc(2026, 1, 1),
          ),
        );
    await beforeUpgrade.customStatement(
      "UPDATE members SET qr_token = '' WHERE id = 'member-empty'",
    );
    await beforeUpgrade.customStatement('PRAGMA user_version = 5');
    await beforeUpgrade.close();

    final upgraded = AppDatabase.forTesting(NativeDatabase(File(path)));
    addTearDown(upgraded.close);
    final members = await upgraded.select(upgraded.members).get();
    expect(members, hasLength(2));
    final tokens = members.map((member) => member.qrToken).toList();
    expect(
      tokens.every((token) => token != null && token.length == 32),
      isTrue,
    );
    expect(tokens.toSet(), hasLength(2));

    final repository = GymRepository(upgraded);
    for (final member in members) {
      final token = member.qrToken!;
      final resolved = await repository.findAttendanceMembers('TOPGYM:$token');
      expect(resolved.map((row) => row.id), [member.id]);
    }

    final persisted = await upgraded.select(upgraded.members).get();
    expect(
      persisted.map((member) => member.qrToken),
      members.map((member) => member.qrToken),
      reason: 'QR identifiers remain stable after reopening the database',
    );
    expect(
      await upgraded.customSelect('PRAGMA foreign_key_check').get(),
      isEmpty,
    );
  });
}
