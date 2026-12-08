DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// Adds calendar months by clipping to the target month's last day.
DateTime addCalendarMonthsClipped(DateTime date, int months) {
  final monthIndex = date.month - 1 + months;
  final year = date.year + monthIndex ~/ 12;
  final month = monthIndex % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, date.day.clamp(1, lastDay));
}

DateTime inclusiveMonthlyEnd(DateTime start) => dateOnly(
  addCalendarMonthsClipped(
    dateOnly(start),
    1,
  ).subtract(const Duration(days: 1)),
);

DateTime membershipEndDateInclusive(
  DateTime start,
  String durationUnit,
  int durationValue,
) {
  if (durationValue <= 0) throw ArgumentError('Duration must be positive.');
  final normalizedStart = dateOnly(start);
  return switch (durationUnit) {
    'days' => normalizedStart.add(Duration(days: durationValue - 1)),
    'months' => dateOnly(
      addCalendarMonthsClipped(
        normalizedStart,
        durationValue,
      ).subtract(const Duration(days: 1)),
    ),
    _ => throw ArgumentError('Duration unit must be days or months.'),
  };
}

DateTime earlyRenewalStart(
  Iterable<DateTime> bookedEndDates,
  DateTime renewalDate,
) {
  final dates = bookedEndDates.map(dateOnly).toList()..sort();
  if (dates.isEmpty) return dateOnly(renewalDate);
  final latest = dates.last;
  return latest.isBefore(dateOnly(renewalDate))
      ? dateOnly(renewalDate)
      : latest.add(const Duration(days: 1));
}

bool rangesOverlap(
  DateTime aStart,
  DateTime aEnd,
  DateTime bStart,
  DateTime bEnd,
) =>
    !dateOnly(aStart).isAfter(dateOnly(bEnd)) &&
    !dateOnly(bStart).isAfter(dateOnly(aEnd));
