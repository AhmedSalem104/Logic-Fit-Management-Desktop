import 'dart:typed_data';

class ProgramPrintImagePair {
  const ProgramPrintImagePair({
    required this.label,
    this.startPath,
    this.endPath,
    this.startBytes,
    this.endBytes,
  });

  factory ProgramPrintImagePair.fromPaths({
    required String label,
    String? startPath,
    String? endPath,
  }) => ProgramPrintImagePair(
    label: label,
    startPath: startPath,
    endPath: endPath,
  );

  final String label;
  final String? startPath;
  final String? endPath;
  final Uint8List? startBytes;
  final Uint8List? endBytes;

  ProgramPrintImagePair resolved({Uint8List? start, Uint8List? end}) =>
      ProgramPrintImagePair(
        label: label,
        startPath: startPath,
        endPath: endPath,
        startBytes: start,
        endBytes: end,
      );
}

class ProgramPrintFoodRow {
  const ProgramPrintFoodRow({
    required this.cells,
    this.imagePath,
    this.imageBytes,
  });

  final List<String> cells;
  final String? imagePath;
  final Uint8List? imageBytes;

  ProgramPrintFoodRow resolved(Uint8List? value) => ProgramPrintFoodRow(
    cells: cells,
    imagePath: imagePath,
    imageBytes: value,
  );
}

class ProgramPrintSection {
  const ProgramPrintSection({
    required this.title,
    this.description,
    this.headers = const [],
    this.rows = const [],
    this.details = const [],
    this.images = const [],
    this.foodRows = const [],
    this.foodNameColumn = 0,
    this.professionalOnly = false,
  });

  final String title;
  final String? description;
  final List<String> headers;
  final List<List<String>> rows;
  final List<(String, String)> details;
  final List<ProgramPrintImagePair> images;
  final List<ProgramPrintFoodRow> foodRows;
  final int foodNameColumn;
  final bool professionalOnly;

  ProgramPrintSection resolvedImages(List<ProgramPrintImagePair> value) =>
      ProgramPrintSection(
        title: title,
        description: description,
        headers: headers,
        rows: rows,
        details: details,
        images: value,
        foodRows: foodRows,
        foodNameColumn: foodNameColumn,
        professionalOnly: professionalOnly,
      );

  ProgramPrintSection resolvedFoodRows(List<ProgramPrintFoodRow> value) =>
      ProgramPrintSection(
        title: title,
        description: description,
        headers: headers,
        rows: rows,
        details: details,
        images: images,
        foodRows: value,
        foodNameColumn: foodNameColumn,
        professionalOnly: professionalOnly,
      );
}
