import 'nutrition_calculator.dart';

enum ProgramKind { workout, nutrition }

class ProgramPersonProfile {
  const ProgramPersonProfile({
    required this.displayName,
    this.memberId,
    this.phone,
    this.gender,
    this.birthDate,
    this.notes,
  });

  final String displayName;
  final String? memberId;
  final String? phone;
  final BiologicalSex? gender;
  final DateTime? birthDate;
  final String? notes;

  ProgramPersonProfile copyWith({
    String? displayName,
    String? memberId,
    String? phone,
    BiologicalSex? gender,
    DateTime? birthDate,
    String? notes,
  }) => ProgramPersonProfile(
    displayName: displayName ?? this.displayName,
    memberId: memberId ?? this.memberId,
    phone: phone ?? this.phone,
    gender: gender ?? this.gender,
    birthDate: birthDate ?? this.birthDate,
    notes: notes ?? this.notes,
  );

  Map<String, Object?> toJson() => {
    'displayName': displayName,
    'memberId': memberId,
    'phone': phone,
    'gender': gender?.name,
    'birthDate': birthDate?.toIso8601String(),
    'notes': notes,
  };

  factory ProgramPersonProfile.fromJson(Map<String, dynamic> json) =>
      ProgramPersonProfile(
        displayName: '${json['displayName'] ?? ''}',
        memberId: json['memberId'] as String?,
        phone: json['phone'] as String?,
        gender: BiologicalSex.values
            .where((e) => e.name == json['gender'])
            .firstOrNull,
        birthDate: json['birthDate'] == null
            ? null
            : DateTime.tryParse('${json['birthDate']}'),
        notes: json['notes'] as String?,
      );
}

class BodyMeasurementInput {
  const BodyMeasurementInput({
    required this.measuredAt,
    required this.weightKg,
    required this.heightCm,
    this.bodyFatPercent,
    this.leanMassKg,
    this.source = 'coach_entry',
    this.notes,
  });

  final DateTime measuredAt;
  final double weightKg;
  final double heightCm;
  final double? bodyFatPercent;
  final double? leanMassKg;
  final String source;
  final String? notes;

  NutritionInputs asNutritionInputs({BiologicalSex? sex, int? ageYears}) =>
      NutritionInputs(
        sex: sex,
        ageYears: ageYears,
        weightKg: weightKg,
        heightCm: heightCm,
        bodyFatPercent: bodyFatPercent,
        leanMassKg: leanMassKg,
      );

  Map<String, Object?> toJson() => {
    'measuredAt': measuredAt.toIso8601String(),
    'weightKg': weightKg,
    'heightCm': heightCm,
    'bodyFatPercent': bodyFatPercent,
    'leanMassKg': leanMassKg,
    'source': source,
    'notes': notes,
  };

  factory BodyMeasurementInput.fromJson(Map<String, dynamic> json) =>
      BodyMeasurementInput(
        measuredAt: DateTime.parse('${json['measuredAt']}'),
        weightKg: _asDouble(json['weightKg']),
        heightCm: _asDouble(json['heightCm']),
        bodyFatPercent: _asNullableDouble(json['bodyFatPercent']),
        leanMassKg: _asNullableDouble(json['leanMassKg']),
        source: '${json['source'] ?? 'coach_entry'}',
        notes: json['notes'] as String?,
      );
}

class WorkoutSetPrescription {
  const WorkoutSetPrescription({
    required this.setId,
    this.type = 'working',
    this.reps,
    this.weightKg,
    this.restSeconds,
    this.rpe,
    this.rir,
    this.notes,
  });

  final String setId;
  final String type;
  final String? reps;
  final double? weightKg;
  final int? restSeconds;
  final double? rpe;
  final double? rir;
  final String? notes;

