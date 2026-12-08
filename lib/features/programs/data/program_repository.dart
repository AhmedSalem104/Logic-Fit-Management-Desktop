import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../data/local/app_database.dart';
import '../../../features/branches/domain/branch_authorization_service.dart';
import '../../../security/app_permission_catalog.dart';
import '../domain/nutrition_calculator.dart';
import '../domain/program_models.dart';

class ProgramMemberChoice {
  const ProgramMemberChoice({
    required this.member,
    this.photoPath,
    this.subscriptionName,
    this.subscriptionEnd,
  });

  final Member member;
  final String? photoPath;
  final String? subscriptionName;
  final String? subscriptionEnd;
}

class WorkoutProgramRecord {
  const WorkoutProgramRecord({
    required this.plan,
    required this.person,
    required this.version,
    required this.draft,
  });

  final WorkoutPlan plan;
  final ProgramPeopleData person;
  final WorkoutPlanVersion version;
  final WorkoutPlanDraft draft;
}

class NutritionProgramRecord {
  const NutritionProgramRecord({
    required this.plan,
    required this.person,
    required this.version,
    required this.draftJson,
  });

  final NutritionPlan plan;
  final ProgramPeopleData person;
  final NutritionPlanVersion version;
  final Map<String, dynamic> draftJson;
}

class ProgramTemplateRecord {
  const ProgramTemplateRecord(this.row, this.payload);
  final ProgramTemplate row;
  final Map<String, dynamic> payload;
}

