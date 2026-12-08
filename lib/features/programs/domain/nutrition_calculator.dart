enum BiologicalSex { male, female }

enum BmrMethod {
  mifflinStJeor,
  revisedHarrisBenedict,
  katchMcArdle,
  cunningham,
}

enum ActivityLevel { sedentary, light, moderate, high, veryHigh }

enum NutritionGoal { fatLoss, maintenance, weightGain, muscleGain, custom }

enum MacroInputMode { percentages, grams }

class NutritionInputs {
  const NutritionInputs({
    this.sex,
    this.ageYears,
    this.weightKg,
    this.heightCm,
    this.bodyFatPercent,
    this.leanMassKg,
  });

  final BiologicalSex? sex;
  final int? ageYears;
  final double? weightKg;
  final double? heightCm;
  final double? bodyFatPercent;
  final double? leanMassKg;

  double? get effectiveLeanMassKg {
    final explicitLean = leanMassKg;
    if (explicitLean != null) return explicitLean;
    final weight = weightKg;
    final bodyFat = bodyFatPercent;
    if (weight == null || bodyFat == null) return null;
    return weight * (1 - bodyFat / 100);
  }

  String? get validationError {
    if (ageYears != null && (ageYears! < 1 || ageYears! > 120)) {
      return 'age_out_of_range';
    }
    if (weightKg != null && (!weightKg!.isFinite || weightKg! <= 0)) {
      return 'weight_must_be_positive';
    }
    if (heightCm != null && (!heightCm!.isFinite || heightCm! <= 0)) {
      return 'height_must_be_positive';
    }
    if (bodyFatPercent != null &&
        (!bodyFatPercent!.isFinite ||
            bodyFatPercent! < 0 ||
            bodyFatPercent! >= 100)) {
      return 'body_fat_out_of_range';
    }
    if (leanMassKg != null &&
        (!leanMassKg!.isFinite ||
            leanMassKg! <= 0 ||
            (weightKg != null && leanMassKg! > weightKg!))) {
      return 'lean_mass_out_of_range';
    }
    return null;
  }
}

class BmrCalculation {
  const BmrCalculation({
    required this.method,
    required this.resultLabel,
    required this.formula,
    required this.requiredInputs,
    this.kcalPerDay,
  });

  final BmrMethod method;
  final String resultLabel;
  final String formula;
  final List<String> requiredInputs;
  final double? kcalPerDay;

  bool get isAvailable => kcalPerDay != null;
}

abstract final class NutritionCalculator {
  static const activityFactors = <ActivityLevel, double>{
    ActivityLevel.sedentary: 1.2,
    ActivityLevel.light: 1.375,
    ActivityLevel.moderate: 1.55,
    ActivityLevel.high: 1.725,
    ActivityLevel.veryHigh: 1.9,
  };