  WorkoutSetPrescription copyWith({
    String? setId,
    String? type,
    String? reps,
    double? weightKg,
    bool clearWeightKg = false,
    int? restSeconds,
    bool clearRestSeconds = false,
    double? rpe,
    bool clearRpe = false,
    double? rir,
    bool clearRir = false,
    String? notes,
  }) => WorkoutSetPrescription(
    setId: setId ?? this.setId,
    type: type ?? this.type,
    reps: reps ?? this.reps,
    weightKg: clearWeightKg ? null : weightKg ?? this.weightKg,
    restSeconds: clearRestSeconds ? null : restSeconds ?? this.restSeconds,
    rpe: clearRpe ? null : rpe ?? this.rpe,
    rir: clearRir ? null : rir ?? this.rir,
    notes: notes ?? this.notes,
  );

  Map<String, Object?> toJson() => {
    'setId': setId,
    'type': type,
    'reps': reps,
    'weightKg': weightKg,
    'restSeconds': restSeconds,
    'rpe': rpe,
    'rir': rir,
    'notes': notes,
  };

  factory WorkoutSetPrescription.fromJson(Map<String, dynamic> json) =>
      WorkoutSetPrescription(
        setId: '${json['setId'] ?? ''}',
        type: '${json['type'] ?? 'working'}',
        reps: json['reps'] as String?,
        weightKg: _asNullableDouble(json['weightKg']),
        restSeconds: (json['restSeconds'] as num?)?.toInt(),
        rpe: _asNullableDouble(json['rpe']),
        rir: _asNullableDouble(json['rir']),
        notes: json['notes'] as String?,
      );
}

class WorkoutExercisePlan {
  const WorkoutExercisePlan({
    required this.nameAr,
    this.itemId,
    this.exerciseId,
    this.nameEn,
    this.primaryMuscle,
    this.secondaryMuscles = const [],
    this.startImagePath,
    this.endImagePath,
    this.equipment,
    this.instructions,
    this.warnings,
    this.sets,
    this.reps,
    this.weightKg,
    this.restSeconds,
    this.tempo,
    this.durationSeconds,
    this.notes,
    this.setDetails = const [],
  });

  final String? exerciseId;

  /// Stable identity for this prescription instance (duplicates may reference
  /// the same catalog exercise).
  final String? itemId;
  final String nameAr;
  final String? nameEn;
  final String? primaryMuscle;
  final List<String> secondaryMuscles;
  final String? startImagePath;
  final String? endImagePath;
  final String? equipment;
  final String? instructions;
  final String? warnings;
  final int? sets;
  final String? reps;
  final double? weightKg;
  final int? restSeconds;
  final String? tempo;
  final int? durationSeconds;
  final String? notes;
  final List<WorkoutSetPrescription> setDetails;

  int get prescribedSetCount =>
      setDetails.isNotEmpty ? setDetails.length : sets ?? 0;

  WorkoutExercisePlan copyWith({
    String? itemId,
    String? exerciseId,
    String? nameAr,
    String? nameEn,
    String? primaryMuscle,
    List<String>? secondaryMuscles,
    String? startImagePath,
    String? endImagePath,
    String? equipment,
    String? instructions,
    String? warnings,
    int? sets,
    bool clearSets = false,
    String? reps,
    double? weightKg,
    bool clearWeightKg = false,
    int? restSeconds,
    bool clearRestSeconds = false,
    String? tempo,
    int? durationSeconds,
    bool clearDurationSeconds = false,
    String? notes,
    List<WorkoutSetPrescription>? setDetails,
  }) => WorkoutExercisePlan(
    itemId: itemId ?? this.itemId,
    exerciseId: exerciseId ?? this.exerciseId,
    nameAr: nameAr ?? this.nameAr,
    nameEn: nameEn ?? this.nameEn,
    primaryMuscle: primaryMuscle ?? this.primaryMuscle,
    secondaryMuscles: secondaryMuscles ?? this.secondaryMuscles,
    startImagePath: startImagePath ?? this.startImagePath,
    endImagePath: endImagePath ?? this.endImagePath,
    equipment: equipment ?? this.equipment,
    instructions: instructions ?? this.instructions,
    warnings: warnings ?? this.warnings,
    sets: clearSets ? null : sets ?? this.sets,
    reps: reps ?? this.reps,
    weightKg: clearWeightKg ? null : weightKg ?? this.weightKg,
    restSeconds: clearRestSeconds ? null : restSeconds ?? this.restSeconds,
    tempo: tempo ?? this.tempo,
    durationSeconds: clearDurationSeconds
        ? null
        : durationSeconds ?? this.durationSeconds,
    notes: notes ?? this.notes,
    setDetails: setDetails ?? this.setDetails,
  );

