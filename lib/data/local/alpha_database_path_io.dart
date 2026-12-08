import 'dart:io';

Future<String> alphaDatabaseFilePath() async {
  final separator = Platform.pathSeparator;
  final directory = Directory(
    '${Directory.systemTemp.path}${separator}top-gym-alpha',
  );
  await directory.create(recursive: true);
  return '${directory.path}${separator}top_gym_alpha.sqlite';
}

/// Isolated clean database for Windows acceptance-test Alpha builds.
Future<String> alphaTestDatabaseFilePath() async {
  final override = Platform.environment['TOP_GYM_ALPHA_TEST_DB_PATH'];
  if (override != null && override.trim().isNotEmpty) {
    final file = File(override).absolute;
    await file.parent.create(recursive: true);
    return file.path;
  }
  final separator = Platform.pathSeparator;
  final directory = Directory(
    '${Directory.systemTemp.path}${separator}top-gym-alpha-test',
  );
  await directory.create(recursive: true);
  return '${directory.path}${separator}top_gym_alpha_test.sqlite';
}
