import 'package:flutter/material.dart';
import '../theme/top_gym_theme.dart';

/// Keep the native range-picker behavior inside a bounded desktop dialog.
/// Narrow windows retain safe margins and the picker keeps its own scrolling.
Future<DateTimeRange?> showTopGymDateRangePicker({
  required BuildContext context,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTimeRange? initialDateRange,
}) => showDateRangePicker(
  context: context,
  firstDate: firstDate,
  lastDate: lastDate,
  initialDateRange: initialDateRange,
  builder: (context, child) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(TopGymSpacing.xl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 620),
          child: ClipRRect(
            key: const ValueKey('compact-date-range-dialog'),
            borderRadius: BorderRadius.circular(TopGymRadius.modal),
            child: child!,
          ),
        ),
      ),
    ),
  ),
);
