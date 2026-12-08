import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/design_system/formatters/top_gym_display_format.dart';

void main() {
  group('TopGymDisplayFormat', () {
    test(
      'formats currency with grouping, fixed precision, and locale label',
      () {
        expect(
          TopGymDisplayFormat.moneyMinor(8474968, locale: 'en'),
          '\u206684,749.68\u2069 EGP',
        );
        expect(
          TopGymDisplayFormat.moneyMinor(1629000, locale: 'en'),
          '\u206616,290.00\u2069 EGP',
        );
        expect(
          TopGymDisplayFormat.moneyMinor(100000000, locale: 'en'),
          '\u20661,000,000.00\u2069 EGP',
        );
        expect(
          TopGymDisplayFormat.moneyMinor(0, locale: 'en'),
          '\u20660.00\u2069 EGP',
        );
        expect(
          TopGymDisplayFormat.moneyMinor(-1629000, locale: 'ar'),
          '\u2066−16,290.00\u2069 ج.م',
        );
        expect(TopGymDisplayFormat.currencyLabel(locale: 'en'), 'EGP');
        expect(TopGymDisplayFormat.currencyLabel(locale: 'ar'), 'ج.م');
        expect(TopGymDisplayFormat.moneyMinor(null), '—');
      },
    );

    test('groups non-financial values without adding decimal places', () {
      expect(TopGymDisplayFormat.number(1000), '\u20661,000\u2069');
      expect(TopGymDisplayFormat.number(15000), '\u206615,000\u2069');
      expect(TopGymDisplayFormat.number(1000000), '\u20661,000,000\u2069');
      expect(TopGymDisplayFormat.number(12.5), '\u206612.5\u2069');
      expect(TopGymDisplayFormat.number(null), '—');
    });

    test('parses grouped and localized money without changing minor units', () {
      expect(TopGymDisplayFormat.parseMoneyMinor('1,234.56'), 123456);
      expect(TopGymDisplayFormat.parseMoneyMinor('1,234'), 123400);
      expect(TopGymDisplayFormat.parseMoneyMinor('1,5'), 150);
      expect(TopGymDisplayFormat.parseMoneyMinor('١٢٣٤٫٥٦'), 123456);
      expect(TopGymDisplayFormat.parseMoneyMinor('-12.34'), -1234);
      expect(TopGymDisplayFormat.parseMoneyMinor('1.234'), isNull);
      expect(TopGymDisplayFormat.parseMoneyMinor('not money'), isNull);
    });
  });

  group('CurrencyInputFormatter', () {
    const formatter = CurrencyInputFormatter();

    test('groups digits and keeps the caret beside the typed digits', () {
      final appended = formatter.formatEditUpdate(
        const TextEditingValue(text: '123'),
        const TextEditingValue(
          text: '1234.5',
          selection: TextSelection.collapsed(offset: 6),
        ),
      );
      expect(appended.text, '1,234.5');
      expect(appended.selection.extentOffset, appended.text.length);

      final edited = formatter.formatEditUpdate(
        const TextEditingValue(text: '1,234.56'),
        const TextEditingValue(
          text: '12,34.56',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      expect(edited.text, '1,234.56');
      expect(edited.selection.extentOffset, 3);

      final largeValue = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(
          text: '1000000.00',
          selection: TextSelection.collapsed(offset: 10),
        ),
      );
      expect(largeValue.text, '1,000,000.00');
    });
  });
}