  Map<String, Object?> toJson() => {
    'itemId': itemId,
    'exerciseId': exerciseId,
    'nameAr': nameAr,
    'nameEn': nameEn,
    'primaryMuscle': primaryMuscle,
    'secondaryMuscles': secondaryMuscles,
    'startImagePath': startImagePath,
    'endImagePath': endImagePath,
    'equipment': equipment,
    'instructions': instructions,
    'warnings': warnings,
    'sets': sets,
    'reps': reps,
    'weightKg': weightKg,
    'restSeconds': restSeconds,
    'tempo': tempo,
    'durationSeconds': durationSeconds,
    'notes': notes,
    'setDetails': setDetails.map((set) => set.toJson()).toList(),
  };

  factory WorkoutExercisePlan.fromJson(Map<String, dynamic> json) =>
      WorkoutExercisePlan(
        itemId: json['itemId'] as String?,
        exerciseId: json['exerciseId'] as String?,
        nameAr: '${json['nameAr'] ?? ''}',
        nameEn: json['nameEn'] as String?,
        primaryMuscle: json['primaryMuscle'] as String?,
        secondaryMuscles: [
          for (final value in (json['secondaryMuscles'] as List? ?? const []))
            '$value',
        ],
        startImagePath: json['startImagePath'] as String?,
        endImagePath: json['endImagePath'] as String?,
        equipment: json['equipment'] as String?,
        instructions: json['instructions'] as String?,
        warnings: json['warnings'] as String?,
        sets: json['sets'] as int?,
        reps: json['reps'] as String?,
        weightKg: _asNullableDouble(json['weightKg']),
        restSeconds: json['restSeconds'] as int?,
        tempo: json['tempo'] as String?,
        durationSeconds: json['durationSeconds'] as int?,
        notes: json['notes'] as String?,
        setDetails: [
          for (final value in (json['setDetails'] as List? ?? const []))
            WorkoutSetPrescription.fromJson(
              Map<String, dynamic>.from(value as Map),
            ),
        ],
      );
}

class WorkoutDayPlan {
  const WorkoutDayPlan({
    required this.weekday,
    required this.title,
    this.dayId,
    this.isRestDay = false,
    this.muscleIds = const [],
    this.warmupMinutes = 0,
    this.cardioMinutes = 0,
    this.notes,
    this.exercises = const [],
  });

  final int weekday;

  /// Stable identity while weekday ordering changes in the editor.
  final String? dayId;
  final String title;
  final bool isRestDay;
  final List<String> muscleIds;
  final int warmupMinutes;
  final int cardioMinutes;
  final String? notes;
  final List<WorkoutExercisePlan> exercises;

  WorkoutDayPlan copyWith({
    int? weekday,
    String? title,
    String? dayId,
    bool? isRestDay,
    List<String>? muscleIds,
    int? warmupMinutes,
    int? cardioMinutes,
    String? notes,
    List<WorkoutExercisePlan>? exercises,
  }) => WorkoutDayPlan(
    weekday: weekday ?? this.weekday,
    title: title ?? this.title,
    dayId: dayId ?? this.dayId,
    isRestDay: isRestDay ?? this.isRestDay,
    muscleIds: muscleIds ?? this.muscleIds,
    warmupMinutes: warmupMinutes ?? this.warmupMinutes,
    cardioMinutes: cardioMinutes ?? this.cardioMinutes,
    notes: notes ?? this.notes,
    exercises: exercises ?? this.exercises,
  );

  Map<String, Object?> toJson() => {
    'dayId': dayId,
    'weekday': weekday,
    'title': title,
    'isRestDay': isRestDay,
    'muscleIds': muscleIds,
    'warmupMinutes': warmupMinutes,
    'cardioMinutes': cardioMinutes,
    'notes': notes,
    'exercises': exercises.map((e) => e.toJson()).toList(),
  };

