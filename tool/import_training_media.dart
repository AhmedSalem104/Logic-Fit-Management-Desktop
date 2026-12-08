import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:uuid/uuid.dart';

import 'package:top_gym_app/app/services/training_image_storage.dart';
import 'package:top_gym_app/data/local/app_database.dart';

/// Local-only, idempotent library population tool. It intentionally does not
/// write the sync outbox. Run first against a verified copy of the SQLite file.
Future<void> main(List<String> args) async {
  final options = _arguments(args);
  final databasePath = options['db'];
  final manifestPath = options['manifest'];
  final imageRoot = options['image-root'];
  if (databasePath == null || manifestPath == null || imageRoot == null) {
    stderr.writeln(
      'Usage: dart run tool/import_training_media.dart '
      '--db=<sqlite-file> --manifest=<json> --image-root=<folder>',
    );
    exitCode = 64;
    return;
  }

  final manifest = _asMap(
    jsonDecode(await File(manifestPath).readAsString()) as Map,
  );
  final assets = _asMap(manifest['assets'] as Map);
  final importSource =
      manifest['source_kind'] as String? ?? 'training_library_seed';
  final entries = (manifest['entries'] as List).map(
    (row) => _asMap(row as Map),
  );
  final gaps = (manifest['gaps'] as List? ?? const <Object?>[])
      .map((row) => _asMap(row as Map))
      .toList(growable: false);

  final db = AppDatabase.forTesting(
    NativeDatabase(File(databasePath), logStatements: false),
  );
  final storage = TrainingImageStorage.local(rootPath: imageRoot);
  const uuid = Uuid();
  final newlyWrittenPaths = <String>[];

  try {
    // Opening the database executes the normal forward Drift migration.
    await db.customSelect('SELECT 1').get();
    final actor =
        await (db.select(db.localStaffAccounts)
              ..where((account) => account.role.equals('owner'))
              ..orderBy([(account) => OrderingTerm.asc(account.createdAt)])
              ..limit(1))
            .getSingleOrNull();
    final actorId = options['actor'] ?? actor?.id;
    if (actorId == null || actorId.isEmpty) {
      throw StateError(
        'A local owner account is required to attribute imports.',
      );
    }
    final actorExists = await (db.select(
      db.localStaffAccounts,
    )..where((account) => account.id.equals(actorId))).getSingleOrNull();
    if (actorExists == null) {
      throw StateError('The requested actor does not exist.');
    }

    final imageIdsByKey = <String, String>{};
    final now = DateTime.now().toUtc();
    var importedFiles = 0;
    var existingFiles = 0;

    await db.transaction(() async {
      for (final assetEntry in assets.entries) {
        final key = assetEntry.key;
        final asset = _asMap(assetEntry.value as Map);
        final bytes = await File(asset['path'] as String).readAsBytes();
        final prepared = TrainingImageStorage.prepare(bytes);
        var media =
            await (db.select(db.trainingMediaFiles)
                  ..where((row) => row.sha256.equals(prepared.sha256)))
                .getSingleOrNull();
        if (media == null) {
          media = await _insertFile(
            db: db,
            storage: storage,
            prepared: prepared,
            nameAr: asset['name_ar'] as String,
            nameEn: asset['name_en'] as String?,
            attribution: _asMap(asset['provenance'] as Map),
            actorId: actorId,
            at: now,
            uuid: uuid,
            onNewPath: newlyWrittenPaths.add,
          );
          importedFiles++;
        } else {
          existingFiles++;
          final provenance =
              await (db.select(db.trainingMediaProvenance)
                    ..where((row) => row.mediaFileId.equals(media!.id)))
                  .getSingleOrNull();
          if (provenance == null) {
            final attribution = _asMap(asset['provenance'] as Map);
            await db
                .into(db.trainingMediaProvenance)
                .insert(
                  TrainingMediaProvenanceCompanion.insert(
                    mediaFileId: media.id,
                    sourceName: attribution['source_name'] as String,
                    sourceUrl: Value(attribution['source_url'] as String?),
                    licenseName: attribution['license_name'] as String,
                    licenseUrl: Value(attribution['license_url'] as String?),
                    attributionText: Value(
                      attribution['attribution_text'] as String?,
                    ),
                    credit: Value(attribution['credit'] as String?),
                    importedAt: now,
                  ),
                );
          }
        }
        imageIdsByKey[key] = media.id;
      }

      for (final entry in entries) {
        final kind = entry['kind'] as String;
        final ownerId = entry['owner_id'] as String;
        final links = (entry['links'] as List).map((row) => _asMap(row as Map));
        final existingCount = switch (kind) {
          'muscles' =>
            await (db.select(db.trainingMuscleMedia)
                  ..where((row) => row.muscleId.equals(ownerId)))
                .get()
                .then((rows) => rows.length),
          'exercises' =>
            await (db.select(db.trainingExerciseMedia)
                  ..where((row) => row.exerciseId.equals(ownerId)))
                .get()
                .then((rows) => rows.length),
          'foods' =>
            await (db.select(db.trainingFoodMedia)
                  ..where((row) => row.foodId.equals(ownerId)))
                .get()
                .then((rows) => rows.length),
          _ => throw ArgumentError('Unknown catalog kind: $kind'),
        };
        if (existingCount > 0) continue;

        final resolved = <({String mediaId, String role, int position})>[];
        var position = 0;
        for (final link in links) {
          final mediaId = imageIdsByKey[link['asset_key'] as String];
          if (mediaId == null) throw StateError('Missing imported image link.');
          resolved.add((
            mediaId: mediaId,
            role: link['role'] as String,
            position: position++,
          ));
        }
        if (resolved.isEmpty) continue;
        await _insertLinks(db, kind, ownerId, resolved, uuid);
        await db
            .into(db.auditLogs)
            .insert(
              AuditLogsCompanion.insert(
                id: uuid.v4(),
                actorId: actorId,
                action: 'training_media_catalog_import',
                entityType: 'training_$kind',
                entityId: ownerId,
                priorStateJson: const Value.absent(),
                nextStateJson: jsonEncode({
                  'media': resolved
                      .map(
                        (item) => {
                          'role': item.role,
                          'media_file_id': item.mediaId,
                        },
                      )
                      .toList(),
                  'import_source': importSource,
                }),
                at: now,
              ),
            );
      }

      for (final note in gaps) {
        final kind = note['kind'] as String;
        final ownerId = note['owner_id'] as String;
        final existing =
            await (db.select(db.trainingMediaCurationNotes)..where(
                  (row) =>
                      row.catalogKind.equals(kind) &
                      row.ownerId.equals(ownerId),
                ))
                .getSingleOrNull();
        if (existing == null) {
          await db
              .into(db.trainingMediaCurationNotes)
              .insert(
                TrainingMediaCurationNotesCompanion.insert(
                  id: uuid.v4(),
                  catalogKind: kind,
                  ownerId: ownerId,
                  reasonCode: note['reason_code'] as String,
                  reasonTextAr: note['reason_text_ar'] as String,
                  reasonTextEn: note['reason_text_en'] as String,
                  sourceQuery: Value(note['source_query'] as String?),
                  updatedAt: now,
                ),
              );
        } else {
          await (db.update(
            db.trainingMediaCurationNotes,
          )..where((row) => row.id.equals(existing.id))).write(
            TrainingMediaCurationNotesCompanion(
              reasonCode: Value(note['reason_code'] as String),
              reasonTextAr: Value(note['reason_text_ar'] as String),
              reasonTextEn: Value(note['reason_text_en'] as String),
              sourceQuery: Value(note['source_query'] as String?),
              updatedAt: Value(now),
            ),
          );
        }
      }
    });

    final integrity = await db.customSelect('PRAGMA integrity_check').get();
    final foreignKeys = await db.customSelect('PRAGMA foreign_key_check').get();
    final counts = await db.customSelect('''
      SELECT
        (SELECT COUNT(*) FROM training_muscles) AS muscles,
        (SELECT COUNT(*) FROM training_exercises) AS exercises,
        (SELECT COUNT(*) FROM training_foods) AS foods,
        (SELECT COUNT(*) FROM training_media_files) AS images,
        (SELECT COUNT(*) FROM training_muscle_media) AS muscle_links,
        (SELECT COUNT(*) FROM training_exercise_media) AS exercise_links,
        (SELECT COUNT(*) FROM training_food_media) AS food_links,
        (SELECT COUNT(*) FROM training_media_provenance) AS provenance,
        (SELECT COUNT(*) FROM training_media_curation_notes) AS curation_notes,
        (SELECT COUNT(*) FROM sync_outbox) AS outbox
      ''').getSingle();
    stdout.writeln(
      jsonEncode({
        'imported_files': importedFiles,
        'reused_files': existingFiles,
        'catalogs': {
          'muscles': counts.read<int>('muscles'),
          'exercises': counts.read<int>('exercises'),
          'foods': counts.read<int>('foods'),
        },
        'images': counts.read<int>('images'),
        'links': {
          'muscles': counts.read<int>('muscle_links'),
          'exercises': counts.read<int>('exercise_links'),
          'foods': counts.read<int>('food_links'),
        },
        'provenance': counts.read<int>('provenance'),
        'curation_notes': counts.read<int>('curation_notes'),
        'integrity': integrity.single.read<String>('integrity_check'),
        'foreign_key_errors': foreignKeys.length,
        'outbox': counts.read<int>('outbox'),
      }),
    );
  } catch (_) {
    for (final path in newlyWrittenPaths) {
      try {
        await storage.delete(path);
      } on Object {
        // The next library integrity pass reports orphaned file paths.
      }
    }
    rethrow;
  } finally {
    await db.close();
  }
}