  static List<BmrCalculation> compare(NutritionInputs input) {
    if (input.validationError != null) return [];
    final sex = input.sex;
    final age = input.ageYears;
    final weight = input.weightKg;
    final height = input.heightCm;
    final lean = input.effectiveLeanMassKg;

    final mifflin =
        sex != null && age != null && weight != null && height != null
        ? 10 * weight +
              6.25 * height -
              5 * age +
              (sex == BiologicalSex.male ? 5 : -161)
        : null;
    final harris = sex == BiologicalSex.male
        ? (age != null && weight != null && height != null
              ? 88.362 + 13.397 * weight + 4.799 * height - 5.677 * age
              : null)
        : sex == BiologicalSex.female &&
              age != null &&
              weight != null &&
              height != null
        ? 447.593 + 9.247 * weight + 3.098 * height - 4.330 * age
        : null;
    final katch = lean == null ? null : 370 + 21.6 * lean;
    final cunningham = lean == null ? null : 500 + 22 * lean;

    return [
      BmrCalculation(
        method: BmrMethod.mifflinStJeor,
        resultLabel: 'mifflin_st_jeor',
        formula: sex == BiologicalSex.male
            ? '(10 × weight) + (6.25 × height) − (5 × age) + 5'
            : '(10 × weight) + (6.25 × height) − (5 × age) − 161',
        requiredInputs: const ['sex', 'age', 'weight', 'height'],
        kcalPerDay: mifflin,
      ),
      BmrCalculation(
        method: BmrMethod.revisedHarrisBenedict,
        resultLabel: 'revised_harris_benedict',
        formula: sex == BiologicalSex.male
            ? '88.362 + (13.397 × weight) + (4.799 × height) − (5.677 × age)'
            : '447.593 + (9.247 × weight) + (3.098 × height) − (4.330 × age)',
        requiredInputs: const ['sex', 'age', 'weight', 'height'],
        kcalPerDay: harris,
      ),
      BmrCalculation(
        method: BmrMethod.katchMcArdle,
        resultLabel: 'katch_mcardle',
        formula: '370 + (21.6 × lean mass)',
        requiredInputs: const ['lean_mass_or_weight_and_body_fat'],
        kcalPerDay: katch,
      ),
      BmrCalculation(
        method: BmrMethod.cunningham,
        resultLabel: 'cunningham_rmr',
        formula: '500 + (22 × lean mass)',
        requiredInputs: const ['lean_mass_or_weight_and_body_fat'],
        kcalPerDay: cunningham,
      ),
    ];
  }

  static double tdee(
    double bmrKcal,
    ActivityLevel activity, {
    double? activityFactorOverride,
  }) {
    final factor = activityFactorOverride ?? activityFactors[activity]!;
    if (!factor.isFinite || factor < 1 || factor > 3) {
      throw ArgumentError('Activity factor must be between 1.0 and 3.0.');
    }
    return bmrKcal * factor;
  }

  /// Returns the daily target. [adjustmentKcal] is signed: negative for a
  /// deficit and positive for a surplus. No automatic adjustment is applied.
  static double targetCalories({
    required double tdeeKcal,
    required NutritionGoal goal,
    double adjustmentKcal = 0,
  }) => switch (goal) {
    NutritionGoal.maintenance => tdeeKcal,
    NutritionGoal.fatLoss ||
    NutritionGoal.weightGain ||
    NutritionGoal.muscleGain ||
    NutritionGoal.custom => tdeeKcal + adjustmentKcal,
  };

  static double adjustmentPercent({
    required double tdeeKcal,
    required double adjustmentKcal,
  }) => tdeeKcal == 0 ? 0 : adjustmentKcal / tdeeKcal * 100;

  static MacroCalculation macrosFromPercentages({
    required double targetCaloriesKcal,
    required double proteinPercent,
    required double carbsPercent,
    required double fatPercent,
  }) {
    _validateMacroValues([proteinPercent, carbsPercent, fatPercent]);
    final protein = targetCaloriesKcal * proteinPercent / 100 / 4;
    final carbs = targetCaloriesKcal * carbsPercent / 100 / 4;
    final fat = targetCaloriesKcal * fatPercent / 100 / 9;
    return MacroCalculation.fromGrams(
      proteinGrams: protein,
      carbsGrams: carbs,
      fatGrams: fat,
      targetCaloriesKcal: targetCaloriesKcal,
      inputMode: MacroInputMode.percentages,
      inputTotal: proteinPercent + carbsPercent + fatPercent,
    );
  }

  static MacroCalculation macrosFromGrams({
    required double targetCaloriesKcal,
    required double proteinGrams,
    required double carbsGrams,
    required double fatGrams,
  }) {
    _validateMacroValues([proteinGrams, carbsGrams, fatGrams]);
    return MacroCalculation.fromGrams(
      proteinGrams: proteinGrams,
      carbsGrams: carbsGrams,
      fatGrams: fatGrams,
      targetCaloriesKcal: targetCaloriesKcal,
      inputMode: MacroInputMode.grams,
    );
  }

