import 'package:flutter/widgets.dart';

import 'generated/app_localizations.dart';
import 'message_dispatch.g.dart';

/// ARB-backed messages shared by widgets, validation feedback and PDF output.
/// Only application-owned text enters this adapter. Never pass member names,
/// notes, package names, branch names, or other stored user data to [known].
class L10n {
  L10n(String locale) : strings = lookupAppLocalizations(Locale(locale));
  final AppLocalizations strings;
  static final arabic = L10n('ar');
  static final english = L10n('en');

  /// Compatibility for context-free presentation formatters. The application
  /// sets this from the persisted locale. PDF generation uses an explicit
  /// instance, so document language cannot change during asynchronous rendering.
  static L10n current = arabic;
  static void configure(String locale) =>
      current = locale == 'en' ? english : arabic;

  static L10n of(BuildContext context) {
    final value = Localizations.of<AppLocalizations>(context, AppLocalizations);
    if (value != null) return value.localeName == 'en' ? english : arabic;
    // Preserve the Arabic default in standalone component hosts/tests.
    final locale = Localizations.maybeLocaleOf(context);
    return locale?.languageCode == 'en' && (locale?.countryCode ?? '').isEmpty
        ? english
        : arabic;
  }

  bool get isEnglish => strings.localeName == 'en';
  TextDirection get direction =>
      isEnglish ? TextDirection.ltr : TextDirection.rtl;
  String message(String key, [List<Object?> arguments = const []]) =>
      resolveMessage(
        strings,
        key,
        arguments.map((v) => '$v').toList(growable: false),
      );
  static String tr(
    BuildContext context,
    String key, [
    List<Object?> arguments = const [],
  ]) => of(context).message(key, arguments);
  static String t(String key, [List<Object?> arguments = const []]) =>
      current.message(key, arguments);

  /// Compatibility boundary for application labels returned by existing enums
  /// and read-only reports. Exact registered messages only, never arbitrary text.
  String known(String text) {
    if (!isEnglish) return text;
    final key = legacyMessageKeys[text];
    return key == null ? text : message(key);
  }

  String error(Object? error) {
    if (error == null) return '';
    var text = switch (error) {
      StateError e => e.message,
      ArgumentError e => '${e.message}',
      _ => '$error',
    };
    for (final prefix in [
      'Bad state: ',
      'Invalid argument(s): ',
      'Exception: ',
    ]) {
      if (text.startsWith(prefix)) text = text.substring(prefix.length);
    }
    return feedback(text);
  }

  /// Re-render an existing application notification/error after a locale
  /// change. Matching is anchored to reviewed message templates; interpolated
  /// names and other original values are captured and left untouched.
  String feedback(String text) {
    final direct = _feedbackKeys[text];
    if (direct != null) return message(direct);
    for (final item in _feedbackPatterns) {
      final match = item.pattern.firstMatch(text);
      if (match == null) continue;
      final arguments = List<String>.filled(item.argumentOrder.length, '');
      for (var i = 0; i < item.argumentOrder.length; i++) {
        arguments[item.argumentOrder[i]] = match.group(i + 1)!;
      }
      return message(item.key, arguments);
    }
    return text;
  }

  static final _argument = RegExp(r'\{arg(\d+)\}');
  static final _feedbackKeys = <String, String>{
    for (final entry in legacyMessageKeys.entries)
      if (!_argument.hasMatch(entry.key)) ...{
        entry.key: entry.value,
        english.message(entry.value): entry.value,
      },
  };
  static final _feedbackPatterns = _makePatterns();
  static List<_FeedbackPattern> _makePatterns() {
    final result = <_FeedbackPattern>[];
    for (final entry in legacyMessageKeys.entries) {
      final count = _argument.allMatches(entry.key).length;
      if (count == 0) continue;
      final markers = [for (var i = 0; i < count; i++) '{arg$i}'];
      for (final template in [
        entry.key,
        english.message(entry.value, markers),
      ]) {
        var offset = 0;
        final pattern = StringBuffer('^');
        final order = <int>[];
        for (final part in _argument.allMatches(template)) {
          pattern.write(RegExp.escape(template.substring(offset, part.start)));
          pattern.write('(.*?)');
          order.add(int.parse(part[1]!));
          offset = part.end;
        }
        pattern.write(RegExp.escape(template.substring(offset)));
        pattern.write(r'$');
        result.add(
          _FeedbackPattern(
            entry.value,
            RegExp('$pattern', dotAll: true),
            order,
            template.length - count * 6,
          ),
        );
      }
    }
    result.sort((a, b) => b.specificity.compareTo(a.specificity));
    return result;
  }
}

class _FeedbackPattern {
  const _FeedbackPattern(
    this.key,
    this.pattern,
    this.argumentOrder,
    this.specificity,
  );
  final String key;
  final RegExp pattern;
  final List<int> argumentOrder;
  final int specificity;
}
