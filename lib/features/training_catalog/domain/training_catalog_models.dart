import '../../../data/local/app_database.dart';

enum TrainingCatalogKind { exercises, muscles, foods }

class TrainingMediaSelection {
  const TrainingMediaSelection({
    required this.mediaFileId,
    required this.role,
    this.position = 0,
  });

  final String mediaFileId;
  final String role;
  final int position;
}

class TrainingMediaAssetView {
  const TrainingMediaAssetView({
    required this.file,
    required this.references,
    this.provenance,
  });

  final TrainingMediaFile file;
  final int references;
  final TrainingMediaProvenanceData? provenance;
}

class TrainingMediaAttribution {
  const TrainingMediaAttribution({
    required this.sourceName,
    this.sourceUrl,
    required this.licenseName,
    this.licenseUrl,
    this.attributionText,
    this.credit,
  });

  final String sourceName;
  final String? sourceUrl;
  final String licenseName;
  final String? licenseUrl;
  final String? attributionText;
  final String? credit;
}

class TrainingMediaCurationNoteView {
  const TrainingMediaCurationNoteView({
    required this.reasonCode,
    required this.reasonTextAr,
    required this.reasonTextEn,
    this.sourceQuery,
  });

  final String reasonCode;
  final String reasonTextAr;
  final String reasonTextEn;
  final String? sourceQuery;
}

class TrainingLinkedMedia {
  const TrainingLinkedMedia({
    required this.file,
    required this.role,
    required this.position,
    this.provenance,
  });

  final TrainingMediaFile file;
  final String role;
  final int position;
  final TrainingMediaProvenanceData? provenance;
}

class TrainingMuscleInput {
  const TrainingMuscleInput({
    required this.nameAr,
    this.nameEn,
    this.bodyPart,
    this.descriptionAr,
    this.icon,
    this.media = const [],
  });

  final String nameAr;
  final String? nameEn;
  final String? bodyPart;
  final String? descriptionAr;
  final String? icon;
  final List<TrainingMediaSelection> media;
}

class TrainingFoodInput {
  const TrainingFoodInput({
    required this.nameAr,
    this.nameEn,
    this.category,
    this.servingSize,
    this.servingUnit,
    this.calories,
    this.protein,
    this.carbs,
    this.fat,
    this.fiber,
    this.sugar,
    this.sodium,
    this.media = const [],
  });

  final String nameAr;
  final String? nameEn;
  final String? category;
  final double? servingSize;
  final String? servingUnit;
  final double? calories;
  final double? protein;
  final double? carbs;
  final double? fat;
  final double? fiber;
  final double? sugar;
  final double? sodium;
  final List<TrainingMediaSelection> media;
}

class TrainingExerciseInput {
  const TrainingExerciseInput({
    required this.nameAr,
    this.nameEn,
    this.descriptionAr,
    this.descriptionEn,
    this.category,
    this.difficulty,
    this.equipment,
    this.movementPattern,
    this.targetMuscleId,
    this.secondaryMusclesJson,
    this.instructionsArJson,
    this.instructionsEnJson,
    this.tipsArJson,
    this.tipsEnJson,
    this.commonMistakesArJson,
    this.commonMistakesEnJson,
    this.setsRange,
    this.repsRange,
    this.restSeconds,
    this.tempo,
    this.videoUrl,
    this.icon,
    this.isHighImpact = false,
    this.media = const [],
  });

  final String nameAr;
  final String? nameEn;
  final String? descriptionAr;
  final String? descriptionEn;
  final String? category;
  final String? difficulty;
  final String? equipment;
  final String? movementPattern;
  final String? targetMuscleId;
  final String? secondaryMusclesJson;
  final String? instructionsArJson;
  final String? instructionsEnJson;
  final String? tipsArJson;
  final String? tipsEnJson;
  final String? commonMistakesArJson;
  final String? commonMistakesEnJson;
  final String? setsRange;
  final String? repsRange;
  final int? restSeconds;
  final String? tempo;
  final String? videoUrl;
  final String? icon;
  final bool isHighImpact;
  final List<TrainingMediaSelection> media;
}

String? cleanOptional(String? value) {
  final clean = value?.trim();
  return clean == null || clean.isEmpty ? null : clean;
}

String requiredCatalogName(String value) {
  final clean = value.trim();
  if (clean.isEmpty) throw ArgumentError('Arabic name is required.');
  if (clean.length > 180) throw ArgumentError('Name is too long.');
  return clean;
}

double? validatedNutritionValue(String label, double? value) {
  if (value != null && (!value.isFinite || value < 0)) {
    throw ArgumentError('$label must be a non-negative number.');
  }
  return value;
}
