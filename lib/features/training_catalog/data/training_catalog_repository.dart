import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../data/local/app_database.dart';
import '../../../security/app_permission_catalog.dart';
import '../domain/training_catalog_models.dart';
import 'training_media_repository.dart';

/// Local-first CRUD for the training and nutrition reference library.
/// Mutations enforce the authenticated principal below the UI and commit an
/// audit event in the same SQLite transaction. Cloud outbox writes are omitted
/// until canonical cloud operations for these entities exist.
class TrainingCatalogRepository {
  TrainingCatalogRepository(this.db, {required this.actorId, Uuid? uuid})
    : _uuid = uuid ?? const Uuid();

  final AppDatabase db;
  final String actorId;
  final Uuid _uuid;

  Future<void> _require(String code) =>
      PermissionAuthorizationService(db).require(actorId, code);

  Future<List<TrainingMuscle>> listMuscles({
    String query = '',
    String status = 'all',
  }) async {
    await _require(AppPermissionCatalog.musclesView);
    final rows =
        await (db.select(db.trainingMuscles)..orderBy([
              (row) => OrderingTerm.asc(row.nameAr),
              (row) => OrderingTerm.asc(row.id),
            ]))
            .get();
    return rows
        .where(
          (row) =>
              _matches(query, [row.nameAr, row.nameEn, row.bodyPart]) &&
              _statusMatches(status, row.isActive, row.archivedAt != null),
        )
        .toList(growable: false);
  }

  Future<List<TrainingMuscle>> listActiveMusclesForSelection() async {
    await _require(AppPermissionCatalog.exercisesView);
    return (db.select(db.trainingMuscles)
          ..where((row) => row.isActive.equals(true) & row.archivedAt.isNull())
          ..orderBy([(row) => OrderingTerm.asc(row.nameAr)]))
        .get();
  }

  Future<List<TrainingFood>> listFoods({
    String query = '',
    String status = 'all',
  }) async {
    await _require(AppPermissionCatalog.foodsView);
    final rows =
        await (db.select(db.trainingFoods)..orderBy([
              (row) => OrderingTerm.asc(row.nameAr),
              (row) => OrderingTerm.asc(row.id),
            ]))
            .get();
    return rows
        .where(
          (row) =>
              _matches(query, [row.nameAr, row.nameEn, row.category]) &&
              _statusMatches(status, row.isActive, row.archivedAt != null),
        )
        .toList(growable: false);
  }

  /// Bounded SQL search used by the global command palette. Unlike the
  /// management-list helper, this does not load the entire food table before
  /// filtering it in memory.
  Future<List<TrainingFood>> searchFoods(String query, {int limit = 10}) async {
    await _require(AppPermissionCatalog.foodsView);
    final term = query.trim();
    if (term.length < 2) return const [];
    final safeLimit = limit.clamp(1, 50);
    return (db.select(db.trainingFoods)
          ..where(
            (row) =>
                row.nameAr.contains(term) |
                row.nameEn.contains(term) |
                row.category.contains(term),
          )
          ..orderBy([
            (row) => OrderingTerm.asc(row.nameAr),
            (row) => OrderingTerm.asc(row.id),
          ])
          ..limit(safeLimit))
        .get();
  }

