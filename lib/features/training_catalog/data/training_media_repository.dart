import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../app/services/training_image_storage.dart';
import '../../../data/local/app_database.dart';
import '../../../security/app_permission_catalog.dart';
import '../domain/training_catalog_models.dart';

class TrainingMediaRepository {
  TrainingMediaRepository(
    this.db, {
    required this.actorId,
    TrainingImageStorage? storage,
    Uuid? uuid,
  }) : _storage = storage ?? TrainingImageStorage.local(),
       _uuid = uuid ?? const Uuid();

  final AppDatabase db;
  final String actorId;
  final TrainingImageStorage _storage;
  final Uuid _uuid;

  Future<void> _require(String code) =>
      PermissionAuthorizationService(db).require(actorId, code);

  static String viewPermission(TrainingCatalogKind kind) => switch (kind) {
    TrainingCatalogKind.muscles => AppPermissionCatalog.musclesView,
    TrainingCatalogKind.exercises => AppPermissionCatalog.exercisesView,
    TrainingCatalogKind.foods => AppPermissionCatalog.foodsView,
  };

  static String createPermission(TrainingCatalogKind kind) => switch (kind) {
    TrainingCatalogKind.muscles => AppPermissionCatalog.musclesCreate,
    TrainingCatalogKind.exercises => AppPermissionCatalog.exercisesCreate,
    TrainingCatalogKind.foods => AppPermissionCatalog.foodsCreate,
  };

  static String editPermission(TrainingCatalogKind kind) => switch (kind) {
    TrainingCatalogKind.muscles => AppPermissionCatalog.musclesEdit,
    TrainingCatalogKind.exercises => AppPermissionCatalog.exercisesEdit,
    TrainingCatalogKind.foods => AppPermissionCatalog.foodsEdit,
  };

  static String deletePermission(TrainingCatalogKind kind) => switch (kind) {
    TrainingCatalogKind.muscles => AppPermissionCatalog.musclesDelete,
    TrainingCatalogKind.exercises => AppPermissionCatalog.exercisesDelete,
    TrainingCatalogKind.foods => AppPermissionCatalog.foodsDelete,
  };

