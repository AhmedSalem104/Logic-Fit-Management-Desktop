import 'package:flutter/material.dart';

import '../localization/top_gym_text.dart';

/// Keeps the label and Flutter's heading row centered within the entire cell.
DataColumn topGymTableColumn(
  String title, {
  TableColumnWidth? columnWidth,
  BuildContext? context,
}) => DataColumn(
  columnWidth: columnWidth,
  headingRowAlignment: MainAxisAlignment.center,
  label: Center(
    child: Text(
      context == null ? title : topGymKnownText(context, title),
      textAlign: TextAlign.center,
    ),
  ),
);