  factory WorkoutDayPlan.fromJson(Map<String, dynamic> json) => WorkoutDayPlan(
    dayId: json['dayId'] as String?,
    weekday: (json['weekday'] as num?)?.toInt() ?? 1,
    title: '${json['title'] ?? ''}',
    isRestDay: json['isRestDay'] == true,
    muscleIds: [
      for (final value in (json['muscleIds'] as List? ?? const [])) '$value',
    ],
    warmupMinutes: (json['warmupMinutes'] as num?)?.toInt() ?? 0,
    cardioMinutes: (json['cardioMinutes'] as num?)?.toInt() ?? 0,
    notes: json['notes'] as String?,
    exercises: [
      for (final value in (json['exercises'] as List? ?? const []))
        WorkoutExercisePlan.fromJson(Map<String, dynamic>.from(value as Map)),
    ],
  );
}

class WorkoutPlanDraft {
  const WorkoutPlanDraft({
    required this.personId,
    required this.title,
    required this.goalCode,
    required this.level,
    required this.startDate,
    required this.durationDays,
    required this.daysPerWeek,
    required this.days,
    this.customGoal,
    this.notes,
    this.status = 'draft',
  });

  final String personId;
  final String title;
  final String goalCode;
  final String? customGoal;
  final String level;
  final DateTime startDate;
  final int durationDays;
  final int daysPerWeek;
  final String? notes;
  final String status;
  final List<WorkoutDayPlan> days;

  WorkoutPlanDraft copyWith({
    String? personId,
    String? title,
    String? goalCode,
    String? customGoal,
    String? level,
    DateTime? startDate,
    int? durationDays,
    int? daysPerWeek,
    String? notes,
    String? status,
    List<WorkoutDayPlan>? days,
  }) => WorkoutPlanDraft(
    personId: personId ?? this.personId,
    title: title ?? this.title,
    goalCode: goalCode ?? this.goalCode,
    customGoal: customGoal ?? this.customGoal,
    level: level ?? this.level,
    startDate: startDate ?? this.startDate,
    durationDays: durationDays ?? this.durationDays,
    daysPerWeek: daysPerWeek ?? this.daysPerWeek,
    notes: notes ?? this.notes,
    status: status ?? this.status,
    days: days ?? this.days,
  );

  Map<String, Object?> toJson() => {
    'personId': personId,
    'title': title,
    'goalCode': goalCode,
    'customGoal': customGoal,
    'level': level,
    'startDate': _dateOnly(startDate),
    'durationDays': durationDays,
    'daysPerWeek': daysPerWeek,
    'notes': notes,
    'status': status,
    'days': days.map((day) => day.toJson()).toList(),
  };

  factory WorkoutPlanDraft.fromJson(Map<String, dynamic> json) =>
      WorkoutPlanDraft(
        personId: '${json['personId'] ?? ''}',
        title: '${json['title'] ?? ''}',
        goalCode: '${json['goalCode'] ?? 'general_fitness'}',
        customGoal: json['customGoal'] as String?,
        level: '${json['level'] ?? 'beginner'}',
        startDate: DateTime.tryParse('${json['startDate']}') ?? DateTime.now(),
        durationDays: (json['durationDays'] as num?)?.toInt() ?? 28,
        daysPerWeek: (json['daysPerWeek'] as num?)?.toInt() ?? 3,
        notes: json['notes'] as String?,
        status: '${json['status'] ?? 'draft'}',
        days: [
          for (final value in (json['days'] as List? ?? const []))
            WorkoutDayPlan.fromJson(Map<String, dynamic>.from(value as Map)),
        ],
      );
}

class NutritionFoodItemPlan {
  const NutritionFoodItemPlan({
    required this.nameAr,
    required this.quantity,
    required this.quantityUnit,
    this.itemId,
    this.foodId,
    this.nameEn,
    this.imagePath,
    this.servingSize,
    this.servingUnit,
    this.caloriesPerServing,
    this.proteinPerServing,
    this.carbsPerServing,
    this.fatPerServing,
    this.notes,
    this.alternatives = const [],
  });

