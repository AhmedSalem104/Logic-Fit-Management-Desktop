import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import '../tool/import_training_media.dart' as importer;

void main() {
  final databasePath =
      Platform.environment['LOGIC_FIT_MEDIA_IMPORT_DB']?.trim() ?? '';
  final manifestPath =
      Platform.environment['LOGIC_FIT_MEDIA_IMPORT_MANIFEST']?.trim() ?? '';
  final imageRoot =
      Platform.environment['LOGIC_FIT_MEDIA_IMPORT_IMAGE_ROOT']?.trim() ?? '';

  test(
    'imports reviewed training artwork through the normal Drift transaction path',
    () async {
      expect(databasePath, isNotEmpty);
      expect(manifestPath, isNotEmpty);
      expect(imageRoot, isNotEmpty);
      await importer.main([
        '--db=$databasePath',
        '--manifest=$manifestPath',
        '--image-root=$imageRoot',
      ]);
    },
    timeout: const Timeout(Duration(minutes: 10)),
    skip: databasePath.isEmpty || manifestPath.isEmpty || imageRoot.isEmpty
        ? 'Set LOGIC_FIT_MEDIA_IMPORT_* to a disposable database fixture.'
        : false,
  );
}