/// Local-only, branch-scoped plans. Every saved edit adds an immutable version
/// and an audit record in the same transaction; this feature does not emit
/// unsupported Supabase outbox operations.
class ProgramRepository {
  ProgramRepository(
    this.db, {
    required this.actorId,
    required this.branchId,
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  final AppDatabase db;
  final String actorId;
  final String branchId;
  final Uuid _uuid;

  static const workoutView = 'route.workoutPlans.view';
  static const workoutCreate = 'workoutPlans.create';
  static const workoutEdit = 'workoutPlans.edit';
  static const workoutArchive = 'workoutPlans.archive';
  static const workoutDelete = 'workoutPlans.delete';
  static const workoutPrint = 'workoutPlans.print';
  static const nutritionView = 'route.nutritionPlans.view';
  static const nutritionCreate = 'nutritionPlans.create';
  static const nutritionEdit = 'nutritionPlans.edit';
  static const nutritionArchive = 'nutritionPlans.archive';
  static const nutritionDelete = 'nutritionPlans.delete';
  static const nutritionPrint = 'nutritionPlans.print';

  Future<String> branchName() async {
    await BranchAuthorizationService(
      db,
    ).requireAccess(userId: actorId, branchId: branchId, write: false);
    final branch = await (db.select(
      db.branches,
    )..where((row) => row.id.equals(branchId))).getSingleOrNull();
    if (branch == null) {
      throw StateError('The active branch is unavailable.');
    }
    return branch.name;
  }

  Future<void> _require(String code, {bool write = false}) async {
    await PermissionAuthorizationService(db).require(actorId, code);
    await BranchAuthorizationService(
      db,
    ).requireAccess(userId: actorId, branchId: branchId, write: write);
  }

  Future<List<ProgramMemberChoice>> searchMembers(String query) async {
    await _require(AppPermissionCatalog.membersView);
    final clean = query.trim();
    final membersQuery = db.select(db.members)
      ..orderBy([(row) => OrderingTerm.asc(row.name)])
      ..limit(40);
    if (clean.isNotEmpty) {
      membersQuery.where(
        (row) =>
            row.branchId.equals(branchId) &
            row.archivedAt.isNull() &
            (row.name.contains(clean) |
                row.phone.contains(clean) |
                row.memberCode.contains(clean)),
      );
    } else {
      membersQuery.where(
        (row) => row.branchId.equals(branchId) & row.archivedAt.isNull(),
      );
    }
    final rows = await membersQuery.get();
    final result = <ProgramMemberChoice>[];
    for (final member in rows) {
      final photo = await (db.select(
        db.memberPhotos,
      )..where((row) => row.memberId.equals(member.id))).getSingleOrNull();
      final subscriptions =
          await (db.select(db.subscriptions)
                ..where((row) => row.memberId.equals(member.id))
                ..orderBy([
                  (row) => OrderingTerm.desc(row.startDate),
                  (row) => OrderingTerm.desc(row.createdAt),
                ])
                ..limit(1))
              .get();
      final current = subscriptions.firstOrNull;
      result.add(
        ProgramMemberChoice(
          member: member,
          photoPath: photo?.path,
          subscriptionName: current?.planNameSnapshot,
          subscriptionEnd: current == null
              ? null
              : '${current.endDateInclusive.year.toString().padLeft(4, '0')}-${current.endDateInclusive.month.toString().padLeft(2, '0')}-${current.endDateInclusive.day.toString().padLeft(2, '0')}',
        ),
      );
    }
    return result;
  }

  Future<String> linkMember({required String memberId}) async {
    await _require(AppPermissionCatalog.membersView, write: true);
    final member =
        await (db.select(db.members)..where(
              (row) =>
                  row.id.equals(memberId) &
                  row.branchId.equals(branchId) &
                  row.archivedAt.isNull(),
            ))
            .getSingleOrNull();
    if (member == null) throw StateError('Member not found in this branch.');
    final existing = await (db.select(
      db.programPeople,
    )..where((row) => row.memberId.equals(memberId))).getSingleOrNull();
    if (existing != null) {
      if (existing.branchId != branchId) {
        throw StateError(
          'The linked member profile belongs to another branch and cannot be moved implicitly.',
        );
      }
      final now = DateTime.now().toUtc();
      await db.transaction(() async {
        await (db.update(
          db.programPeople,
        )..where((r) => r.id.equals(existing.id))).write(
          ProgramPeopleCompanion(
            displayName: Value(member.name),
            phone: Value(member.phone),
            updatedAt: Value(now),
          ),
        );
        await _audit(
          action: 'program_person.link_member',
          entityType: 'program_person',
          entityId: existing.id,
          prior: jsonEncode({'memberId': existing.memberId}),
          next: {'memberId': member.id, 'name': member.name},
          at: now,
        );
      });
      return existing.id;
    }
    final id = _uuid.v4();
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await db
          .into(db.programPeople)
          .insert(
            ProgramPeopleCompanion.insert(
              id: id,
              branchId: branchId,
              memberId: Value(member.id),
              displayName: member.name,
              phone: Value(member.phone),
              createdBy: actorId,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _audit(
        action: 'program_person.link_member',
        entityType: 'program_person',
        entityId: id,
        next: {'memberId': member.id, 'name': member.name},
        at: now,
      );
    });
    return id;
  }

  Future<String> createExternalPerson({
    required ProgramKind kind,
    required String displayName,
    String? phone,
    BiologicalSex? gender,
    DateTime? birthDate,
    String? notes,
  }) async {
    await _require(kind == ProgramKind.workout ? workoutView : nutritionView);
    await _require(
      kind == ProgramKind.workout ? workoutCreate : nutritionCreate,
      write: true,
    );
    await BranchAuthorizationService(
      db,
    ).requireAccess(userId: actorId, branchId: branchId, write: true);
    final name = displayName.trim();
    if (name.isEmpty || name.length > 180) {
      throw ArgumentError(
        'A person name between 1 and 180 characters is required.',
      );
    }
    final id = _uuid.v4();
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await db
          .into(db.programPeople)
          .insert(
            ProgramPeopleCompanion.insert(
              id: id,
              branchId: branchId,
              displayName: name,
              phone: Value(_clean(phone)),
              gender: Value(gender?.name),
              birthDate: Value(birthDate == null ? null : _dateOnly(birthDate)),
              notes: Value(_clean(notes)),
              createdBy: actorId,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _audit(
        action: 'program_person.create_external',
        entityType: 'program_person',
        entityId: id,
        next: {'displayName': name, 'hasPhone': _clean(phone) != null},
        at: now,
      );
    });
    return id;
  }

  Future<ProgramPeopleData> getPerson(
    String id, {
    required ProgramKind kind,
  }) async {
    await _require(kind == ProgramKind.workout ? workoutView : nutritionView);
    final row =
        await (db.select(db.programPeople)
              ..where((r) => r.id.equals(id) & r.branchId.equals(branchId)))
            .getSingleOrNull();
    if (row == null) throw StateError('Program person not found.');
    if (row.memberId == null) return row;
    final linkedMember =
        await (db.select(db.members)..where(
              (m) =>
                  m.id.equals(row.memberId!) &
                  m.branchId.equals(branchId) &
                  m.archivedAt.isNull(),
            ))
            .getSingleOrNull();
    if (linkedMember == null) return row;
    return row.copyWith(
      displayName: linkedMember.name,
      phone: Value(linkedMember.phone),
    );
  }

  Future<String?> photoPathForPerson(String personId) async {
    await _require(AppPermissionCatalog.membersView);
    final person = await _personForBranch(personId);
    final memberId = person.memberId;
    if (memberId == null) return null;
    final photo = await (db.select(
      db.memberPhotos,
    )..where((row) => row.memberId.equals(memberId))).getSingleOrNull();
    return photo?.path;
  }

  Future<void> updatePersonDemographics({
    required String personId,
    required ProgramKind kind,
    BiologicalSex? gender,
    DateTime? birthDate,
    String? notes,
  }) async {
    final editPermission = kind == ProgramKind.workout
        ? workoutEdit
        : nutritionEdit;
    await _require(editPermission, write: true);
    final person = await _personForBranch(personId);
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await (db.update(
        db.programPeople,
      )..where((row) => row.id.equals(personId))).write(
        ProgramPeopleCompanion(
          gender: Value(gender?.name),
          birthDate: Value(birthDate == null ? null : _dateOnly(birthDate)),
          notes: Value(_clean(notes)),
          updatedAt: Value(now),
        ),
      );
      await _audit(
        action: 'program_person.demographics',
        entityType: 'program_person',
        entityId: personId,
        prior: jsonEncode({
          'gender': person.gender,
          'birthDate': person.birthDate,
        }),
        next: {
          'gender': gender?.name,
          'birthDate': birthDate == null ? null : _dateOnly(birthDate),
        },
        at: now,
      );
    });
  }

  Future<List<ProgramMeasurement>> listMeasurements(String personId) async {
    await _require(nutritionView);
    await _requirePerson(personId);
    return (db.select(db.programMeasurements)
          ..where((row) => row.personId.equals(personId))
          ..orderBy([(row) => OrderingTerm.desc(row.measuredAt)]))
        .get();
  }

