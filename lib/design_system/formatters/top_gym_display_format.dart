import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Central presentation format preferences for the authenticated desktop app.
/// The domain and stored calendar dates remain unchanged.
abstract final class TopGymDisplayFormat {
  static String datePattern = 'dd/MM/yyyy';
  static bool use24HourTime = true;
  static String locale = 'ar';

  static String currencyLabel({String? locale, String currencyCode = 'EGP'}) {
    final activeLocale = locale ?? TopGymDisplayFormat.locale;
    return switch (currencyCode.toUpperCase()) {
      'EGP' => activeLocale == 'en' ? 'EGP' : 'ج.م',
      _ => currencyCode.toUpperCase(),
    };
  }

  /// Formats stored minor-unit money for display without changing its value.
  /// EGP is the app's configured currency today; callers may pass another
  /// configured code/label without changing the grouping or precision rules.
  static String moneyMinor(
    int? minor, {
    String? locale,
    String currencyCode = 'EGP',
    String? currencyLabel,
    bool isolate = true,
  }) {
    if (minor == null) return '—';
    final activeLocale = locale ?? TopGymDisplayFormat.locale;
    final absolute = minor.abs();
    final amount = _minorAmount(absolute);
    final sign = minor < 0 ? '−' : '';
    final label =
        currencyLabel ??
        TopGymDisplayFormat.currencyLabel(
          locale: activeLocale,
          currencyCode: currencyCode,
        );
    // Isolate the formatted amount so punctuation remains readable in RTL.
    final numeric = isolate ? '\u2066$sign$amount\u2069' : '$sign$amount';
    return '$numeric $label';
  }

  /// A plain major-unit value for editable controls; commas are intentionally
  /// omitted while editing so users can place the caret naturally.
  static String editableMoneyMinor(int? minor) {
    if (minor == null) return '';
    final absolute = minor.abs();
    final sign = minor < 0 ? '-' : '';
    return '$sign${absolute ~/ 100}.${(absolute % 100).toString().padLeft(2, '0')}';
  }

  /// Grouped numeric portion for dense financial chart labels that already
  /// communicate the currency in their legend or surrounding context.
  static String decimalMinor(int? minor) {
    if (minor == null) return '—';
    final absolute = minor.abs();
    final amount = _minorAmount(absolute);
    return '\u2066${minor < 0 ? '−' : ''}$amount\u2069';
  }

  /// Groups a non-financial number without adding unnecessary decimal places.
  static String number(num? value, {String? locale, bool isolate = true}) {
    if (value == null) return '—';
    final pattern = value is int || value == value.roundToDouble()
        ? '#,##0'
        : '#,##0.########';
    final formatted = NumberFormat(pattern, 'en').format(value);
    return isolate ? '\u2066$formatted\u2069' : formatted;
  }

  /// Parses displayed or typed monetary text into minor units. Supports
  /// grouped digits, decimal comma/dot, Arabic and Persian digits, and the
  /// Arabic decimal/group separators without touching business calculations.
  static int? parseMoneyMinor(String input) {
    var value = input.trim();
    if (value.isEmpty) return null;
    for (var digit = 0; digit < 10; digit++) {
      value = value
          .replaceAll(String.fromCharCode(0x660 + digit), '$digit')
          .replaceAll(String.fromCharCode(0x6f0 + digit), '$digit');
    }
    value = value
        .replaceAll('\u066c', ',')
        .replaceAll('\u066b', '.')
        .replaceAll(' ', '')
        .replaceAll('\u00a0', '');
    final sign = value.startsWith('-') ? -1 : 1;
    if (value.startsWith('-')) value = value.substring(1);
    if (value.isEmpty) return null;

    if (value.contains('.')) {
      value = value.replaceAll(',', '');
    } else if (RegExp(r'^\d{1,3}(,\d{3})+$').hasMatch(value)) {
      value = value.replaceAll(',', '');
    } else if (value.contains(',')) {
      final lastComma = value.lastIndexOf(',');
      final fractionalDigits = value.length - lastComma - 1;
      if (fractionalDigits > 0 && fractionalDigits <= 2) {
        value =
            '${value.substring(0, lastComma).replaceAll(',', '')}.${value.substring(lastComma + 1)}';
      } else {
        value = value.replaceAll(',', '');
      }
    }
    final match = RegExp(r'^(\d+)(?:\.(\d{0,2}))?$').firstMatch(value);
    if (match == null) return null;
    final whole = int.tryParse(match.group(1)!);
    final fraction = int.tryParse((match.group(2) ?? '').padRight(2, '0'));
    if (whole == null || fraction == null) return null;
    return sign * (whole * 100 + fraction);
  }