Future<TrainingMediaFile> _insertFile({
  required AppDatabase db,
  required TrainingImageStorage storage,
  required PreparedTrainingImage prepared,
  required String nameAr,
  required String? nameEn,
  required Map<String, dynamic> attribution,
  required String actorId,
  required DateTime at,
  required Uuid uuid,
  required void Function(String path) onNewPath,
}) async {
  final stored = await storage.save(prepared);
  if (stored.createdNewFile) onNewPath(stored.path);
  final id = uuid.v4();
  await db
      .into(db.trainingMediaFiles)
      .insert(
        TrainingMediaFilesCompanion.insert(
          id: id,
          sha256: stored.sha256,
          path: stored.path,
          nameAr: nameAr,
          nameEn: Value(nameEn),
          width: stored.width,
          height: stored.height,
          sizeBytes: stored.bytes.length,
          createdBy: actorId,
          createdAt: at,
        ),
      );
  await db
      .into(db.trainingMediaProvenance)
      .insert(
        TrainingMediaProvenanceCompanion.insert(
          mediaFileId: id,
          sourceName: attribution['source_name'] as String,
          sourceUrl: Value(attribution['source_url'] as String?),
          licenseName: attribution['license_name'] as String,
          licenseUrl: Value(attribution['license_url'] as String?),
          attributionText: Value(attribution['attribution_text'] as String?),
          credit: Value(attribution['credit'] as String?),
          importedAt: at,
        ),
      );
  await db
      .into(db.auditLogs)
      .insert(
        AuditLogsCompanion.insert(
          id: uuid.v4(),
          actorId: actorId,
          action: 'training_media_import',
          entityType: 'training_media_file',
          entityId: id,
          priorStateJson: const Value.absent(),
          nextStateJson: jsonEncode({
            'name_ar': nameAr,
            'name_en': nameEn,
            'sha256': stored.sha256,
            'license': attribution['license_name'],
          }),
          at: at,
        ),
      );
  return (await (db.select(
    db.trainingMediaFiles,
  )..where((row) => row.id.equals(id))).getSingle());
}

