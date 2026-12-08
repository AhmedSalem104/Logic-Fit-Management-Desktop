import 'dart:io';

import 'package:flutter/material.dart';

Widget localAvatarImage(String path, double size, Widget fallback) =>
    Image.file(
      File(path),
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