  static void _validateMacroValues(List<double> values) {
    if (values.any((value) => !value.isFinite || value < 0)) {
      throw ArgumentError('Macro values must be finite and non-negative.');
    }
  }
}

class MacroCalculation {
  const MacroCalculation({
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.targetCaloriesKcal,
    required this.inputMode,
    required this.inputTotal,
  });

  factory MacroCalculation.fromGrams({
    required double proteinGrams,
    required double carbsGrams,
    required double fatGrams,
    required double targetCaloriesKcal,
    required MacroInputMode inputMode,
    double? inputTotal,
  }) => MacroCalculation(
    proteinGrams: proteinGrams,
    carbsGrams: carbsGrams,
    fatGrams: fatGrams,
    targetCaloriesKcal: targetCaloriesKcal,
    inputMode: inputMode,
    inputTotal: inputTotal ?? (proteinGrams + carbsGrams + fatGrams),
  );

  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final double targetCaloriesKcal;
  final MacroInputMode inputMode;
  final double inputTotal;

  double get calculatedCaloriesKcal =>
      proteinGrams * 4 + carbsGrams * 4 + fatGrams * 9;
  double get calorieDifferenceKcal =>
      calculatedCaloriesKcal - targetCaloriesKcal;
  bool get percentagesSumToHundred =>
      inputMode != MacroInputMode.percentages ||
      (inputTotal - 100).abs() <= 0.1;
  bool get caloriesMatch => calorieDifferenceKcal.abs() <= 1;
}

class FoodNutrition {
  const FoodNutrition({
    required this.name,
    required this.servingSize,
    required this.servingUnit,
    this.calories,
    this.proteinGrams,
    this.carbsGrams,
    this.fatGrams,
  });

  final String name;
  final double? servingSize;
  final String? servingUnit;
  final double? calories;
  final double? proteinGrams;
  final double? carbsGrams;
  final double? fatGrams;

  bool get hasAnyNutrition =>
      calories != null ||
      proteinGrams != null ||
      carbsGrams != null ||
      fatGrams != null;

  FoodNutritionForQuantity scale(double quantity, {required String unit}) {
    if (!quantity.isFinite || quantity <= 0) {
      throw ArgumentError('Food quantity must be positive.');
    }
    final ratio = switch (unit) {
      'g' || 'gram' || 'grams' =>
        servingUnit == null ||
                !const {
                  'g',
                  'gm',
                  'gram',
                  'grams',
                }.contains(servingUnit!.trim().toLowerCase()) ||
                servingSize == null ||
                servingSize! <= 0
            ? null
            : quantity / servingSize!,
      _ => quantity,
    };
    if (ratio == null) {
      return const FoodNutritionForQuantity.unavailable(
        'serving_size_required_for_grams',
      );
    }
    return FoodNutritionForQuantity(
      calories: calories == null ? null : calories! * ratio,
      proteinGrams: proteinGrams == null ? null : proteinGrams! * ratio,
      carbsGrams: carbsGrams == null ? null : carbsGrams! * ratio,
      fatGrams: fatGrams == null ? null : fatGrams! * ratio,
    );
  }
}

class FoodNutritionForQuantity {
  const FoodNutritionForQuantity({
    this.calories,
    this.proteinGrams,
    this.carbsGrams,
    this.fatGrams,
  }) : unavailableReason = null;

  const FoodNutritionForQuantity.unavailable(this.unavailableReason)
    : calories = null,
      proteinGrams = null,
      carbsGrams = null,
      fatGrams = null;

  final double? calories;
  final double? proteinGrams;
  final double? carbsGrams;
  final double? fatGrams;
  final String? unavailableReason;

  bool get isComplete =>
      unavailableReason == null &&
      calories != null &&
      proteinGrams != null &&
      carbsGrams != null &&
      fatGrams != null;
}
