import 'dart:io';

import 'package:flutter/services.dart';

Future<void> loadTopGymTestFonts() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    final iconFont = File(
      '$flutterRoot${Platform.pathSeparator}bin${Platform.pathSeparator}'
      'cache${Platform.pathSeparator}artifacts${Platform.pathSeparator}'
      'material_fonts${Platform.pathSeparator}MaterialIcons-Regular.otf',
    );
    if (iconFont.existsSync()) {
      final bytes = iconFont.readAsBytesSync();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)))).load();
    }
  }

  await (FontLoader(
    'Cairo',
  )..addFont(rootBundle.load('assets/fonts/Cairo-Variable.ttf'))).load();
}