Future<void> _insertLinks(
  AppDatabase db,
  String kind,
  String ownerId,
  List<({String mediaId, String role, int position})> links,
  Uuid uuid,
) async {
  for (final link in links) {
    switch (kind) {
      case 'muscles':
        await db
            .into(db.trainingMuscleMedia)
            .insert(
              TrainingMuscleMediaCompanion.insert(
                id: uuid.v4(),
                muscleId: ownerId,
                mediaFileId: link.mediaId,
                role: link.role,
                position: Value(link.position),
              ),
            );
      case 'exercises':
        await db
            .into(db.trainingExerciseMedia)
            .insert(
              TrainingExerciseMediaCompanion.insert(
                id: uuid.v4(),
                exerciseId: ownerId,
                mediaFileId: link.mediaId,
                role: link.role,
                position: Value(link.position),
              ),
            );
      case 'foods':
        await db
            .into(db.trainingFoodMedia)
            .insert(
              TrainingFoodMediaCompanion.insert(
                id: uuid.v4(),
                foodId: ownerId,
                mediaFileId: link.mediaId,
                role: link.role,
                position: Value(link.position),
              ),
            );
      default:
        throw ArgumentError('Unknown catalog kind: $kind');
    }
  }
}

Map<String, String> _arguments(List<String> args) {
  final values = <String, String>{};
  for (final arg in args) {
    if (!arg.startsWith('--') || !arg.contains('=')) continue;
    final split = arg.substring(2).split('=');
    values[split.first] = split.skip(1).join('=');
  }
  return values;
}

Map<String, dynamic> _asMap(Map value) =>
    value.map((key, dynamic val) => MapEntry(key.toString(), val));