  /// Stable identity for an occurrence of a food inside a plan. This is
  /// deliberately separate from [foodId], since the same catalog food may be
  /// used more than once in a meal or plan.
  final String? itemId;
  final String? foodId;
  final String nameAr;
  final String? nameEn;
  final String? imagePath;
  final double quantity;
  final String quantityUnit;
  final double? servingSize;
  final String? servingUnit;
  final double? caloriesPerServing;
  final double? proteinPerServing;
  final double? carbsPerServing;
  final double? fatPerServing;
  final String? notes;
  final List<NutritionFoodAlternative> alternatives;

  NutritionFoodItemPlan copyWith({
    String? itemId,
    double? quantity,
    String? quantityUnit,
    String? notes,
    List<NutritionFoodAlternative>? alternatives,
  }) => NutritionFoodItemPlan(
    itemId: itemId ?? this.itemId,
    foodId: foodId,
    nameAr: nameAr,
    nameEn: nameEn,
    imagePath: imagePath,
    quantity: quantity ?? this.quantity,
    quantityUnit: quantityUnit ?? this.quantityUnit,
    servingSize: servingSize,
    servingUnit: servingUnit,
    caloriesPerServing: caloriesPerServing,
    proteinPerServing: proteinPerServing,
    carbsPerServing: carbsPerServing,
    fatPerServing: fatPerServing,
    notes: notes ?? this.notes,
    alternatives: alternatives ?? this.alternatives,
  );

  FoodNutritionForQuantity get nutrition => FoodNutrition(
    name: nameAr,
    servingSize: servingSize,
    servingUnit: servingUnit,
    calories: caloriesPerServing,
    proteinGrams: proteinPerServing,
    carbsGrams: carbsPerServing,
    fatGrams: fatPerServing,
  ).scale(quantity, unit: quantityUnit);

  Map<String, Object?> toJson() => {
    'itemId': itemId,
    'foodId': foodId,
    'nameAr': nameAr,
    'nameEn': nameEn,
    'imagePath': imagePath,
    'quantity': quantity,
    'quantityUnit': quantityUnit,
    'servingSize': servingSize,
    'servingUnit': servingUnit,
    'caloriesPerServing': caloriesPerServing,
    'proteinPerServing': proteinPerServing,
    'carbsPerServing': carbsPerServing,
    'fatPerServing': fatPerServing,
    'notes': notes,
    'alternatives': alternatives.map((item) => item.toJson()).toList(),
  };

  factory NutritionFoodItemPlan.fromJson(Map<String, dynamic> json) =>
      NutritionFoodItemPlan(
        itemId: json['itemId'] as String?,
        foodId: json['foodId'] as String?,
        nameAr: '${json['nameAr'] ?? ''}',
        nameEn: json['nameEn'] as String?,
        imagePath: json['imagePath'] as String?,
        quantity: _asDouble(json['quantity']),
        quantityUnit: '${json['quantityUnit'] ?? 'serving'}',
        servingSize: _asNullableDouble(json['servingSize']),
        servingUnit: json['servingUnit'] as String?,
        caloriesPerServing: _asNullableDouble(json['caloriesPerServing']),
        proteinPerServing: _asNullableDouble(json['proteinPerServing']),
        carbsPerServing: _asNullableDouble(json['carbsPerServing']),
        fatPerServing: _asNullableDouble(json['fatPerServing']),
        notes: json['notes'] as String?,
        alternatives: [
          for (final value in json['alternatives'] as List? ?? const [])
            NutritionFoodAlternative.fromJson(
              Map<String, dynamic>.from(value as Map),
            ),
        ],
      );
}

/// A suggested alternative is stored as a food snapshot and is excluded from
/// the meal's planned nutrition until the trainer replaces the primary item.
class NutritionFoodAlternative {
  const NutritionFoodAlternative({
    required this.nameAr,
    this.foodId,
    this.nameEn,
    this.imagePath,
    this.servingSize,
    this.servingUnit,
    this.caloriesPerServing,
    this.proteinPerServing,
    this.carbsPerServing,
    this.fatPerServing,
  });