  Future<void> addMeasurement({
    required String personId,
    required BodyMeasurementInput input,
  }) async {
    final authorization = PermissionAuthorizationService(db);
    final canEdit = await authorization.hasPermission(actorId, nutritionEdit);
    final canCreate = await authorization.hasPermission(
      actorId,
      nutritionCreate,
    );
    if (!canEdit && !canCreate) {
      throw StateError('You are not authorized to add program measurements.');
    }
    await BranchAuthorizationService(
      db,
    ).requireAccess(userId: actorId, branchId: branchId, write: true);
    await _requirePerson(personId);
    final validation = input.asNutritionInputs().validationError;
    if (validation != null) throw ArgumentError(validation);
    final id = _uuid.v4();
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await db
          .into(db.programMeasurements)
          .insert(
            ProgramMeasurementsCompanion.insert(
              id: id,
              personId: personId,
              measuredAt: input.measuredAt.toUtc(),
              weightGrams: (input.weightKg * 1000).round(),
              heightMillimeters: (input.heightCm * 10).round(),
              bodyFatBasisPoints: Value(
                input.bodyFatPercent == null
                    ? null
                    : (input.bodyFatPercent! * 100).round(),
              ),
              leanMassGrams: Value(
                input.leanMassKg == null
                    ? null
                    : (input.leanMassKg! * 1000).round(),
              ),
              source: Value(input.source),
              notes: Value(_clean(input.notes)),
              recordedBy: actorId,
            ),
          );
      await _audit(
        action: 'program.measurement.record',
        entityType: 'program_person',
        entityId: personId,
        next: {'measurementId': id, 'source': input.source},
        at: now,
      );
    });
  }

  Future<List<TrainingExercise>> listExercises({String query = ''}) async {
    await _require(AppPermissionCatalog.exercisesView);
    final clean = query.trim();
    final q = db.select(db.trainingExercises)
      ..where(
        (r) =>
            r.isActive.equals(true) &
            r.archivedAt.isNull() &
            (clean.isEmpty
                ? const Constant(true)
                : r.nameAr.contains(clean) | r.nameEn.contains(clean)),
      )
      ..orderBy([(r) => OrderingTerm.asc(r.nameAr)])
      ..limit(300);
    return q.get();
  }

  Future<List<TrainingMuscle>> listMuscles() async {
    await _require(AppPermissionCatalog.musclesView);
    return (db.select(db.trainingMuscles)
          ..where((r) => r.isActive.equals(true) & r.archivedAt.isNull())
          ..orderBy([(r) => OrderingTerm.asc(r.nameAr)]))
        .get();
  }

  Future<List<TrainingFood>> listFoods({String query = ''}) async {
    await _require(AppPermissionCatalog.foodsView);
    final clean = query.trim();
    final q = db.select(db.trainingFoods)
      ..where(
        (r) =>
            r.isActive.equals(true) &
            r.archivedAt.isNull() &
            (clean.isEmpty
                ? const Constant(true)
                : r.nameAr.contains(clean) | r.nameEn.contains(clean)),
      )
      ..orderBy([(r) => OrderingTerm.asc(r.nameAr)])
      ..limit(300);
    return q.get();
  }

  Future<String?> exerciseMediaPath(String exerciseId, String role) async {
    await _require(AppPermissionCatalog.exercisesView);
    final query =
        db.select(db.trainingExerciseMedia).join([
            innerJoin(
              db.trainingMediaFiles,
              db.trainingMediaFiles.id.equalsExp(
                db.trainingExerciseMedia.mediaFileId,
              ),
            ),
          ])
          ..where(
            db.trainingExerciseMedia.exerciseId.equals(exerciseId) &
                db.trainingExerciseMedia.role.equals(role),
          )
          ..orderBy([OrderingTerm.asc(db.trainingExerciseMedia.position)])
          ..limit(1);
    final row = await query.getSingleOrNull();
    return row?.readTable(db.trainingMediaFiles).path;
  }

  Future<String?> foodMediaPath(String foodId) async {
    await _require(AppPermissionCatalog.foodsView);
    final query =
        db.select(db.trainingFoodMedia).join([
            innerJoin(
              db.trainingMediaFiles,
              db.trainingMediaFiles.id.equalsExp(
                db.trainingFoodMedia.mediaFileId,
              ),
            ),
          ])
          ..where(db.trainingFoodMedia.foodId.equals(foodId))
          ..orderBy([OrderingTerm.asc(db.trainingFoodMedia.position)])
          ..limit(1);
    final row = await query.getSingleOrNull();
    return row?.readTable(db.trainingMediaFiles).path;
  }

  Future<List<WorkoutPlan>> listWorkoutPlans({
    String query = '',
    String status = 'all',
  }) async {
    await _require(workoutView);
    final clean = query.trim();
    final q = db.select(db.workoutPlans)
      ..where(
        (r) =>
            r.branchId.equals(branchId) &
            r.archivedAt.isNull() &
            (clean.isEmpty ? const Constant(true) : r.title.contains(clean)),
      )
      ..orderBy([(r) => OrderingTerm.desc(r.updatedAt)])
      ..limit(300);
    final rows = await q.get();
    return rows
        .where((row) {
          final matchesStatus = status == 'all' || row.status == status;
          return matchesStatus;
        })
        .toList(growable: false);
  }

  Future<WorkoutProgramRecord> loadWorkoutPlan(String planId) async {
    await _require(workoutView);
    final plan =
        await (db.select(db.workoutPlans)
              ..where((r) => r.id.equals(planId) & r.branchId.equals(branchId)))
            .getSingleOrNull();
    if (plan == null || plan.archivedAt != null) {
      throw StateError('Workout plan not found.');
    }
    final person = await getPerson(plan.personId, kind: ProgramKind.workout);
    final version =
        await (db.select(db.workoutPlanVersions)..where(
              (r) =>
                  r.planId.equals(planId) &
                  r.versionNumber.equals(plan.currentVersion),
            ))
            .getSingle();
    final draft = WorkoutPlanDraft.fromJson(
      Map<String, dynamic>.from(jsonDecode(version.snapshotJson) as Map),
    );
    return WorkoutProgramRecord(
      plan: plan,
      person: person,
      version: version,
      draft: draft,
    );
  }

  Future<List<WorkoutPlanVersion>> workoutHistory(String planId) async {
    await _require(workoutView);
    await _requireWorkoutPlan(planId);
    return (db.select(db.workoutPlanVersions)
          ..where((r) => r.planId.equals(planId))
          ..orderBy([(r) => OrderingTerm.desc(r.versionNumber)]))
        .get();
  }

  Future<String> saveWorkout({
    required WorkoutPlanDraft draft,
    String? planId,
  }) async {
    await _require(planId == null ? workoutCreate : workoutEdit, write: true);
    _validateWorkout(draft);
    await _requirePerson(draft.personId);
    final now = DateTime.now().toUtc();
    final id = planId ?? _uuid.v4();
    final versionId = _uuid.v4();
    await db.transaction(() async {
      var versionNumber = 1;
      String? priorState;
      for (final exercise in draft.days.expand((day) => day.exercises)) {
        final exerciseId = exercise.exerciseId;
        if (exerciseId == null) {
          if (planId == null) {
            throw ArgumentError('Choose exercises from the training library.');
          }
          continue;
        }
        final catalogItem = await (db.select(
          db.trainingExercises,
        )..where((row) => row.id.equals(exerciseId))).getSingleOrNull();
        if (catalogItem == null ||
            (planId == null &&
                (!catalogItem.isActive || catalogItem.archivedAt != null))) {
          throw StateError(
            'An exercise is no longer available in the library.',
          );
        }
      }
      if (planId == null) {
        await db
            .into(db.workoutPlans)
            .insert(
              WorkoutPlansCompanion.insert(
                id: id,
                branchId: branchId,
                personId: draft.personId,
                title: draft.title.trim(),
                goalCode: draft.goalCode,
                customGoal: Value(_clean(draft.customGoal)),
                level: draft.level,
                startDate: _dateOnly(draft.startDate),
                durationDays: draft.durationDays,
                daysPerWeek: draft.daysPerWeek,
                notes: Value(_clean(draft.notes)),
                status: Value(draft.status),
                currentVersion: const Value(1),
                createdBy: actorId,
                updatedBy: actorId,
                createdAt: now,
                updatedAt: now,
              ),
            );
      } else {
        final existing = await _requireWorkoutPlan(planId);
        versionNumber = existing.currentVersion + 1;
        priorState = jsonEncode({
          'version': existing.currentVersion,
          'title': existing.title,
          'status': existing.status,
        });
        await (db.update(
          db.workoutPlans,
        )..where((r) => r.id.equals(planId))).write(
          WorkoutPlansCompanion(
            personId: Value(draft.personId),
            title: Value(draft.title.trim()),
            goalCode: Value(draft.goalCode),
            customGoal: Value(_clean(draft.customGoal)),
            level: Value(draft.level),
            startDate: Value(_dateOnly(draft.startDate)),
            durationDays: Value(draft.durationDays),
            daysPerWeek: Value(draft.daysPerWeek),
            notes: Value(_clean(draft.notes)),
            status: Value(draft.status),
            currentVersion: Value(versionNumber),
            updatedBy: Value(actorId),
            updatedAt: Value(now),
          ),
        );
      }
      await db
          .into(db.workoutPlanVersions)
          .insert(
            WorkoutPlanVersionsCompanion.insert(
              id: versionId,
              planId: id,
              versionNumber: versionNumber,
              snapshotJson: jsonEncode(draft.toJson()),
              changedBy: actorId,
              createdAt: now,
            ),
          );
      for (
        var dayPosition = 0;
        dayPosition < draft.days.length;
        dayPosition++
      ) {
        final day = draft.days[dayPosition];
        final dayId = _uuid.v4();
        await db
            .into(db.workoutPlanDays)
            .insert(
              WorkoutPlanDaysCompanion.insert(
                id: dayId,
                versionId: versionId,
                position: dayPosition,
                weekday: day.weekday,
                title: Value(day.title.trim()),
                isRestDay: Value(day.isRestDay),
                muscleIdsJson: Value(jsonEncode(day.muscleIds)),
                warmupMinutes: Value(day.warmupMinutes),
                cardioMinutes: Value(day.cardioMinutes),
                notes: Value(_clean(day.notes)),
              ),
            );
        if (day.isRestDay) continue;
        for (
          var exercisePosition = 0;
          exercisePosition < day.exercises.length;
          exercisePosition++
        ) {
          final exercise = day.exercises[exercisePosition];
          await db
              .into(db.workoutPlanExercises)
              .insert(
                WorkoutPlanExercisesCompanion.insert(
                  id: _uuid.v4(),
                  dayId: dayId,
                  exerciseId: Value(exercise.exerciseId),
                  position: exercisePosition,
                  exerciseSnapshotJson: jsonEncode(exercise.toJson()),
                  targetSets: Value(exercise.prescribedSetCount),
                  targetReps: Value(_clean(exercise.reps)),
                  targetWeightGrams: Value(
                    exercise.weightKg == null
                        ? null
                        : (exercise.weightKg! * 1000).round(),
                  ),
                  restSeconds: Value(exercise.restSeconds),
                  tempo: Value(_clean(exercise.tempo)),
                  durationSeconds: Value(exercise.durationSeconds),
                  notes: Value(_clean(exercise.notes)),
                ),
              );
        }
      }
      await _audit(
        action: planId == null ? 'workout_plan.create' : 'workout_plan.version',
        entityType: 'workout_plan',
        entityId: id,
        prior: priorState,
        next: {
          'title': draft.title.trim(),
          'version': versionNumber,
          'status': draft.status,
          'personId': draft.personId,
        },
        at: now,
      );
    });
    return id;
  }

  Future<void> setWorkoutStatus(String planId, String status) async {
    if (!const {'draft', 'active', 'completed', 'stopped'}.contains(status)) {
      throw ArgumentError('Unsupported workout plan status.');
    }
    await _require(workoutEdit, write: true);
    final row = await _requireWorkoutPlan(planId);
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await (db.update(
        db.workoutPlans,
      )..where((r) => r.id.equals(planId))).write(
        WorkoutPlansCompanion(
          status: Value(status),
          updatedBy: Value(actorId),
          updatedAt: Value(now),
        ),
      );
      await _audit(
        action: 'workout_plan.status',
        entityType: 'workout_plan',
        entityId: planId,
        prior: jsonEncode({'status': row.status}),
        next: {'status': status},
        at: now,
      );
    });
  }

  Future<void> archiveWorkoutPlan(String planId) =>
      _archive(planId, kind: 'workout', permission: workoutArchive);

  Future<void> deleteWorkoutPlanPermanently(String planId) async {
    await _require(workoutDelete, write: true);
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      final plan =
          await (db.select(db.workoutPlans)..where(
                (row) => row.id.equals(planId) & row.branchId.equals(branchId),
              ))
              .getSingleOrNull();
      if (plan == null) {
        throw StateError('Workout plan is unavailable in this branch.');
      }
      final versions = await (db.select(
        db.workoutPlanVersions,
      )..where((row) => row.planId.equals(planId))).get();
      await _audit(
        action: 'workout_plan.delete',
        entityType: 'workout_plan',
        entityId: planId,
        prior: jsonEncode({
          'title': plan.title,
          'personId': plan.personId,
          'status': plan.status,
          'currentVersion': plan.currentVersion,
          'versionCount': versions.length,
        }),
        next: {
          'permanentlyDeleted': true,
          'versionsDeleted': versions.length,
          'deletedBy': actorId,
        },
        at: now,
      );
      final deleted =
          await (db.delete(db.workoutPlans)..where(
                (row) => row.id.equals(planId) & row.branchId.equals(branchId),
              ))
              .go();
      if (deleted != 1) {
        throw StateError('Workout plan could not be deleted.');
      }
    });
  }

  Future<List<NutritionPlan>> listNutritionPlans({
    String query = '',
    String status = 'all',
  }) async {
    await _require(nutritionView);
    final clean = query.trim();
    final q = db.select(db.nutritionPlans)
      ..where(
        (r) =>
            r.branchId.equals(branchId) &
            r.archivedAt.isNull() &
            (clean.isEmpty ? const Constant(true) : r.title.contains(clean)),
      )
      ..orderBy([(r) => OrderingTerm.desc(r.updatedAt)])
      ..limit(300);
    final rows = await q.get();
    return rows
        .where((row) {
          final matchesStatus = status == 'all' || row.status == status;
          return matchesStatus;
        })
        .toList(growable: false);
  }

  Future<NutritionProgramRecord> loadNutritionPlan(String planId) async {
    await _require(nutritionView);
    final plan =
        await (db.select(db.nutritionPlans)
              ..where((r) => r.id.equals(planId) & r.branchId.equals(branchId)))
            .getSingleOrNull();
    if (plan == null || plan.archivedAt != null) {
      throw StateError('Nutrition plan not found.');
    }
    final person = await getPerson(plan.personId, kind: ProgramKind.nutrition);
    final version =
        await (db.select(db.nutritionPlanVersions)..where(
              (r) =>
                  r.planId.equals(planId) &
                  r.versionNumber.equals(plan.currentVersion),
            ))
            .getSingle();
    return NutritionProgramRecord(
      plan: plan,
      person: person,
      version: version,
      draftJson: Map<String, dynamic>.from(
        jsonDecode(version.snapshotJson) as Map,
      ),
    );
  }

  Future<List<NutritionPlanVersion>> nutritionHistory(String planId) async {
    await _require(nutritionView);
    await _requireNutritionPlan(planId);
    return (db.select(db.nutritionPlanVersions)
          ..where((r) => r.planId.equals(planId))
          ..orderBy([(r) => OrderingTerm.desc(r.versionNumber)]))
        .get();
  }

  Future<String> saveNutrition({
    required NutritionPlanDraft draft,
    String? planId,
  }) async {
    await _require(
      planId == null ? nutritionCreate : nutritionEdit,
      write: true,
    );
    await _requirePerson(draft.personId);
    _validateNutrition(draft);
    final now = DateTime.now().toUtc();
    final id = planId ?? _uuid.v4();
    final versionId = _uuid.v4();
    final calculationSnapshot = draft.calculationSnapshot();
    final snapshot = draft.toJson();
    await db.transaction(() async {
      var versionNumber = 1;
      String? priorState;
      for (final item in draft.meals.expand((meal) => meal.items)) {
        final foodId = item.foodId;
        if (foodId == null) {
          if (planId == null) {
            throw ArgumentError('Choose foods from the nutrition library.');
          }
          continue;
        }
        final catalogItem = await (db.select(
          db.trainingFoods,
        )..where((row) => row.id.equals(foodId))).getSingleOrNull();
        if (catalogItem == null ||
            (planId == null &&
                (!catalogItem.isActive || catalogItem.archivedAt != null))) {
          throw StateError('A food is no longer available in the library.');
        }
        if (planId == null &&
            (catalogItem.nameAr != item.nameAr ||
                catalogItem.calories != item.caloriesPerServing ||
                catalogItem.protein != item.proteinPerServing ||
                catalogItem.carbs != item.carbsPerServing ||
                catalogItem.fat != item.fatPerServing ||
                catalogItem.servingSize != item.servingSize)) {
          throw StateError(
            'Food data changed. Reload it before saving the plan.',
          );
        }
      }
      if (planId == null) {
        await db
            .into(db.nutritionPlans)
            .insert(
              NutritionPlansCompanion.insert(
                id: id,
                branchId: branchId,
                personId: draft.personId,
                title: draft.title.trim(),
                goalCode: draft.goal.name,
                customGoal: Value(_clean(draft.customGoal)),
                startDate: _dateOnly(draft.startDate),
                endDate: Value(
                  draft.endDate == null ? null : _dateOnly(draft.endDate!),
                ),
                notes: Value(_clean(draft.notes)),
                status: Value(draft.status),
                currentVersion: const Value(1),
                createdBy: actorId,
                updatedBy: actorId,
                createdAt: now,
                updatedAt: now,
              ),
            );
      } else {
        final existing = await _requireNutritionPlan(planId);
        versionNumber = existing.currentVersion + 1;
        priorState = jsonEncode({
          'version': existing.currentVersion,
          'status': existing.status,
        });
        await (db.update(
          db.nutritionPlans,
        )..where((r) => r.id.equals(planId))).write(
          NutritionPlansCompanion(
            personId: Value(draft.personId),
            title: Value(draft.title.trim()),
            goalCode: Value(draft.goal.name),
            customGoal: Value(_clean(draft.customGoal)),
            startDate: Value(_dateOnly(draft.startDate)),
            endDate: Value(
              draft.endDate == null ? null : _dateOnly(draft.endDate!),
            ),
            notes: Value(_clean(draft.notes)),
            status: Value(draft.status),
            currentVersion: Value(versionNumber),
            updatedBy: Value(actorId),
            updatedAt: Value(now),
          ),
        );
      }
      await db
          .into(db.nutritionPlanVersions)
          .insert(
            NutritionPlanVersionsCompanion.insert(
              id: versionId,
              planId: id,
              versionNumber: versionNumber,
              snapshotJson: jsonEncode(snapshot),
              changedBy: actorId,
              createdAt: now,
            ),
          );
      for (
        var mealPosition = 0;
        mealPosition < draft.meals.length;
        mealPosition++
      ) {
        final meal = draft.meals[mealPosition];
        final mealId = _uuid.v4();
        await db
            .into(db.nutritionPlanMeals)
            .insert(
              NutritionPlanMealsCompanion.insert(
                id: mealId,
                versionId: versionId,
                position: mealPosition,
                name: meal.name.trim(),
                notes: Value(_clean(meal.notes)),
              ),
            );
        for (
          var itemPosition = 0;
          itemPosition < meal.items.length;
          itemPosition++
        ) {
          final item = meal.items[itemPosition];
          final scaled = item.nutrition;
          await db
              .into(db.nutritionPlanItems)
              .insert(
                NutritionPlanItemsCompanion.insert(
                  id: _uuid.v4(),
                  mealId: mealId,
                  foodId: Value(item.foodId),
                  position: itemPosition,
                  foodSnapshotJson: jsonEncode(item.toJson()),
                  quantity: item.quantity,
                  quantityUnit: item.quantityUnit,
                  caloriesSnapshot: Value(scaled.calories),
                  proteinSnapshot: Value(scaled.proteinGrams),
                  carbsSnapshot: Value(scaled.carbsGrams),
                  fatSnapshot: Value(scaled.fatGrams),
                ),
              );
        }
      }
      await _audit(
        action: planId == null
            ? 'nutrition_plan.create'
            : 'nutrition_plan.version',
        entityType: 'nutrition_plan',
        entityId: id,
        prior: priorState,
        next: {
          'title': draft.title.trim(),
          'version': versionNumber,
          'status': draft.status,
          'personId': draft.personId,
          'method': draft.selectedMethod.name,
          'bmr': calculationSnapshot['selectedBmrKcal'],
          'tdee': calculationSnapshot['tdeeKcal'],
          'targetCalories': calculationSnapshot['targetCaloriesKcal'],
        },
        at: now,
      );
    });
    return id;
  }

  Future<void> setNutritionStatus(String planId, String status) async {
    if (!const {'draft', 'active', 'completed', 'stopped'}.contains(status)) {
      throw ArgumentError('Unsupported nutrition plan status.');
    }
    await _require(nutritionEdit, write: true);
    final row = await _requireNutritionPlan(planId);
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await (db.update(
        db.nutritionPlans,
      )..where((r) => r.id.equals(planId))).write(
        NutritionPlansCompanion(
          status: Value(status),
          updatedBy: Value(actorId),
          updatedAt: Value(now),
        ),
      );
      await _audit(
        action: 'nutrition_plan.status',
        entityType: 'nutrition_plan',
        entityId: planId,
        prior: jsonEncode({'status': row.status}),
        next: {'status': status},
        at: now,
      );
    });
  }

  Future<void> archiveNutritionPlan(String planId) =>
      _archive(planId, kind: 'nutrition', permission: nutritionArchive);

  Future<void> deleteNutritionPlanPermanently(String planId) async {
    await _require(nutritionDelete, write: true);
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      final plan =
          await (db.select(db.nutritionPlans)..where(
                (row) => row.id.equals(planId) & row.branchId.equals(branchId),
              ))
              .getSingleOrNull();
      if (plan == null) {
        throw StateError('Nutrition plan is unavailable in this branch.');
      }
      final versions = await (db.select(
        db.nutritionPlanVersions,
      )..where((row) => row.planId.equals(planId))).get();
      await _audit(
        action: 'nutrition_plan.delete',
        entityType: 'nutrition_plan',
        entityId: planId,
        prior: jsonEncode({
          'title': plan.title,
          'personId': plan.personId,
          'status': plan.status,
          'currentVersion': plan.currentVersion,
          'versionCount': versions.length,
        }),
        next: {
          'permanentlyDeleted': true,
          'versionsDeleted': versions.length,
          'deletedBy': actorId,
        },
        at: now,
      );
      final deleted =
          await (db.delete(db.nutritionPlans)..where(
                (row) => row.id.equals(planId) & row.branchId.equals(branchId),
              ))
              .go();
      if (deleted != 1) {
        throw StateError('Nutrition plan could not be deleted.');
      }
    });
  }

  Future<String> saveTemplate({
    required String kind,
    required String title,
    required Map<String, Object?> payload,
  }) async {
    if (!const {'workout', 'nutrition', 'nutrition_meal'}.contains(kind)) {
      throw ArgumentError('Unsupported program template kind.');
    }
    await _require(
      kind == 'workout' ? workoutCreate : nutritionCreate,
      write: true,
    );
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw ArgumentError('Template name is required.');
    final id = _uuid.v4();
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await db
          .into(db.programTemplates)
          .insert(
            ProgramTemplatesCompanion.insert(
              id: id,
              branchId: branchId,
              kind: kind,
              title: cleanTitle,
              payloadJson: jsonEncode(payload),
              createdBy: actorId,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _audit(
        action: 'program_template.create',
        entityType: 'program_template',
        entityId: id,
        next: {'kind': kind, 'title': cleanTitle},
        at: now,
      );
    });
    return id;
  }

  Future<List<ProgramTemplateRecord>> listTemplates(String kind) async {
    if (!const {'workout', 'nutrition', 'nutrition_meal'}.contains(kind)) {
      throw ArgumentError('Unsupported program template kind.');
    }
    await _require(kind == 'workout' ? workoutView : nutritionView);
    final rows =
        await (db.select(db.programTemplates)
              ..where(
                (r) =>
                    r.branchId.equals(branchId) &
                    r.kind.equals(kind) &
                    r.archivedAt.isNull(),
              )
              ..orderBy([(r) => OrderingTerm.asc(r.title)]))
            .get();
    return [
      for (final row in rows)
        ProgramTemplateRecord(
          row,
          Map<String, dynamic>.from(jsonDecode(row.payloadJson) as Map),
        ),
    ];
  }

  Future<void> archiveTemplate(String id) async {
    final row =
        await (db.select(db.programTemplates)
              ..where((r) => r.id.equals(id) & r.branchId.equals(branchId)))
            .getSingleOrNull();
    if (row == null || row.archivedAt != null) {
      throw StateError('Template not found.');
    }
    await _require(
      row.kind == 'workout' ? workoutArchive : nutritionArchive,
      write: true,
    );
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await (db.update(
        db.programTemplates,
      )..where((r) => r.id.equals(id))).write(
        ProgramTemplatesCompanion(
          archivedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      await _audit(
        action: 'program_template.archive',
        entityType: 'program_template',
        entityId: id,
        prior: jsonEncode({'title': row.title, 'kind': row.kind}),
        next: {'archivedAt': now.toIso8601String()},
        at: now,
      );
    });
  }

  Future<void> _archive(
    String id, {
    required String kind,
    required String permission,
  }) async {
    await _require(permission, write: true);
    final priorStatus = kind == 'workout'
        ? (await _requireWorkoutPlan(id)).status
        : (await _requireNutritionPlan(id)).status;
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      if (kind == 'workout') {
        await (db.update(db.workoutPlans)..where((r) => r.id.equals(id))).write(
          WorkoutPlansCompanion(
            archivedAt: Value(now),
            status: const Value('stopped'),
            updatedBy: Value(actorId),
            updatedAt: Value(now),
          ),
        );
      } else {
        await (db.update(
          db.nutritionPlans,
        )..where((r) => r.id.equals(id))).write(
          NutritionPlansCompanion(
            archivedAt: Value(now),
            status: const Value('stopped'),
            updatedBy: Value(actorId),
            updatedAt: Value(now),
          ),
        );
      }
      await _audit(
        action: '${kind}_plan.archive',
        entityType: '${kind}_plan',
        entityId: id,
        prior: jsonEncode({'status': priorStatus}),
        next: {'archivedAt': now.toIso8601String()},
        at: now,
      );
    });
  }

  Future<void> _requirePerson(String personId) async {
    final person =
        await (db.select(db.programPeople)..where(
              (r) => r.id.equals(personId) & r.branchId.equals(branchId),
            ))
            .getSingleOrNull();
    if (person == null) {
      throw StateError('Select a person before saving a plan.');
    }
    if (person.memberId != null) {
      final member =
          await (db.select(db.members)..where(
                (r) =>
                    r.id.equals(person.memberId!) &
                    r.branchId.equals(branchId) &
                    r.archivedAt.isNull(),
              ))
              .getSingleOrNull();
      if (member == null) {
        throw StateError('The linked member is unavailable in this branch.');
      }
    }
  }

  Future<ProgramPeopleData> _personForBranch(String id) async {
    final person =
        await (db.select(db.programPeople)
              ..where((r) => r.id.equals(id) & r.branchId.equals(branchId)))
            .getSingleOrNull();
    if (person == null) {
      throw StateError('Program person not found in this branch.');
    }
    return person;
  }

  Future<WorkoutPlan> _requireWorkoutPlan(String id) async {
    final row =
        await (db.select(db.workoutPlans)
              ..where((r) => r.id.equals(id) & r.branchId.equals(branchId)))
            .getSingleOrNull();
    if (row == null || row.archivedAt != null) {
      throw StateError('Workout plan not found.');
    }
    return row;
  }

  Future<NutritionPlan> _requireNutritionPlan(String id) async {
    final row =
        await (db.select(db.nutritionPlans)
              ..where((r) => r.id.equals(id) & r.branchId.equals(branchId)))
            .getSingleOrNull();
    if (row == null || row.archivedAt != null) {
      throw StateError('Nutrition plan not found.');
    }
    return row;
  }

  Future<void> _audit({
    required String action,
    required String entityType,
    required String entityId,
    required Map<String, Object?> next,
    required DateTime at,
    String? prior,
  }) async {
    await db
        .into(db.auditLogs)
        .insert(
          AuditLogsCompanion.insert(
            id: _uuid.v4(),
            branchId: Value(branchId),
            actorId: actorId,
            action: action,
            entityType: entityType,
            entityId: entityId,
            priorStateJson: Value(prior),
            nextStateJson: jsonEncode(next),
            at: at,
          ),
        );
  }

  void _validateWorkout(WorkoutPlanDraft draft) {
    if (draft.title.trim().isEmpty || draft.title.trim().length > 180) {
      throw ArgumentError(
        'A plan title between 1 and 180 characters is required.',
      );
    }
    if (draft.durationDays < 1 ||
        draft.daysPerWeek < 1 ||
        draft.daysPerWeek > 7) {
      throw ArgumentError(
        'Plan duration and weekly training days are invalid.',
      );
    }
    if (!const {
      'draft',
      'active',
      'completed',
      'stopped',
    }.contains(draft.status)) {
      throw ArgumentError('Unsupported workout plan status.');
    }
    if (draft.days.length > 7 ||
        draft.days.map((d) => d.weekday).toSet().length != draft.days.length) {
      throw ArgumentError(
        'Workout weekdays must be unique and limited to one week.',
      );
    }
    for (final day in draft.days) {
      if (day.weekday < 1 ||
          day.weekday > 7 ||
          day.warmupMinutes < 0 ||
          day.cardioMinutes < 0) {
        throw ArgumentError('Workout day contains invalid values.');
      }
      if (!day.isRestDay && day.exercises.any((e) => e.nameAr.trim().isEmpty)) {
        throw ArgumentError('Every selected exercise needs a name snapshot.');
      }
    }
  }

  void _validateNutrition(NutritionPlanDraft draft) {
    if (draft.title.trim().isEmpty || draft.title.trim().length > 180) {
      throw ArgumentError(
        'A plan title between 1 and 180 characters is required.',
      );
    }
    final validation = draft.inputs.validationError;
    if (validation != null) throw ArgumentError(validation);
    if (draft.selectedCalculation == null ||
        draft.targetCaloriesKcal == null ||
        draft.targetCaloriesKcal! <= 0) {
      throw ArgumentError(
        'Choose an available energy equation and provide its required measurements.',
      );
    }
    if (!draft.macros.proteinGrams.isFinite ||
        !draft.macros.carbsGrams.isFinite ||
        !draft.macros.fatGrams.isFinite ||
        draft.macros.proteinGrams < 0 ||
        draft.macros.carbsGrams < 0 ||
        draft.macros.fatGrams < 0) {
      throw ArgumentError('Macro values must be finite and non-negative.');
    }
    if (draft.meals.any((meal) => meal.name.trim().isEmpty)) {
      throw ArgumentError('Every meal needs a name.');
    }
    for (final item in draft.meals.expand((meal) => meal.items)) {
      if (item.nameAr.trim().isEmpty ||
          !item.quantity.isFinite ||
          item.quantity <= 0) {
        throw ArgumentError('Food selection and quantity are required.');
      }
    }
    if (!const {
      'draft',
      'active',
      'completed',
      'stopped',
    }.contains(draft.status)) {
      throw ArgumentError('Unsupported nutrition plan status.');
    }
  }

  String? _clean(String? value) {
    final clean = value?.trim();
    return clean == null || clean.isEmpty ? null : clean;
  }

  String _dateOnly(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
