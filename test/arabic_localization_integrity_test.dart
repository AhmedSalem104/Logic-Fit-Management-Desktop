import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:top_gym_app/l10n/message_dispatch.g.dart';

void main() {
  test('Arabic labels and legacy button mappings remain valid', () {
    final arabic =
        jsonDecode(File('lib/l10n/app_ar.arb').readAsStringSync())
            as Map<String, dynamic>;
    final english =
        jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
            as Map<String, dynamic>;

    expect(arabic.keys.toSet(), english.keys.toSet());
    final damaged = <String>[];
    for (final entry in arabic.entries) {
      if (entry.value is! String || entry.key.startsWith('@')) continue;
      final value = entry.value as String;
      if (RegExp(r'\?{3,}').hasMatch(value) || value.contains('\uFFFD')) {
        damaged.add(entry.key);
      }
    }
    expect(damaged, isEmpty, reason: 'Damaged Arabic messages: $damaged');

    for (final entry in legacyMessageKeys.entries) {
      expect(
        arabic[entry.value],
        entry.key,
        reason: 'Legacy Arabic message must match its authoritative ARB value',
      );
    }

    const visibleLabels = [
      'addMember37be3b',
      'expensesTitle',
      'expenseAdd',
      'expenseEdit',
      'permissionCreateExpense',
    ];
    for (final key in visibleLabels) {
      final arabicText = arabic[key] as String;
      expect(
        RegExp(r'[\u0600-\u06FF]').hasMatch(arabicText),
        isTrue,
        reason: '$key must contain a real Arabic translation',
      );
      expect(L10n.arabic.message(key), arabicText);
      expect(L10n.english.message(key), english[key]);
      if (legacyMessageKeys.containsKey(arabicText)) {
        expect(L10n.english.known(arabicText), english[key]);
      }
    }
  });
}