  Future<TrainingFood?> getFoodForNavigation(String id) async {
    await _require(AppPermissionCatalog.foodsView);
    return (db.select(
      db.trainingFoods,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<List<TrainingExercise>> listExercises({
    String query = '',
    String status = 'all',
  }) async {
    await _require(AppPermissionCatalog.exercisesView);
    final rows =
        await (db.select(db.trainingExercises)..orderBy([
              (row) => OrderingTerm.asc(row.nameAr),
              (row) => OrderingTerm.asc(row.id),
            ]))
            .get();
    return rows
        .where(
          (row) =>
              _matches(query, [
                row.nameAr,
                row.nameEn,
                row.category,
                row.equipment,
              ]) &&
              _statusMatches(status, row.isActive, row.archivedAt != null),
        )
        .toList(growable: false);
  }

  /// Bounded SQL search for the global command palette.
  Future<List<TrainingExercise>> searchExercises(
    String query, {
    int limit = 10,
  }) async {
    await _require(AppPermissionCatalog.exercisesView);
    final term = query.trim();
    if (term.length < 2) return const [];
    final safeLimit = limit.clamp(1, 50);
    return (db.select(db.trainingExercises)
          ..where(
            (row) =>
                row.nameAr.contains(term) |
                row.nameEn.contains(term) |
                row.category.contains(term) |
                row.equipment.contains(term),
          )
          ..orderBy([
            (row) => OrderingTerm.asc(row.nameAr),
            (row) => OrderingTerm.asc(row.id),
          ])
          ..limit(safeLimit))
        .get();
  }

  Future<TrainingExercise?> getExerciseForNavigation(String id) async {
    await _require(AppPermissionCatalog.exercisesView);
    return (db.select(
      db.trainingExercises,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  bool _matches(String query, List<String?> values) {
    final term = query.trim().toLowerCase();
    if (term.isEmpty) return true;
    return values.whereType<String>().any(
      (value) => value.toLowerCase().contains(term),
    );
  }

  bool _statusMatches(String status, bool active, bool archived) =>
      switch (status) {
        'active' => active && !archived,
        'inactive' => !active && !archived,
        'archived' => archived,
        _ => true,
      };

  Future<String> createMuscle(TrainingMuscleInput input) async {
    await _require(AppPermissionCatalog.musclesCreate);
    final id = _uuid.v4();
    final at = DateTime.now().toUtc();
    final name = requiredCatalogName(input.nameAr);
    TrainingMediaRepository.validateSelection(
      TrainingCatalogKind.muscles,
      input.media,
      requirePrimary: true,
    );
    await db.transaction(() async {
      await db
          .into(db.trainingMuscles)
          .insert(
            TrainingMusclesCompanion.insert(
              id: id,
              nameAr: name,
              nameEn: Value(cleanOptional(input.nameEn)),
              bodyPart: Value(cleanOptional(input.bodyPart)),
              descriptionAr: Value(cleanOptional(input.descriptionAr)),
              icon: Value(cleanOptional(input.icon)),
              createdAt: at,
              updatedAt: at,
            ),
          );
      await TrainingMediaRepository.syncLinks(
        db: db,
        uuid: _uuid,
        kind: TrainingCatalogKind.muscles,
        ownerId: id,
        media: input.media,
      );
      await _audit('create', 'training_muscle', id, {
        'name_ar': name,
        'name_en': cleanOptional(input.nameEn),
        'media': _mediaJson(input.media),
      }, at);
    });
    return id;
  }

  Future<void> updateMuscle({
    required String id,
    required TrainingMuscleInput input,
  }) async {
    await _require(AppPermissionCatalog.musclesEdit);
    final name = requiredCatalogName(input.nameAr);
    final at = DateTime.now().toUtc();
    await db.transaction(() async {
      final current = await (db.select(
        db.trainingMuscles,
      )..where((row) => row.id.equals(id))).getSingleOrNull();
      if (current == null) throw StateError('Muscle record was not found.');
      final linked = await (db.select(
        db.trainingMuscleMedia,
      )..where((row) => row.muscleId.equals(id))).get();
      TrainingMediaRepository.validateSelection(
        TrainingCatalogKind.muscles,
        input.media,
        requirePrimary: linked.isNotEmpty || input.media.isNotEmpty,
      );
      await (db.update(
        db.trainingMuscles,
      )..where((row) => row.id.equals(id))).write(
        TrainingMusclesCompanion(
          nameAr: Value(name),
          nameEn: Value(cleanOptional(input.nameEn)),
          bodyPart: Value(cleanOptional(input.bodyPart)),
          descriptionAr: Value(cleanOptional(input.descriptionAr)),
          icon: Value(cleanOptional(input.icon)),
          updatedAt: Value(at),
        ),
      );
      await TrainingMediaRepository.syncLinks(
        db: db,
        uuid: _uuid,
        kind: TrainingCatalogKind.muscles,
        ownerId: id,
        media: input.media,
      );
      await _audit(
        'update',
        'training_muscle',
        id,
        {
          'name_ar': name,
          'name_en': cleanOptional(input.nameEn),
          'media': _mediaJson(input.media),
        },
        at,
        prior: {'name_ar': current.nameAr, 'name_en': current.nameEn},
      );
    });
  }

  /// Deletes an unused muscle group; a referenced group is archived so its
  /// existing exercise links remain valid.
  Future<bool> deleteMuscle(String id) async {
    await _require(AppPermissionCatalog.musclesDelete);
    final at = DateTime.now().toUtc();
    var archived = false;
    await db.transaction(() async {
      final current = await (db.select(
        db.trainingMuscles,
      )..where((row) => row.id.equals(id))).getSingleOrNull();
      if (current == null) throw StateError('Muscle record was not found.');
      final countExpression = db.trainingExercises.id.count();
      final references =
          await (db.selectOnly(db.trainingExercises)
                ..addColumns([countExpression])
                ..where(db.trainingExercises.targetMuscleId.equals(id)))
              .map((row) => row.read(countExpression) ?? 0)
              .getSingle();
      archived = references > 0;
      if (archived) {
        await (db.update(
          db.trainingMuscles,
        )..where((row) => row.id.equals(id))).write(
          TrainingMusclesCompanion(
            isActive: const Value(false),
            archivedAt: Value(at),
            updatedAt: Value(at),
          ),
        );
      } else {
        await (db.delete(
          db.trainingMuscles,
        )..where((row) => row.id.equals(id))).go();
      }
      await _audit(archived ? 'archive' : 'delete', 'training_muscle', id, {
        'name_ar': current.nameAr,
        'archived': archived,
        'exercise_references': references,
      }, at);
    });
    return archived;
  }

  Future<void> setMuscleActive(String id, bool active) async {
    await _require(AppPermissionCatalog.musclesEdit);
    final at = DateTime.now().toUtc();
    await db.transaction(() async {
      final changed =
          await (db.update(
            db.trainingMuscles,
          )..where((row) => row.id.equals(id))).write(
            TrainingMusclesCompanion(
              isActive: Value(active),
              archivedAt: const Value(null),
              updatedAt: Value(at),
            ),
          );
      if (changed == 0) throw StateError('Muscle record was not found.');
      await _audit(active ? 'activate' : 'deactivate', 'training_muscle', id, {
        'is_active': active,
      }, at);
    });
  }

  Future<String> createFood(TrainingFoodInput input) async {
    await _require(AppPermissionCatalog.foodsCreate);
    _validateFood(input);
    TrainingMediaRepository.validateSelection(
      TrainingCatalogKind.foods,
      input.media,
      requirePrimary: true,
    );
    final id = _uuid.v4();
    final at = DateTime.now().toUtc();
    await db.transaction(() async {
      await db.into(db.trainingFoods).insert(_foodCompanion(id, input, at));
      await TrainingMediaRepository.syncLinks(
        db: db,
        uuid: _uuid,
        kind: TrainingCatalogKind.foods,
        ownerId: id,
        media: input.media,
      );
      await _audit('create', 'training_food', id, _foodJson(input), at);
    });
    return id;
  }

  Future<void> updateFood({
    required String id,
    required TrainingFoodInput input,
  }) async {
    await _require(AppPermissionCatalog.foodsEdit);
    _validateFood(input);
    final at = DateTime.now().toUtc();
    await db.transaction(() async {
      final current = await (db.select(
        db.trainingFoods,
      )..where((row) => row.id.equals(id))).getSingleOrNull();
      if (current == null) throw StateError('Food record was not found.');
      final linked = await (db.select(
        db.trainingFoodMedia,
      )..where((row) => row.foodId.equals(id))).get();
      TrainingMediaRepository.validateSelection(
        TrainingCatalogKind.foods,
        input.media,
        requirePrimary: linked.isNotEmpty || input.media.isNotEmpty,
      );
      await (db.update(
        db.trainingFoods,
      )..where((row) => row.id.equals(id))).write(
        TrainingFoodsCompanion(
          nameAr: Value(requiredCatalogName(input.nameAr)),
          nameEn: Value(cleanOptional(input.nameEn)),
          category: Value(cleanOptional(input.category)),
          servingSize: Value(input.servingSize),
          servingUnit: Value(cleanOptional(input.servingUnit)),
          calories: Value(input.calories),
          protein: Value(input.protein),
          carbs: Value(input.carbs),
          fat: Value(input.fat),
          fiber: Value(input.fiber),
          sugar: Value(input.sugar),
          sodium: Value(input.sodium),
          updatedAt: Value(at),
        ),
      );
      await TrainingMediaRepository.syncLinks(
        db: db,
        uuid: _uuid,
        kind: TrainingCatalogKind.foods,
        ownerId: id,
        media: input.media,
      );
      await _audit(
        'update',
        'training_food',
        id,
        _foodJson(input),
        at,
        prior: {'name_ar': current.nameAr, 'category': current.category},
      );
    });
  }

  Future<void> deleteFood(String id) async {
    await _require(AppPermissionCatalog.foodsDelete);
    final at = DateTime.now().toUtc();
    await db.transaction(() async {
      final current = await (db.select(
        db.trainingFoods,
      )..where((row) => row.id.equals(id))).getSingleOrNull();
      if (current == null) throw StateError('Food record was not found.');
      await (db.delete(
        db.trainingFoods,
      )..where((row) => row.id.equals(id))).go();
      await _audit('delete', 'training_food', id, {
        'name_ar': current.nameAr,
      }, at);
    });
  }

  Future<void> setFoodActive(String id, bool active) async {
    await _require(AppPermissionCatalog.foodsEdit);
    final at = DateTime.now().toUtc();
    await db.transaction(() async {
      final changed =
          await (db.update(
            db.trainingFoods,
          )..where((row) => row.id.equals(id))).write(
            TrainingFoodsCompanion(
              isActive: Value(active),
              archivedAt: const Value(null),
              updatedAt: Value(at),
            ),
          );
      if (changed == 0) throw StateError('Food record was not found.');
      await _audit(active ? 'activate' : 'deactivate', 'training_food', id, {
        'is_active': active,
      }, at);
    });
  }

  void _validateFood(TrainingFoodInput input) {
    requiredCatalogName(input.nameAr);
    if (input.servingSize != null &&
        (!input.servingSize!.isFinite || input.servingSize! <= 0)) {
      throw ArgumentError('Serving size must be greater than zero.');
    }
    for (final entry in <(String, double?)>[
      ('calories', input.calories),
      ('protein', input.protein),
      ('carbohydrates', input.carbs),
      ('fat', input.fat),
      ('fiber', input.fiber),
      ('sugar', input.sugar),
      ('sodium', input.sodium),
    ]) {
      validatedNutritionValue(entry.$1, entry.$2);
    }
  }

  TrainingFoodsCompanion _foodCompanion(
    String id,
    TrainingFoodInput input,
    DateTime at,
  ) => TrainingFoodsCompanion.insert(
    id: id,
    nameAr: requiredCatalogName(input.nameAr),
    nameEn: Value(cleanOptional(input.nameEn)),
    category: Value(cleanOptional(input.category)),
    servingSize: Value(input.servingSize),
    servingUnit: Value(cleanOptional(input.servingUnit)),
    calories: Value(input.calories),
    protein: Value(input.protein),
    carbs: Value(input.carbs),
    fat: Value(input.fat),
    fiber: Value(input.fiber),
    sugar: Value(input.sugar),
    sodium: Value(input.sodium),
    createdAt: at,
    updatedAt: at,
  );

  Map<String, Object?> _foodJson(TrainingFoodInput input) => {
    'name_ar': input.nameAr.trim(),
    'name_en': cleanOptional(input.nameEn),
    'category': cleanOptional(input.category),
    'serving_size': input.servingSize,
    'serving_unit': cleanOptional(input.servingUnit),
    'calories': input.calories,
    'protein': input.protein,
    'carbs': input.carbs,
    'fat': input.fat,
    'fiber': input.fiber,
    'sugar': input.sugar,
    'sodium': input.sodium,
    'media': _mediaJson(input.media),
  };

  Future<String> createExercise(TrainingExerciseInput input) async {
    await _require(AppPermissionCatalog.exercisesCreate);
    _validateExercise(input);
    TrainingMediaRepository.validateSelection(
      TrainingCatalogKind.exercises,
      input.media,
      requirePrimary: true,
    );
    final id = _uuid.v4();
    final at = DateTime.now().toUtc();
    await db.transaction(() async {
      await _validateTargetMuscle(input.targetMuscleId);
      await db
          .into(db.trainingExercises)
          .insert(_exerciseCompanion(id, input, at));
      await TrainingMediaRepository.syncLinks(
        db: db,
        uuid: _uuid,
        kind: TrainingCatalogKind.exercises,
        ownerId: id,
        media: input.media,
      );
      await _audit('create', 'training_exercise', id, _exerciseJson(input), at);
    });
    return id;
  }

  Future<void> updateExercise({
    required String id,
    required TrainingExerciseInput input,
  }) async {
    await _require(AppPermissionCatalog.exercisesEdit);
    _validateExercise(input);
    final at = DateTime.now().toUtc();
    await db.transaction(() async {
      final current = await (db.select(
        db.trainingExercises,
      )..where((row) => row.id.equals(id))).getSingleOrNull();
      if (current == null) throw StateError('Exercise record was not found.');
      final linked = await (db.select(
        db.trainingExerciseMedia,
      )..where((row) => row.exerciseId.equals(id))).get();
      TrainingMediaRepository.validateSelection(
        TrainingCatalogKind.exercises,
        input.media,
        requirePrimary: linked.isNotEmpty || input.media.isNotEmpty,
      );
      await _validateTargetMuscle(input.targetMuscleId);
      final next = _exerciseCompanion(id, input, at);
      await (db.update(
        db.trainingExercises,
      )..where((row) => row.id.equals(id))).write(
        next.copyWith(
          id: Value(id),
          sourceId: Value(current.sourceId),
          createdAt: Value(current.createdAt),
          isActive: Value(current.isActive),
          archivedAt: Value(current.archivedAt),
        ),
      );
      await TrainingMediaRepository.syncLinks(
        db: db,
        uuid: _uuid,
        kind: TrainingCatalogKind.exercises,
        ownerId: id,
        media: input.media,
      );
      await _audit(
        'update',
        'training_exercise',
        id,
        _exerciseJson(input),
        at,
        prior: {'name_ar': current.nameAr, 'category': current.category},
      );
    });
  }

  Future<void> deleteExercise(String id) async {
    await _require(AppPermissionCatalog.exercisesDelete);
    final at = DateTime.now().toUtc();
    await db.transaction(() async {
      final current = await (db.select(
        db.trainingExercises,
      )..where((row) => row.id.equals(id))).getSingleOrNull();
      if (current == null) throw StateError('Exercise record was not found.');
      await (db.delete(
        db.trainingExercises,
      )..where((row) => row.id.equals(id))).go();
      await _audit('delete', 'training_exercise', id, {
        'name_ar': current.nameAr,
      }, at);
    });
  }

  Future<void> setExerciseActive(String id, bool active) async {
    await _require(AppPermissionCatalog.exercisesEdit);
    final at = DateTime.now().toUtc();
    await db.transaction(() async {
      final changed =
          await (db.update(
            db.trainingExercises,
          )..where((row) => row.id.equals(id))).write(
            TrainingExercisesCompanion(
              isActive: Value(active),
              archivedAt: const Value(null),
              updatedAt: Value(at),
            ),
          );
      if (changed == 0) throw StateError('Exercise record was not found.');
      await _audit(
        active ? 'activate' : 'deactivate',
        'training_exercise',
        id,
        {'is_active': active},
        at,
      );
    });
  }

  void _validateExercise(TrainingExerciseInput input) {
    requiredCatalogName(input.nameAr);
    if (input.restSeconds != null && input.restSeconds! < 0) {
      throw ArgumentError('Rest time cannot be negative.');
    }
    final rawUrl = input.videoUrl?.trim();
    if (rawUrl != null && rawUrl.isNotEmpty) {
      final uri = Uri.tryParse(rawUrl);
      if (uri == null ||
          (uri.scheme != 'https' && uri.scheme != 'http') ||
          uri.host.isEmpty) {
        throw ArgumentError('Video URL must be a valid HTTP or HTTPS address.');
      }
    }
  }

  Future<void> _validateTargetMuscle(String? id) async {
    if (id == null) return;
    final muscle =
        await (db.select(db.trainingMuscles)..where(
              (row) =>
                  row.id.equals(id) &
                  row.isActive.equals(true) &
                  row.archivedAt.isNull(),
            ))
            .getSingleOrNull();
    if (muscle == null) {
      throw StateError('Selected muscle group is unavailable.');
    }
  }

  TrainingExercisesCompanion _exerciseCompanion(
    String id,
    TrainingExerciseInput input,
    DateTime at,
  ) => TrainingExercisesCompanion.insert(
    id: id,
    nameAr: requiredCatalogName(input.nameAr),
    nameEn: Value(cleanOptional(input.nameEn)),
    descriptionAr: Value(cleanOptional(input.descriptionAr)),
    descriptionEn: Value(cleanOptional(input.descriptionEn)),
    category: Value(cleanOptional(input.category)),
    difficulty: Value(cleanOptional(input.difficulty)),
    equipment: Value(cleanOptional(input.equipment)),
    movementPattern: Value(cleanOptional(input.movementPattern)),
    targetMuscleId: Value(input.targetMuscleId),
    secondaryMusclesJson: Value(cleanOptional(input.secondaryMusclesJson)),
    instructionsArJson: Value(cleanOptional(input.instructionsArJson)),
    instructionsEnJson: Value(cleanOptional(input.instructionsEnJson)),
    tipsArJson: Value(cleanOptional(input.tipsArJson)),
    tipsEnJson: Value(cleanOptional(input.tipsEnJson)),
    commonMistakesArJson: Value(cleanOptional(input.commonMistakesArJson)),
    commonMistakesEnJson: Value(cleanOptional(input.commonMistakesEnJson)),
    setsRange: Value(cleanOptional(input.setsRange)),
    repsRange: Value(cleanOptional(input.repsRange)),
    restSeconds: Value(input.restSeconds),
    tempo: Value(cleanOptional(input.tempo)),
    videoUrl: Value(cleanOptional(input.videoUrl)),
    icon: Value(cleanOptional(input.icon)),
    isHighImpact: Value(input.isHighImpact),
    createdAt: at,
    updatedAt: at,
  );

  Map<String, Object?> _exerciseJson(TrainingExerciseInput input) => {
    'name_ar': input.nameAr.trim(),
    'name_en': cleanOptional(input.nameEn),
    'description_ar': cleanOptional(input.descriptionAr),
    'description_en': cleanOptional(input.descriptionEn),
    'category': cleanOptional(input.category),
    'difficulty': cleanOptional(input.difficulty),
    'equipment': cleanOptional(input.equipment),
    'movement_pattern': cleanOptional(input.movementPattern),
    'target_muscle_id': input.targetMuscleId,
    'secondary_muscles_json': cleanOptional(input.secondaryMusclesJson),
    'instructions_ar_json': cleanOptional(input.instructionsArJson),
    'instructions_en_json': cleanOptional(input.instructionsEnJson),
    'tips_ar_json': cleanOptional(input.tipsArJson),
    'tips_en_json': cleanOptional(input.tipsEnJson),
    'common_mistakes_ar_json': cleanOptional(input.commonMistakesArJson),
    'common_mistakes_en_json': cleanOptional(input.commonMistakesEnJson),
    'sets_range': cleanOptional(input.setsRange),
    'reps_range': cleanOptional(input.repsRange),
    'rest_seconds': input.restSeconds,
    'tempo': cleanOptional(input.tempo),
    'video_url': cleanOptional(input.videoUrl),
    'icon': cleanOptional(input.icon),
    'is_high_impact': input.isHighImpact,
    'media': _mediaJson(input.media),
  };

  List<Map<String, Object?>> _mediaJson(List<TrainingMediaSelection> media) => [
    for (final item in media)
      {
        'media_file_id': item.mediaFileId,
        'role': item.role,
        'position': item.position,
      },
  ];

  Future<void> _audit(
    String action,
    String entityType,
    String entityId,
    Map<String, Object?> next,
    DateTime at, {
    Map<String, Object?>? prior,
  }) => db
      .into(db.auditLogs)
      .insert(
        AuditLogsCompanion.insert(
          id: _uuid.v4(),
          branchId: const Value(null),
          actorId: actorId,
          action: action,
          entityType: entityType,
          entityId: entityId,
          priorStateJson: Value(prior == null ? null : jsonEncode(prior)),
          nextStateJson: jsonEncode(next),
          at: at,
        ),
      );
}