  final String? foodId;
  final String nameAr;
  final String? nameEn;
  final String? imagePath;
  final double? servingSize;
  final String? servingUnit;
  final double? caloriesPerServing;
  final double? proteinPerServing;
  final double? carbsPerServing;
  final double? fatPerServing;

  factory NutritionFoodAlternative.fromFood({
    required String foodId,
    required String nameAr,
    String? nameEn,
    String? imagePath,
    double? servingSize,
    String? servingUnit,
    double? calories,
    double? protein,
    double? carbs,
    double? fat,
  }) => NutritionFoodAlternative(
    foodId: foodId,
    nameAr: nameAr,
    nameEn: nameEn,
    imagePath: imagePath,
    servingSize: servingSize,
    servingUnit: servingUnit,
    caloriesPerServing: calories,
    proteinPerServing: protein,
    carbsPerServing: carbs,
    fatPerServing: fat,
  );

  Map<String, Object?> toJson() => {
    'foodId': foodId,
    'nameAr': nameAr,
    'nameEn': nameEn,
    'imagePath': imagePath,
    'servingSize': servingSize,
    'servingUnit': servingUnit,
    'caloriesPerServing': caloriesPerServing,
    'proteinPerServing': proteinPerServing,
    'carbsPerServing': carbsPerServing,
    'fatPerServing': fatPerServing,
  };

  factory NutritionFoodAlternative.fromJson(Map<String, dynamic> json) =>
      NutritionFoodAlternative(
        foodId: json['foodId'] as String?,
        nameAr: '${json['nameAr'] ?? ''}',
        nameEn: json['nameEn'] as String?,
        imagePath: json['imagePath'] as String?,
        servingSize: _asNullableDouble(json['servingSize']),
        servingUnit: json['servingUnit'] as String?,
        caloriesPerServing: _asNullableDouble(json['caloriesPerServing']),
        proteinPerServing: _asNullableDouble(json['proteinPerServing']),
        carbsPerServing: _asNullableDouble(json['carbsPerServing']),
        fatPerServing: _asNullableDouble(json['fatPerServing']),
      );
}

class NutritionMealPlan {
  const NutritionMealPlan({
    required this.name,
    this.id,
    this.time,
    this.notes,
    this.items = const [],
  });

  final String name;
  final String? id;
  final String? time;
  final String? notes;
  final List<NutritionFoodItemPlan> items;

  NutritionMealPlan copyWith({
    String? id,
    String? name,
    String? time,
    String? notes,
    List<NutritionFoodItemPlan>? items,
  }) => NutritionMealPlan(
    id: id ?? this.id,
    name: name ?? this.name,
    time: time ?? this.time,
    notes: notes ?? this.notes,
    items: items ?? this.items,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'time': time,
    'notes': notes,
    'items': items.map((item) => item.toJson()).toList(),
  };

  factory NutritionMealPlan.fromJson(Map<String, dynamic> json) =>
      NutritionMealPlan(
        id: json['id'] as String?,
        name: '${json['name'] ?? ''}',
        time: json['time'] as String?,
        notes: json['notes'] as String?,
        items: [
          for (final value in (json['items'] as List? ?? const []))
            NutritionFoodItemPlan.fromJson(
              Map<String, dynamic>.from(value as Map),
            ),
        ],
      );
}

class NutritionPlanDraft {
  const NutritionPlanDraft({
    required this.personId,
    required this.title,
    required this.goal,
    required this.startDate,
    required this.inputs,
    required this.selectedMethod,
    required this.activity,
    this.activityFactorOverride,
    required this.goalAdjustmentKcal,
    required this.macros,
    required this.macroMode,
    required this.meals,
    this.endDate,
    this.customGoal,
    this.notes,
    this.status = 'draft',
  });