  static TextStyle tabularFigures(TextStyle? base) =>
      (base ?? const TextStyle()).copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static String _minorAmount(int absoluteMinor) {
    final major = NumberFormat('#,##0', 'en').format(absoluteMinor ~/ 100);
    return '$major.${(absoluteMinor % 100).toString().padLeft(2, '0')}';
  }

  static void configure({
    required String date,
    required bool time24Hour,
    required String locale,
  }) {
    datePattern = const {'dd/MM/yyyy', 'yyyy/MM/dd'}.contains(date)
        ? date
        : 'dd/MM/yyyy';
    use24HourTime = time24Hour;
    TopGymDisplayFormat.locale = locale == 'en' ? 'en' : 'ar';
  }

  static String? get _intlLocale => locale == 'en' ? 'en' : null;

  static String date(DateTime value) =>
      DateFormat(datePattern, _intlLocale).format(value);

  static String shortDate(DateTime value) => DateFormat(
    datePattern == 'dd/MM/yyyy' ? 'dd/MM' : 'MM/dd',
    _intlLocale,
  ).format(value);

  static String time(DateTime value) => DateFormat(
    use24HourTime ? 'HH:mm' : 'hh:mm a',
    _intlLocale,
  ).format(value);
}

/// Adds integer grouping while keeping the caret beside the same typed digit.
/// Editing remains numeric and validation can use [parseMoneyMinor].
class CurrencyInputFormatter extends TextInputFormatter {
  const CurrencyInputFormatter({this.fractionDigits = 2});

  final int fractionDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!newValue.composing.isCollapsed) return newValue;
    final originalText = newValue.text;
    var raw = originalText;
    for (var digit = 0; digit < 10; digit++) {
      raw = raw
          .replaceAll(String.fromCharCode(0x660 + digit), '$digit')
          .replaceAll(String.fromCharCode(0x6f0 + digit), '$digit');
    }
    raw = raw.replaceAll('\u066b', '.').replaceAll('\u066c', ',');
    final commasAreGroups =
        raw.contains('.') || RegExp(r'^-?\d{1,3}(,\d{3})+$').hasMatch(raw);
    if (raw.contains('.')) {
      raw = raw.replaceAll(',', '');
    } else if (RegExp(r'^-?\d{1,3}(,\d{3})+$').hasMatch(raw)) {
      raw = raw.replaceAll(',', '');
    } else if (raw.contains(',')) {
      raw = raw.replaceFirst(',', '.').replaceAll(',', '');
    }
    final negative = raw.startsWith('-');
    raw = raw.replaceAll(RegExp(r'[^0-9.,]'), '');
    final decimalIndex = raw.indexOf(RegExp(r'[.,]'));
    var integer = decimalIndex < 0 ? raw : raw.substring(0, decimalIndex);
    var fraction = decimalIndex < 0 ? '' : raw.substring(decimalIndex + 1);
    fraction = fraction.replaceAll(RegExp(r'[^0-9]'), '');
    if (fractionDigits >= 0 && fraction.length > fractionDigits) {
      fraction = fraction.substring(0, fractionDigits);
    }
    integer = integer.replaceAll(RegExp(r'[^0-9]'), '');
    final grouped = integer.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    final hasDecimal = decimalIndex >= 0;
    final formatted =
        '${negative ? '-' : ''}$grouped${hasDecimal ? '.$fraction' : ''}';

    final rawCursor = newValue.selection.extentOffset.clamp(
      0,
      originalText.length,
    );
    var typedCharactersBeforeCursor = 0;
    for (var i = 0; i < rawCursor; i++) {
      final code = originalText.codeUnitAt(i);
      final arabicDigit =
          (code >= 0x660 && code <= 0x669) || (code >= 0x6f0 && code <= 0x6f9);
      final groupingSeparator =
          commasAreGroups && (code == 44 || code == 0x66c);
      if (!groupingSeparator &&
          ((code >= 48 && code <= 57) ||
              arabicDigit ||
              code == 45 ||
              code == 46 ||
              code == 44 ||
              code == 0x66b)) {
        typedCharactersBeforeCursor++;
      }
    }
    var formattedCursor = 0;
    var seen = 0;
    while (formattedCursor < formatted.length &&
        seen < typedCharactersBeforeCursor) {
      if (formatted.codeUnitAt(formattedCursor) != 44) seen++;
      formattedCursor++;
    }
    final cursor = formattedCursor.clamp(0, formatted.length);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }
}
