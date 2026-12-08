import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:top_gym_app/app/services/member_photo_storage.dart';
import 'package:top_gym_app/app/widgets/user_avatar.dart';
import 'package:top_gym_app/app/widgets/member_photo_picker.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  test('prepares supported images as bounded square JPEGs', () {
    final source = image.Image(width: 900, height: 600, numChannels: 3);
    image.fill(source, color: image.ColorRgb8(230, 140, 25));
    final bytes = Uint8List.fromList(image.encodePng(source));

    final prepared = MemberPhotoStorage.prepare(bytes);
    final decoded = image.decodeJpg(prepared);

    expect(prepared.take(3).toList(), [0xff, 0xd8, 0xff]);
    expect(decoded?.width, 512);
    expect(decoded?.height, 512);
    expect(prepared.length, lessThan(MemberPhotoStorage.maxStoredBytes));
  });

  test('rejects unsupported, corrupt, and oversized photos', () {
    expect(
      () => MemberPhotoStorage.prepare(Uint8List.fromList([1, 2, 3, 4])),
      throwsA(
        isA<MemberPhotoException>().having(
          (error) => error.failure,
          'failure',
          MemberPhotoFailure.unsupportedFormat,
        ),
      ),
    );
    expect(
      () => MemberPhotoStorage.prepare(
        Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 0]),
      ),
      throwsA(isA<MemberPhotoException>()),
    );
    expect(
      () => MemberPhotoStorage.prepare(
        Uint8List(MemberPhotoStorage.maxInputBytes + 1),
      ),
      throwsA(
        isA<MemberPhotoException>().having(
          (error) => error.failure,
          'failure',
          MemberPhotoFailure.tooLarge,
        ),
      ),
    );
  });

  test(
    'stores under the durable photo root and safely removes its file',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'logic-fit-photo-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final source = image.Image(width: 32, height: 24, numChannels: 3);
      image.fill(source, color: image.ColorRgb8(50, 100, 160));
      final bytes = Uint8List.fromList(image.encodePng(source));
      final storage = MemberPhotoStorage.local(rootPath: directory.path);

      final stored = await storage.save(bytes);
      expect(File(stored.path).parent.path, directory.path);
      expect(File(stored.path).existsSync(), isTrue);
      expect(stored.path.toLowerCase(), endsWith('.jpg'));
      expect(
        stored.sizeBytes,
        lessThanOrEqualTo(MemberPhotoStorage.maxStoredBytes),
      );
      await storage.delete(stored.path);
      expect(File(stored.path).existsSync(), isFalse);
      final outside = await Directory.systemTemp.createTemp(
        'logic-fit-photo-outside-',
      );
      addTearDown(() => outside.delete(recursive: true));
      final unrelated = File(
        '${outside.path}${Platform.pathSeparator}unrelated.jpg',
      );
      await unrelated.writeAsBytes([1, 2, 3]);
      await expectLater(storage.delete(unrelated.path), throwsArgumentError);
      expect(await unrelated.exists(), isTrue);
    },
  );

  test(
    'member photo changes are authorized, audited, local, and outbox-free',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final owner = await LocalAuthService(db, iterations: 10).createFirstOwner(
        username: 'owner.member-photo',
        displayName: 'Photo Owner',
        password: 'member-photo-test-passphrase',
      );
      final repo = GymRepository(db, actorId: owner.id);
      final memberId = await repo.createMember(
        actor: owner.id,
        memberCode: 'PHOTO-001',
        name: 'Photo Member',
        phone: '01012345678',
        createdAt: DateTime.utc(2026, 11, 26),
      );
      final outboxBefore = await db.select(db.syncOutbox).get();
      final auditBefore = await db.select(db.auditLogs).get();
      final photo = Uint8List.fromList(
        image.encodePng(image.Image(width: 32, height: 32, numChannels: 3)),
      );
      final prepared = MemberPhotoStorage.prepare(photo);
      final temp = await Directory.systemTemp.createTemp(
        'logic-fit-photo-row-',
      );
      addTearDown(() => temp.delete(recursive: true));
      final stored = await MemberPhotoStorage.local(
        rootPath: temp.path,
      ).save(prepared);

      await repo.setMemberPhoto(
        memberId: memberId,
        actor: owner.id,
        photoPath: stored.path,
        photoSizeBytes: stored.sizeBytes,
      );

      expect(
        await repo.memberPhotoPath(memberId: memberId, actor: owner.id),
        stored.path,
      );
      expect(await db.select(db.syncOutbox).get(), outboxBefore);
      final auditsAfter = await db.select(db.auditLogs).get();
      expect(auditsAfter, hasLength(auditBefore.length + 1));
      expect(auditsAfter.last.action, 'member.photo.update');
      expect(auditsAfter.last.nextStateJson, contains('photo_present'));
      expect(auditsAfter.last.nextStateJson, isNot(contains(stored.path)));
      final outboxJson = (await db.select(db.syncOutbox).get())
          .map((operation) => operation.payloadJson)
          .join('\n');
      expect(outboxJson, isNot(contains(stored.path)));

      await expectLater(
        repo.setMemberPhoto(
          memberId: memberId,
          actor: 'not-an-authenticated-user',
          photoPath: null,
        ),
        throwsStateError,
      );
      expect(
        await repo.memberPhotoPath(memberId: memberId, actor: owner.id),
        stored.path,
      );
      await repo.setMemberPhoto(
        memberId: memberId,
        actor: owner.id,
        photoPath: null,
      );
      expect(
        await repo.memberPhotoPath(memberId: memberId, actor: owner.id),
        isNull,
      );
      expect(await db.select(db.syncOutbox).get(), outboxBefore);
      await MemberPhotoStorage.local(rootPath: temp.path).delete(stored.path);
    },
  );

  testWidgets('uses the same circular person avatar when no photo exists', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: UserAvatar(size: 48))),
    );
    expect(find.byIcon(Icons.account_circle_rounded), findsOneWidget);
    expect(tester.getSize(find.byType(UserAvatar)), const Size(48, 48));
  });

  testWidgets('replaces the fallback with an image when a path is available', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: UserAvatar(photoPath: 'C:/member-photo.jpg', size: 48),
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.account_circle_rounded), findsNothing);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('camera unavailable state is explicit and cancellable', (
    tester,
  ) async {
    const cameraChannel = MethodChannel('plugins.flutter.io/camera');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      cameraChannel,
      (call) async => call.method == 'availableCameras' ? <dynamic>[] : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        cameraChannel,
        null,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () =>
                  showMemberPhotoPicker(context, currentPath: null),
              child: const Text('open photo picker'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open photo picker'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(L10n.t('takeMemberPhoto')));
    await tester.pumpAndSettle();
    expect(find.text(L10n.t('memberPhotoCameraUnavailable')), findsOneWidget);
    await tester.tap(find.text(L10n.t('cancelPhotoEditing')).last);
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    await tester.tap(find.text(L10n.t('cancelPhotoEditing')).last);
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  test(
    'migrates a copied v12 Alpha database without changing its data',
    () async {
      final sourcePath =
          Platform.environment['LOGIC_FIT_MEMBER_PHOTO_MIGRATION_COPY'];
      if (sourcePath == null || sourcePath.trim().isEmpty) return;

      // Always migrate a fresh copy. The environment path is an immutable
      // backup fixture; never mutate it, so repeated and parallel runs are safe.
      final testDirectory = await Directory.systemTemp.createTemp(
        'logic-fit-member-photo-migration-',
      );
      addTearDown(() => testDirectory.delete(recursive: true));
      final path = '${testDirectory.path}/member-photos-v12.sqlite';
      await File(sourcePath).copy(path);

      final before = _snapshot(path);
      expect(before.version, 12);
      final upgraded = AppDatabase.forTesting(NativeDatabase(File(path)));
      expect(upgraded.schemaVersion, 18);
      final integrity = await upgraded
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      expect(integrity.data.values.first, 'ok');
      expect(await upgraded.select(upgraded.memberPhotos).get(), isEmpty);
      await upgraded.close();

      final after = _snapshot(path);
      expect(after.version, 18);
      expect(after.integrity, 'ok');
      expect(after.foreignKeyViolations, 0);
      expect(after.tableCounts['member_photos'], 0);
      expect(
        after.staffPhotoColumns,
        containsAll({'photo_path', 'photo_size_bytes'}),
      );
      final priorTables = Map<String, int>.from(before.tableCounts);
      expect(after.tableCounts.keys.toSet(), {
        ...priorTables.keys,
        'member_photos',
      });
      for (final entry in priorTables.entries) {
        expect(after.tableCounts[entry.key], entry.value, reason: entry.key);
      }
      expect(after.outbox, before.outbox);
    },
    skip: Platform.environment['LOGIC_FIT_MEMBER_PHOTO_MIGRATION_COPY'] == null,
  );

  test(
    'migrates v13 staff-account photo columns without changing saved data',
    () async {
      final sourcePath =
          Platform.environment['LOGIC_FIT_STAFF_PHOTO_MIGRATION_COPY'];
      if (sourcePath == null || sourcePath.trim().isEmpty) return;
      final testDirectory = await Directory.systemTemp.createTemp(
        'logic-fit-staff-photo-migration-',
      );
      addTearDown(() => testDirectory.delete(recursive: true));
      final path = '${testDirectory.path}/staff-photos-v13.sqlite';
      await File(sourcePath).copy(path);

      final before = _snapshot(path);
      expect(before.version, 13);
      final upgraded = AppDatabase.forTesting(NativeDatabase(File(path)));
      expect(upgraded.schemaVersion, 18);
      expect(
        (await upgraded.select(upgraded.localStaffAccounts).get()).every(
          (account) => account.photoPath == null,
        ),
        isTrue,
      );
      expect(
        (await upgraded.customSelect('PRAGMA integrity_check').getSingle())
            .data
            .values
            .first,
        'ok',
      );
      expect(
        await upgraded.customSelect('PRAGMA foreign_key_check').get(),
        isEmpty,
      );
      await upgraded.close();

      final after = _snapshot(path);
      expect(after.version, 18);
      expect(after.integrity, 'ok');
      expect(after.foreignKeyViolations, 0);
      expect(after.tableCounts, before.tableCounts);
      expect(after.outbox, before.outbox);
      expect(
        after.staffPhotoColumns,
        containsAll({'photo_path', 'photo_size_bytes'}),
      );
    },
    skip: Platform.environment['LOGIC_FIT_STAFF_PHOTO_MIGRATION_COPY'] == null,
  );
}

_DatabaseSnapshot _snapshot(String path) {
  final db = sqlite.sqlite3.open(path, mode: sqlite.OpenMode.readOnly);
  try {
    final tables = db
        .select(
          "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name",
        )
        .map((row) => row['name'] as String)
        .toList();
    final counts = <String, int>{};
    for (final table in tables) {
      counts[table] =
          db.select('SELECT count(*) AS count FROM "$table"').single['count']
              as int;
    }
    final outbox = db
        .select(
          'SELECT operation_id,state,payload_hash,sequence FROM sync_outbox ORDER BY sequence,operation_id',
        )
        .map(
          (row) => [
            row['operation_id'],
            row['state'],
            row['payload_hash'],
            row['sequence'],
          ],
        )
        .toList();
    return _DatabaseSnapshot(
      version: db.select('PRAGMA user_version').single.values.first as int,
      integrity:
          db.select('PRAGMA integrity_check').single.values.first as String,
      foreignKeyViolations: db.select('PRAGMA foreign_key_check').length,
      tableCounts: counts,
      outbox: outbox,
      staffPhotoColumns: db
          .select('PRAGMA table_info(local_staff_accounts)')
          .map((row) => row['name'] as String)
          .toSet(),
    );
  } finally {
    db.close();
  }
}

class _DatabaseSnapshot {
  const _DatabaseSnapshot({
    required this.version,
    required this.integrity,
    required this.foreignKeyViolations,
    required this.tableCounts,
    required this.outbox,
    required this.staffPhotoColumns,
  });
  final int version;
  final String integrity;
  final int foreignKeyViolations;
  final Map<String, int> tableCounts;
  final List<List<Object?>> outbox;
  final Set<String> staffPhotoColumns;
}