  final String personId;
  final String title;
  final NutritionGoal goal;
  final String? customGoal;
  final DateTime startDate;
  final DateTime? endDate;
  final NutritionInputs inputs;
  final BmrMethod selectedMethod;
  final ActivityLevel activity;
  final double? activityFactorOverride;
  final double goalAdjustmentKcal;
  final MacroCalculation macros;
  final MacroInputMode macroMode;
  final List<NutritionMealPlan> meals;
  final String? notes;
  final String status;

  factory NutritionPlanDraft.fromJson(Map<String, dynamic> json) {
    final calculation = Map<String, dynamic>.from(
      json['calculation'] as Map? ?? const {},
    );
    T enumValue<T extends Enum>(List<T> values, Object? value, T fallback) =>
        values.where((item) => item.name == value).firstOrNull ?? fallback;
    final inputs = NutritionInputs(
      sex: BiologicalSex.values
          .where((item) => item.name == calculation['sex'])
          .firstOrNull,
      ageYears: (calculation['ageYears'] as num?)?.toInt(),
      weightKg: _asNullableDouble(calculation['weightKg']),
      heightCm: _asNullableDouble(calculation['heightCm']),
      bodyFatPercent: _asNullableDouble(calculation['bodyFatPercent']),
      leanMassKg: _asNullableDouble(calculation['leanMassKg']),
    );
    final targetCalories =
        _asNullableDouble(calculation['targetCaloriesKcal']) ?? 0;
    final protein = _asNullableDouble(calculation['proteinGrams']) ?? 0;
    final carbs = _asNullableDouble(calculation['carbsGrams']) ?? 0;
    final fat = _asNullableDouble(calculation['fatGrams']) ?? 0;
    final mode = enumValue(
      MacroInputMode.values,
      calculation['macroMode'],
      MacroInputMode.grams,
    );
    final macros = MacroCalculation.fromGrams(
      proteinGrams: protein,
      carbsGrams: carbs,
      fatGrams: fat,
      targetCaloriesKcal: targetCalories,
      inputMode: mode,
      inputTotal: mode == MacroInputMode.percentages
          ? ((calculation['proteinGrams'] as num?)?.toDouble() ?? 0) *
                    4 /
                    (targetCalories == 0 ? 1 : targetCalories) *
                    100 +
                ((calculation['carbsGrams'] as num?)?.toDouble() ?? 0) *
                    4 /
                    (targetCalories == 0 ? 1 : targetCalories) *
                    100 +
                ((calculation['fatGrams'] as num?)?.toDouble() ?? 0) *
                    9 /
                    (targetCalories == 0 ? 1 : targetCalories) *
                    100
          : null,
    );
    return NutritionPlanDraft(
      personId: '${json['personId'] ?? ''}',
      title: '${json['title'] ?? ''}',
      goal: enumValue(
        NutritionGoal.values,
        json['goal'],
        NutritionGoal.maintenance,
      ),
      customGoal: json['customGoal'] as String?,
      startDate: DateTime.tryParse('${json['startDate']}') ?? DateTime.now(),
      endDate: json['endDate'] == null
          ? null
          : DateTime.tryParse('${json['endDate']}'),
      inputs: inputs,
      selectedMethod: enumValue(
        BmrMethod.values,
        calculation['selectedMethod'],
        BmrMethod.mifflinStJeor,
      ),
      activity: enumValue(
        ActivityLevel.values,
        calculation['activity'],
        ActivityLevel.sedentary,
      ),
      activityFactorOverride: _asNullableDouble(
        calculation['activityFactorOverride'],
      ),
      goalAdjustmentKcal:
          _asNullableDouble(calculation['goalAdjustmentKcal']) ?? 0,
      macros: macros,
      macroMode: mode,
      meals: [
        for (final value in (json['meals'] as List? ?? const []))
          NutritionMealPlan.fromJson(Map<String, dynamic>.from(value as Map)),
      ],
      notes: json['notes'] as String?,
      status: '${json['status'] ?? 'draft'}',
    );
  }

  BmrCalculation? get selectedCalculation => NutritionCalculator.compare(inputs)
      .where((result) => result.method == selectedMethod && result.isAvailable)
      .firstOrNull;