  Future<List<TrainingMediaAssetView>> listAssets({
    required TrainingCatalogKind kind,
    String query = '',
  }) async {
    await _require(viewPermission(kind));
    final term = query.trim().toLowerCase();
    final files =
        await (db.select(db.trainingMediaFiles)..orderBy([
              (file) => OrderingTerm.desc(file.createdAt),
              (file) => OrderingTerm.asc(file.nameAr),
            ]))
            .get();
    final filtered = files.where((file) {
      if (term.isEmpty) return true;
      return file.nameAr.toLowerCase().contains(term) ||
          (file.nameEn?.toLowerCase().contains(term) ?? false) ||
          file.sha256.contains(term);
    });
    final references = <String, int>{};
    for (final row in await db.select(db.trainingMuscleMedia).get()) {
      references.update(
        row.mediaFileId,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    for (final row in await db.select(db.trainingExerciseMedia).get()) {
      references.update(
        row.mediaFileId,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    for (final row in await db.select(db.trainingFoodMedia).get()) {
      references.update(
        row.mediaFileId,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final provenance = {
      for (final row in await db.select(db.trainingMediaProvenance).get())
        row.mediaFileId: row,
    };
    return filtered
        .map(
          (file) => TrainingMediaAssetView(
            file: file,
            references: references[file.id] ?? 0,
            provenance: provenance[file.id],
          ),
        )
        .toList(growable: false);
  }

  Future<List<TrainingLinkedMedia>> listFor({
    required TrainingCatalogKind kind,
    required String ownerId,
  }) async {
    await _require(viewPermission(kind));
    switch (kind) {
      case TrainingCatalogKind.muscles:
        final query = db.select(db.trainingMuscleMedia).join([
          innerJoin(
            db.trainingMediaFiles,
            db.trainingMediaFiles.id.equalsExp(
              db.trainingMuscleMedia.mediaFileId,
            ),
          ),
        ])..where(db.trainingMuscleMedia.muscleId.equals(ownerId));
        query.orderBy([
          OrderingTerm.asc(db.trainingMuscleMedia.role),
          OrderingTerm.asc(db.trainingMuscleMedia.position),
        ]);
        return _attachProvenance(
          (await query.get())
              .map(
                (row) => TrainingLinkedMedia(
                  file: row.readTable(db.trainingMediaFiles),
                  role: row.readTable(db.trainingMuscleMedia).role,
                  position: row.readTable(db.trainingMuscleMedia).position,
                ),
              )
              .toList(growable: false),
        );
      case TrainingCatalogKind.exercises:
        final query = db.select(db.trainingExerciseMedia).join([
          innerJoin(
            db.trainingMediaFiles,
            db.trainingMediaFiles.id.equalsExp(
              db.trainingExerciseMedia.mediaFileId,
            ),
          ),
        ])..where(db.trainingExerciseMedia.exerciseId.equals(ownerId));
        query.orderBy([
          OrderingTerm.asc(db.trainingExerciseMedia.role),
          OrderingTerm.asc(db.trainingExerciseMedia.position),
        ]);
        return _attachProvenance(
          (await query.get())
              .map(
                (row) => TrainingLinkedMedia(
                  file: row.readTable(db.trainingMediaFiles),
                  role: row.readTable(db.trainingExerciseMedia).role,
                  position: row.readTable(db.trainingExerciseMedia).position,
                ),
              )
              .toList(growable: false),
        );
      case TrainingCatalogKind.foods:
        final query = db.select(db.trainingFoodMedia).join([
          innerJoin(
            db.trainingMediaFiles,
            db.trainingMediaFiles.id.equalsExp(
              db.trainingFoodMedia.mediaFileId,
            ),
          ),
        ])..where(db.trainingFoodMedia.foodId.equals(ownerId));
        query.orderBy([
          OrderingTerm.asc(db.trainingFoodMedia.role),
          OrderingTerm.asc(db.trainingFoodMedia.position),
        ]);
        return _attachProvenance(
          (await query.get())
              .map(
                (row) => TrainingLinkedMedia(
                  file: row.readTable(db.trainingMediaFiles),
                  role: row.readTable(db.trainingFoodMedia).role,
                  position: row.readTable(db.trainingFoodMedia).position,
                ),
              )
              .toList(growable: false),
        );
    }
  }

  Future<List<TrainingLinkedMedia>> _attachProvenance(
    List<TrainingLinkedMedia> items,
  ) async {
    if (items.isEmpty) return items;
    final ids = items.map((item) => item.file.id).toSet();
    final rows = await (db.select(
      db.trainingMediaProvenance,
    )..where((row) => row.mediaFileId.isIn(ids))).get();
    final provenance = {for (final row in rows) row.mediaFileId: row};
    return items
        .map(
          (item) => TrainingLinkedMedia(
            file: item.file,
            role: item.role,
            position: item.position,
            provenance: provenance[item.file.id],
          ),
        )
        .toList(growable: false);
  }

  Future<Uint8List> readImage(TrainingMediaFile file) =>
      _storage.read(file.path);

  Future<TrainingMediaCurationNoteView?> curationNote({
    required TrainingCatalogKind kind,
    required String ownerId,
  }) async {
    await _require(viewPermission(kind));
    final row =
        await (db.select(db.trainingMediaCurationNotes)..where(
              (note) =>
                  note.catalogKind.equals(kind.name) &
                  note.ownerId.equals(ownerId),
            ))
            .getSingleOrNull();
    return row == null
        ? null
        : TrainingMediaCurationNoteView(
            reasonCode: row.reasonCode,
            reasonTextAr: row.reasonTextAr,
            reasonTextEn: row.reasonTextEn,
            sourceQuery: row.sourceQuery,
          );
  }

  Future<TrainingMediaFile> importImage({
    required Uint8List bytes,
    required String nameAr,
    String? nameEn,
    required TrainingCatalogKind kind,
    required String permissionCode,
    TrainingMediaAttribution? attribution,
  }) async {
    await _require(permissionCode);
    final cleanName = requiredCatalogName(nameAr);
    final prepared = TrainingImageStorage.prepare(bytes);
    final stored = await _storage.save(prepared);
    final existing = await (db.select(
      db.trainingMediaFiles,
    )..where((file) => file.sha256.equals(stored.sha256))).getSingleOrNull();
    if (existing != null) {
      if (attribution != null &&
          await (db.select(db.trainingMediaProvenance)
                    ..where((row) => row.mediaFileId.equals(existing.id)))
                  .getSingleOrNull() ==
              null) {
        await db
            .into(db.trainingMediaProvenance)
            .insert(
              TrainingMediaProvenanceCompanion.insert(
                mediaFileId: existing.id,
                sourceName: attribution.sourceName,
                sourceUrl: Value(cleanOptional(attribution.sourceUrl)),
                licenseName: attribution.licenseName,
                licenseUrl: Value(cleanOptional(attribution.licenseUrl)),
                attributionText: Value(
                  cleanOptional(attribution.attributionText),
                ),
                credit: Value(cleanOptional(attribution.credit)),
                importedAt: DateTime.now().toUtc(),
              ),
            );
      }
      return existing;
    }

    final id = _uuid.v4();
    final at = DateTime.now().toUtc();
    try {
      await db.transaction(() async {
        await db
            .into(db.trainingMediaFiles)
            .insert(
              TrainingMediaFilesCompanion.insert(
                id: id,
                sha256: stored.sha256,
                path: stored.path,
                nameAr: cleanName,
                nameEn: Value(cleanOptional(nameEn)),
                width: stored.width,
                height: stored.height,
                sizeBytes: stored.bytes.length,
                createdBy: actorId,
                createdAt: at,
              ),
            );
        final source =
            attribution ??
            const TrainingMediaAttribution(
              sourceName: 'User-provided image',
              licenseName: 'Unverified user-supplied rights',
              attributionText:
                  'Uploaded locally by a staff user; source and usage rights were not independently verified.',
            );
        await db
            .into(db.trainingMediaProvenance)
            .insert(
              TrainingMediaProvenanceCompanion.insert(
                mediaFileId: id,
                sourceName: source.sourceName,
                sourceUrl: Value(cleanOptional(source.sourceUrl)),
                licenseName: source.licenseName,
                licenseUrl: Value(cleanOptional(source.licenseUrl)),
                attributionText: Value(cleanOptional(source.attributionText)),
                credit: Value(cleanOptional(source.credit)),
                importedAt: at,
              ),
            );
        await _audit('training_media_import', id, {
          'name_ar': cleanName,
          'name_en': cleanOptional(nameEn),
          'sha256': stored.sha256,
          'width': stored.width,
          'height': stored.height,
          'size_bytes': stored.bytes.length,
          'catalog': kind.name,
        }, at);
      });
    } catch (_) {
      if (stored.createdNewFile) await _storage.delete(stored.path);
      rethrow;
    }
    return (await (db.select(
      db.trainingMediaFiles,
    )..where((file) => file.id.equals(id))).getSingle());
  }

  Future<void> deleteUnused({
    required String mediaFileId,
    required TrainingCatalogKind kind,
  }) async {
    await _require(deletePermission(kind));
    TrainingMediaFile? removed;
    final at = DateTime.now().toUtc();
    await db.transaction(() async {
      final file = await (db.select(
        db.trainingMediaFiles,
      )..where((row) => row.id.equals(mediaFileId))).getSingleOrNull();
      if (file == null) return;
      if (await _referenceCount(mediaFileId) != 0) {
        throw StateError('A linked image cannot be deleted from the library.');
      }
      removed = file;
      await (db.delete(
        db.trainingMediaFiles,
      )..where((row) => row.id.equals(mediaFileId))).go();
      await _audit('training_media_delete', mediaFileId, {
        'name_ar': file.nameAr,
        'sha256': file.sha256,
      }, at);
    });
    if (removed != null) await _storage.delete(removed!.path);
  }

  Future<int> _referenceCount(String mediaFileId) async {
    final result = await db
        .customSelect(
          '''SELECT
          (SELECT COUNT(*) FROM training_muscle_media WHERE media_file_id = ?) +
          (SELECT COUNT(*) FROM training_exercise_media WHERE media_file_id = ?) +
          (SELECT COUNT(*) FROM training_food_media WHERE media_file_id = ?)
          AS link_count''',
          variables: [
            Variable.withString(mediaFileId),
            Variable.withString(mediaFileId),
            Variable.withString(mediaFileId),
          ],
        )
        .getSingle();
    return result.read<int>('link_count');
  }

  static Future<void> syncLinks({
    required AppDatabase db,
    required Uuid uuid,
    required TrainingCatalogKind kind,
    required String ownerId,
    required List<TrainingMediaSelection> media,
  }) async {
    validateSelection(kind, media);
    final ids = media.map((item) => item.mediaFileId).toSet();
    if (ids.length != media.length) {
      throw ArgumentError('An image cannot be assigned twice to one item.');
    }
    if (ids.isNotEmpty) {
      final files = await (db.select(
        db.trainingMediaFiles,
      )..where((file) => file.id.isIn(ids))).get();
      if (files.length != ids.length) {
        throw StateError('One or more selected library images are missing.');
      }
    }
    final roles = media.map((item) => '${item.role}:${item.position}').toSet();
    if (roles.length != media.length) {
      throw ArgumentError('Image positions must be unique within each role.');
    }

    switch (kind) {
      case TrainingCatalogKind.muscles:
        await (db.delete(
          db.trainingMuscleMedia,
        )..where((row) => row.muscleId.equals(ownerId))).go();
        for (final item in media) {
          await db
              .into(db.trainingMuscleMedia)
              .insert(
                TrainingMuscleMediaCompanion.insert(
                  id: uuid.v4(),
                  muscleId: ownerId,
                  mediaFileId: item.mediaFileId,
                  role: item.role,
                  position: Value(item.position),
                ),
              );
        }
      case TrainingCatalogKind.exercises:
        await (db.delete(
          db.trainingExerciseMedia,
        )..where((row) => row.exerciseId.equals(ownerId))).go();
        for (final item in media) {
          await db
              .into(db.trainingExerciseMedia)
              .insert(
                TrainingExerciseMediaCompanion.insert(
                  id: uuid.v4(),
                  exerciseId: ownerId,
                  mediaFileId: item.mediaFileId,
                  role: item.role,
                  position: Value(item.position),
                ),
              );
        }
      case TrainingCatalogKind.foods:
        await (db.delete(
          db.trainingFoodMedia,
        )..where((row) => row.foodId.equals(ownerId))).go();
        for (final item in media) {
          await db
              .into(db.trainingFoodMedia)
              .insert(
                TrainingFoodMediaCompanion.insert(
                  id: uuid.v4(),
                  foodId: ownerId,
                  mediaFileId: item.mediaFileId,
                  role: item.role,
                  position: Value(item.position),
                ),
              );
        }
    }

    // A verified picture supersedes the importer note that this record had no
    // licensed match. Keep notes that document regional anatomy, generic food
    // imagery, or a single-pose/isometric limitation.
    if (media.isNotEmpty) {
      final note =
          await (db.select(db.trainingMediaCurationNotes)..where(
                (row) =>
                    row.catalogKind.equals(kind.name) &
                    row.ownerId.equals(ownerId),
              ))
              .getSingleOrNull();
      if (note?.reasonCode.startsWith('no_verified_') ?? false) {
        await (db.delete(
          db.trainingMediaCurationNotes,
        )..where((row) => row.id.equals(note!.id))).go();
      }
    }
  }

  static void validateSelection(
    TrainingCatalogKind kind,
    List<TrainingMediaSelection> media, {
    bool requirePrimary = false,
  }) {
    final acceptedRoles = switch (kind) {
      TrainingCatalogKind.muscles => {'map', 'gallery'},
      TrainingCatalogKind.exercises => {'start', 'end', 'gallery'},
      TrainingCatalogKind.foods => {'cover', 'gallery'},
    };
    if (media.any((item) => !acceptedRoles.contains(item.role))) {
      throw ArgumentError('Image role does not match the catalog item.');
    }
    if (!requirePrimary) return;
    final roles = media.map((item) => item.role).toSet();
    switch (kind) {
      case TrainingCatalogKind.muscles:
        if (!roles.contains('map')) {
          throw ArgumentError('A muscle-location image is required.');
        }
      case TrainingCatalogKind.exercises:
        final start = media.where((item) => item.role == 'start').toList();
        final end = media.where((item) => item.role == 'end').toList();
        if (start.length != 1 || end.length != 1) {
          throw ArgumentError('Exercise start and end images are required.');
        }
        if (start.single.mediaFileId == end.single.mediaFileId) {
          throw ArgumentError('Start and end images must show distinct poses.');
        }
      case TrainingCatalogKind.foods:
        if (!roles.contains('cover')) {
          throw ArgumentError('A food image is required.');
        }
    }
  }

  Future<void> _audit(
    String action,
    String entityId,
    Map<String, Object?> next,
    DateTime at,
  ) async {
    await db
        .into(db.auditLogs)
        .insert(
          AuditLogsCompanion.insert(
            id: _uuid.v4(),
            actorId: actorId,
            action: action,
            entityType: 'training_media_file',
            entityId: entityId,
            priorStateJson: const Value.absent(),
            nextStateJson: jsonEncode(next),
            at: at,
          ),
        );
  }
}
