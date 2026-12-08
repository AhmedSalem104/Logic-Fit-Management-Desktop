import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:top_gym_app/app/services/training_image_storage.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/local/database_backup_service.dart';
import 'package:top_gym_app/features/training_catalog/data/training_catalog_repository.dart';
import 'package:top_gym_app/features/training_catalog/data/training_media_repository.dart';
import 'package:top_gym_app/features/training_catalog/domain/training_catalog_models.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('media provenance is retained with the uploaded image', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final directory = await Directory.systemTemp.createTemp(
      'logic-fit-media-credit-',
    );
    try {
      final owner = await LocalAuthService(db, iterations: 1000)
          .createFirstOwner(
            username: 'credit.owner',
            displayName: 'Credit Owner',
            password: 'credit-test-passphrase',
          );
      final media = TrainingMediaRepository(
        db,
        actorId: owner.id,
        storage: TrainingImageStorage.local(rootPath: directory.path),
      );
      final imported = await media.importImage(
        bytes: _image(72),
        nameAr: 'خريطة تشريحية',
        nameEn: 'Anatomy map',
        kind: TrainingCatalogKind.muscles,
        permissionCode: TrainingMediaRepository.createPermission(
          TrainingCatalogKind.muscles,
        ),
        attribution: const TrainingMediaAttribution(
          sourceName: 'BodyParts3D',
          sourceUrl: 'https://lifesciencedb.jp/bp3d/info_en/webapi/',
          licenseName: 'CC BY 4.0',
          licenseUrl: 'https://creativecommons.org/licenses/by/4.0/',
          credit: 'Life Science Integrated Database Center',
        ),
      );

      final assets = await media.listAssets(kind: TrainingCatalogKind.muscles);
      expect(assets, hasLength(1));
      expect(assets.single.file.id, imported.id);
      expect(assets.single.provenance?.sourceName, 'BodyParts3D');
      expect(assets.single.provenance?.licenseName, 'CC BY 4.0');
      expect(
        assets.single.provenance?.credit,
        'Life Science Integrated Database Center',
      );
    } finally {
      await db.close();
      await directory.delete(recursive: true);
    }
  });

  test(
    'local image library deduplicates content and enforces primary roles',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final directory = await Directory.systemTemp.createTemp(
        'logic-fit-media-',
      );
      final storageRoot = Directory(
        '${directory.path}${Platform.pathSeparator}LogicFit${Platform.pathSeparator}training-library',
      );
      try {
        final owner = await LocalAuthService(db, iterations: 1000)
            .createFirstOwner(
              username: 'library.owner',
              displayName: 'Library Owner',
              password: 'library-test-passphrase',
            );
        final media = TrainingMediaRepository(
          db,
          actorId: owner.id,
          storage: TrainingImageStorage.local(rootPath: storageRoot.path),
        );
        final bytes = _image(36);
        final first = await media.importImage(
          bytes: bytes,
          nameAr: 'عضلة الصدر',
          nameEn: 'Chest map',
          kind: TrainingCatalogKind.muscles,
          permissionCode: TrainingMediaRepository.createPermission(
            TrainingCatalogKind.muscles,
          ),
        );
        final duplicate = await media.importImage(
          bytes: bytes,
          nameAr: 'نسخة أخرى',
          kind: TrainingCatalogKind.foods,
          permissionCode: TrainingMediaRepository.createPermission(
            TrainingCatalogKind.foods,
          ),
        );
        expect(duplicate.id, first.id);
        expect(await Directory(storageRoot.path).list().length, 1);

        final catalog = TrainingCatalogRepository(db, actorId: owner.id);
        final muscleId = await catalog.createMuscle(
          TrainingMuscleInput(
            nameAr: 'الصدر',
            media: [TrainingMediaSelection(mediaFileId: first.id, role: 'map')],
          ),
        );
        final start = await media.importImage(
          bytes: _image(64),
          nameAr: 'البداية',
          kind: TrainingCatalogKind.exercises,
          permissionCode: TrainingMediaRepository.createPermission(
            TrainingCatalogKind.exercises,
          ),
        );
        final end = await media.importImage(
          bytes: _image(92),
          nameAr: 'النهاية',
          kind: TrainingCatalogKind.exercises,
          permissionCode: TrainingMediaRepository.createPermission(
            TrainingCatalogKind.exercises,
          ),
        );
        await expectLater(
          catalog.createExercise(TrainingExerciseInput(nameAr: 'ضغط صدر')),
          throwsArgumentError,
        );
        final exerciseId = await catalog.createExercise(
          TrainingExerciseInput(
            nameAr: 'ضغط صدر',
            targetMuscleId: muscleId,
            media: [
              TrainingMediaSelection(mediaFileId: start.id, role: 'start'),
              TrainingMediaSelection(mediaFileId: end.id, role: 'end'),
            ],
          ),
        );
        final exerciseImages = await media.listFor(
          kind: TrainingCatalogKind.exercises,
          ownerId: exerciseId,
        );
        expect(exerciseImages.map((item) => item.role).toSet(), {
          'start',
          'end',
        });
        expect(await media.readImage(exerciseImages.first.file), isNotEmpty);
        await expectLater(
          media.deleteUnused(
            mediaFileId: first.id,
            kind: TrainingCatalogKind.muscles,
          ),
          throwsStateError,
        );
        expect(await db.select(db.syncOutbox).get(), isEmpty);
      } finally {
        await db.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test(
    'backup and restore retain the image library and mixed outbox states',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'logic-fit-library-backup-',
      );
      final databasePath =
          '${directory.path}${Platform.pathSeparator}local.sqlite';
      final backupPath =
          '${directory.path}${Platform.pathSeparator}snapshot.sqlite';
      final imageRoot = Directory(
        '${directory.path}${Platform.pathSeparator}LogicFit${Platform.pathSeparator}training-library',
      );
      var db = AppDatabase.forTesting(NativeDatabase(File(databasePath)));
      try {
        final owner = await LocalAuthService(db, iterations: 1000)
            .createFirstOwner(
              username: 'backup.owner',
              displayName: 'Backup Owner',
              password: 'backup-test-passphrase',
            );
        final media = TrainingMediaRepository(
          db,
          actorId: owner.id,
          storage: TrainingImageStorage.local(rootPath: imageRoot.path),
        );
        final asset = await media.importImage(
          bytes: _image(120),
          nameAr: 'خريطة عضلة',
          kind: TrainingCatalogKind.muscles,
          permissionCode: TrainingMediaRepository.createPermission(
            TrainingCatalogKind.muscles,
          ),
        );
        final catalog = TrainingCatalogRepository(db, actorId: owner.id);
        await catalog.createMuscle(
          TrainingMuscleInput(
            nameAr: 'عضلة تجريبية',
            media: [TrainingMediaSelection(mediaFileId: asset.id, role: 'map')],
          ),
        );
        final gym = GymRepository(db);
        final memberId = await gym.createMember(
          actor: owner.id,
          memberCode: 'LF-BACKUP-001',
          name: 'Backup Member',
          phone: '01000000000',
        );
        await gym.updateMember(
          memberId: memberId,
          actor: owner.id,
          name: 'Backup Member Updated',
          phone: '01000000000',
        );
        await db.customStatement(
          "UPDATE sync_outbox SET state = 'acknowledged', acknowledged_at = ? WHERE sequence = 1",
          [DateTime.now().toUtc().millisecondsSinceEpoch],
        );
        final outboxBefore = await db.select(db.syncOutbox).get();
        expect(outboxBefore.map((row) => row.state), [
          'acknowledged',
          'pending',
        ]);
        final snapshot = await DatabaseBackupService.createBackup(
          db,
          destinationPath: backupPath,
        );
        final backedUpImage = File(
          '${snapshot.path}.training-images${Platform.pathSeparator}${asset.sha256}.jpg',
        );
        expect(await backedUpImage.exists(), isTrue);
        await db.close();
        await File(asset.path).delete();

        final restored = await DatabaseBackupService.restore(
          backupPath: snapshot.path,
          activeDatabasePath: databasePath,
          trainingMediaRootOverride: imageRoot.path,
        );
        expect(restored.preRestoreBackup, isNotNull);
        db = AppDatabase.forTesting(NativeDatabase(File(databasePath)));
        final mediaRow = await db.select(db.trainingMediaFiles).getSingle();
        final restoredMedia = TrainingMediaRepository(
          db,
          actorId: owner.id,
          storage: TrainingImageStorage.local(rootPath: imageRoot.path),
        );
        expect(await restoredMedia.readImage(mediaRow), isNotEmpty);
        final outboxAfter = await db.select(db.syncOutbox).get();
        expect(
          outboxAfter.map((row) => row.operationId),
          outboxBefore.map((row) => row.operationId),
        );
        expect(
          outboxAfter.map((row) => row.state),
          outboxBefore.map((row) => row.state),
        );
        expect(
          await db.customSelect('PRAGMA integrity_check').get(),
          isNotEmpty,
        );
        expect(
          await db.customSelect('PRAGMA foreign_key_check').get(),
          isEmpty,
        );
      } finally {
        try {
          await db.close();
        } catch (_) {}
        await directory.delete(recursive: true);
      }
    },
  );
}

Uint8List _image(int shade) {
  final canvas = image.Image(width: 16, height: 16);
  image.fill(canvas, color: image.ColorRgb8(shade, 100, 190));
  return Uint8List.fromList(image.encodePng(canvas));
}