  double? get tdeeKcal {
    final bmr = selectedCalculation?.kcalPerDay;
    return bmr == null
        ? null
        : NutritionCalculator.tdee(
            bmr,
            activity,
            activityFactorOverride: activityFactorOverride,
          );
  }

  double? get targetCaloriesKcal => tdeeKcal == null
      ? null
      : NutritionCalculator.targetCalories(
          tdeeKcal: tdeeKcal!,
          goal: goal,
          adjustmentKcal: goalAdjustmentKcal,
        );

  Map<String, Object?> calculationSnapshot() => {
    'sex': inputs.sex?.name,
    'ageYears': inputs.ageYears,
    'weightKg': inputs.weightKg,
    'heightCm': inputs.heightCm,
    'bodyFatPercent': inputs.bodyFatPercent,
    'leanMassKg': inputs.leanMassKg,
    'effectiveLeanMassKg': inputs.effectiveLeanMassKg,
    'selectedMethod': selectedMethod.name,
    'selectedBmrKcal': selectedCalculation?.kcalPerDay,
    'activity': activity.name,
    'activityFactor':
        activityFactorOverride ?? NutritionCalculator.activityFactors[activity],
    'activityFactorOverride': activityFactorOverride,
    'tdeeKcal': tdeeKcal,
    'goal': goal.name,
    'goalAdjustmentKcal': goalAdjustmentKcal,
    'adjustmentPercent': tdeeKcal == null
        ? null
        : NutritionCalculator.adjustmentPercent(
            tdeeKcal: tdeeKcal!,
            adjustmentKcal: goalAdjustmentKcal,
          ),
    'targetCaloriesKcal': targetCaloriesKcal,
    'macroMode': macroMode.name,
    'proteinGrams': macros.proteinGrams,
    'carbsGrams': macros.carbsGrams,
    'fatGrams': macros.fatGrams,
    'macroCaloriesKcal': macros.calculatedCaloriesKcal,
    'macroDifferenceKcal': macros.calorieDifferenceKcal,
  };

  Map<String, Object?> toJson() => {
    'personId': personId,
    'title': title,
    'goal': goal.name,
    'customGoal': customGoal,
    'startDate': _dateOnly(startDate),
    'endDate': endDate == null ? null : _dateOnly(endDate!),
    'notes': notes,
    'status': status,
    'calculation': calculationSnapshot(),
    'meals': meals.map((meal) => meal.toJson()).toList(),
  };

  NutritionPlanDraft copyWith({
    String? personId,
    String? title,
    NutritionGoal? goal,
    String? customGoal,
    DateTime? startDate,
    DateTime? endDate,
    NutritionInputs? inputs,
    BmrMethod? selectedMethod,
    ActivityLevel? activity,
    double? activityFactorOverride,
    double? goalAdjustmentKcal,
    MacroCalculation? macros,
    MacroInputMode? macroMode,
    List<NutritionMealPlan>? meals,
    String? notes,
    String? status,
  }) => NutritionPlanDraft(
    personId: personId ?? this.personId,
    title: title ?? this.title,
    goal: goal ?? this.goal,
    customGoal: customGoal ?? this.customGoal,
    startDate: startDate ?? this.startDate,
    endDate: endDate ?? this.endDate,
    inputs: inputs ?? this.inputs,
    selectedMethod: selectedMethod ?? this.selectedMethod,
    activity: activity ?? this.activity,
    activityFactorOverride:
        activityFactorOverride ?? this.activityFactorOverride,
    goalAdjustmentKcal: goalAdjustmentKcal ?? this.goalAdjustmentKcal,
    macros: macros ?? this.macros,
    macroMode: macroMode ?? this.macroMode,
    meals: meals ?? this.meals,
    notes: notes ?? this.notes,
    status: status ?? this.status,
  );
}

double _asDouble(Object? value) => (value as num).toDouble();
double? _asNullableDouble(Object? value) =>
    value == null ? null : (value as num).toDouble();
String _dateOnly(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
