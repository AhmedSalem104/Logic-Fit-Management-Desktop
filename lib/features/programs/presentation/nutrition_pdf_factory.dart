import '../domain/program_models.dart';
import '../domain/nutrition_calculator.dart';
import '../domain/program_print_models.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';

List<ProgramPrintSection> buildNutritionPrintSections({
  required NutritionPlanDraft draft,
  required bool isEnglish,
  required String Function(String key) translate,
}) {
  String number(double? value, String unit) => value == null
      ? '—'
      : '${TopGymDisplayFormat.number(value, isolate: false)}$unit';

  final items = draft.meals.expand((meal) => meal.items).toList();
  double? total(double? Function(NutritionFoodItemPlan item) value) {
    if (items.isEmpty) return 0;
    if (items.any((item) => value(item) == null)) return null;
    return items.fold<double>(0, (sum, item) => sum + value(item)!);
  }

  final actual = <double?>[
    total((item) => item.nutrition.calories),
    total((item) => item.nutrition.proteinGrams),
    total((item) => item.nutrition.carbsGrams),
    total((item) => item.nutrition.fatGrams),
  ];
  final targets = <double?>[
    draft.targetCaloriesKcal,
    draft.macros.proteinGrams,
    draft.macros.carbsGrams,
    draft.macros.fatGrams,
  ];
  final labels = <String>[
    translate('nutritionTargetCalories'),
    translate('nutritionProtein'),
    translate('nutritionCarbs'),
    translate('nutritionFat'),
  ];
  final units = [' kcal', ' g', ' g', ' g'];
  final summaryRows = <List<String>>[];
  for (var index = 0; index < labels.length; index++) {
    final remaining = targets[index] == null || actual[index] == null
        ? '—'
        : number(targets[index]! - actual[index]!, units[index]);
    summaryRows.add([
      labels[index],
      number(targets[index], units[index]),
      number(actual[index], units[index]),
      remaining,
    ]);
  }

  final sections = <ProgramPrintSection>[
    ProgramPrintSection(
      title: translate('nutritionTargetVersusActual'),
      headers: [
        translate('programPdfMetric'),
        translate('nutritionMacroTarget'),
        translate('nutritionMacroActual'),
        translate('nutritionRemaining'),
      ],
      rows: summaryRows,
    ),
  ];

  final calculation = draft.calculationSnapshot();
  final selected = draft.selectedCalculation;
  final equationComparison = NutritionCalculator.compare(draft.inputs);
  String missingInputs(BmrCalculation equation) {
    final missing = <String>[];
    for (final input in equation.requiredInputs) {
      switch (input) {
        case 'sex':
          if (draft.inputs.sex == null) missing.add(translate('programGender'));
        case 'age':
          if (draft.inputs.ageYears == null) {
            missing.add(translate('nutritionAge'));
          }
        case 'weight':
          if (draft.inputs.weightKg == null) {
            missing.add(translate('programWeight'));
          }
        case 'height':
          if (draft.inputs.heightCm == null) {
            missing.add(translate('programHeight'));
          }
        case 'lean_mass_or_weight_and_body_fat':
          if (draft.inputs.effectiveLeanMassKg == null) {
            missing.add(translate('nutritionLeanMassRequirement'));
          }
      }
    }
    return missing.toSet().join(' · ');
  }

  sections.add(
    ProgramPrintSection(
      title: translate('programPdfCalculations'),
      professionalOnly: true,
      details: [
        (
          translate('nutritionMethod'),
          translate(_methodKey(draft.selectedMethod)),
        ),
        if (selected != null)
          (translate('nutritionEquationFormula'), selected.formula),
        (
          translate(
            draft.selectedMethod.name == 'cunningham'
                ? 'nutritionRmr'
                : 'nutritionBmr',
          ),
          number(selected?.kcalPerDay, ' kcal/day'),
        ),
        (
          translate('nutritionActivity'),
          translate(_activityKey(draft.activity)),
        ),
        (
          translate('nutritionFactor'),
          number(
            calculation['activityFactor'] is num
                ? (calculation['activityFactor'] as num).toDouble()
                : null,
            '',
          ),
        ),
        (translate('nutritionTdee'), number(draft.tdeeKcal, ' kcal/day')),
        (
          translate('nutritionAdjustment'),
          number(draft.goalAdjustmentKcal, ' kcal/day'),
        ),
        for (final equation in equationComparison)
          (
            '${translate(_methodKey(equation.method))} — ${translate('nutritionBmr')}',
            equation.kcalPerDay == null
                ? '${translate('nutritionCalculatorUnavailable')} ${missingInputs(equation)}'
                : number(equation.kcalPerDay, ' kcal/day'),
          ),
        (translate('programWeight'), number(draft.inputs.weightKg, ' kg')),
        (translate('programHeight'), number(draft.inputs.heightCm, ' cm')),
        (
          translate('nutritionAge'),
          TopGymDisplayFormat.number(draft.inputs.ageYears, isolate: false),
        ),
        if (draft.inputs.bodyFatPercent != null)
          (
            translate('programBodyFat'),
            number(draft.inputs.bodyFatPercent, '%'),
          ),
        if (draft.inputs.effectiveLeanMassKg != null)
          (
            translate('programLeanMass'),
            number(draft.inputs.effectiveLeanMassKg, ' kg'),
          ),
      ],
    ),
  );

  final mealsWithFood = draft.meals
      .where((meal) => meal.items.isNotEmpty)
      .toList();
  if (mealsWithFood.isEmpty) {
    sections.add(
      ProgramPrintSection(
        title: translate('nutritionMealPlan'),
        description: translate(
          draft.status == 'draft'
              ? 'nutritionDraftNoMeals'
              : 'nutritionPlanNoMeals',
        ),
      ),
    );
  } else {
    for (final meal in mealsWithFood) {
      final foodRows = <ProgramPrintFoodRow>[];
      for (final item in meal.items) {
        final foodName = isEnglish ? item.nameEn ?? item.nameAr : item.nameAr;
        final alternatives = item.alternatives
            .map(
              (alternative) => isEnglish
                  ? alternative.nameEn ?? alternative.nameAr
                  : alternative.nameAr,
            )
            .toList(growable: false);
        foodRows.add(
          ProgramPrintFoodRow(
            cells: [
              [
                foodName,
                if (alternatives.isNotEmpty)
                  '${translate('nutritionFoodAlternative')}: ${alternatives.join(' · ')}',
              ].join('\n'),
              '${number(item.quantity, '')} ${item.quantityUnit == 'g' ? translate('nutritionFoodUnitGrams') : translate('nutritionServing')}',
              number(item.nutrition.calories, ' kcal'),
              '${number(item.nutrition.proteinGrams, ' g')} / ${number(item.nutrition.carbsGrams, ' g')}',
              number(item.nutrition.fatGrams, ' g'),
            ],
            imagePath: item.imagePath,
          ),
        );
      }
      sections.add(
        ProgramPrintSection(
          title: meal.name,
          description: meal.time,
          headers: [
            translate('programPdfMealFood'),
            translate('nutritionFoodQuantity'),
            translate('programPdfCalories'),
            '${translate('nutritionProtein')} / ${translate('nutritionCarbs')}',
            translate('nutritionFat'),
          ],
          foodRows: foodRows,
          foodNameColumn: 0,
        ),
      );
    }
  }

  if (draft.notes?.trim().isNotEmpty == true) {
    sections.add(
      ProgramPrintSection(
        title: translate('programCoachNotes'),
        details: [(translate('programCoachNotes'), draft.notes!.trim())],
      ),
    );
  }
  return sections;
}

String _methodKey(Object method) => switch ('$method') {
  'BmrMethod.mifflinStJeor' || 'mifflinStJeor' => 'nutritionMifflin',
  'BmrMethod.revisedHarrisBenedict' ||
  'revisedHarrisBenedict' => 'nutritionHarris',
  'BmrMethod.katchMcArdle' || 'katchMcArdle' => 'nutritionKatch',
  _ => 'nutritionCunningham',
};

String _activityKey(Object activity) => switch ('$activity') {
  'ActivityLevel.light' || 'light' => 'nutritionActivityLight',
  'ActivityLevel.moderate' || 'moderate' => 'nutritionActivityModerate',
  'ActivityLevel.high' || 'high' => 'nutritionActivityHigh',
  'ActivityLevel.veryHigh' || 'veryHigh' => 'nutritionActivityVeryHigh',
  _ => 'nutritionActivitySedentary',
};
