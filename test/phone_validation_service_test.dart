import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/app/widgets/phone_input_formatter.dart';
import 'package:top_gym_app/domain/phone_validation_service.dart';

void main() {
  test('accepts Egyptian mobile numbers and normalizes equivalent forms', () {
    for (final value in [
      '01012345678',
      '01112345678',
      '01212345678',
      '01512345678',
      '٠١٠ ١٢٣٤ ٥٦٧٨',
      '۰۱۰-۱۲۳۴-۵۶۷۸',
      '+20 10 1234 5678',
      '00201012345678',
      '201012345678',
    ]) {
      expect(PhoneValidationService.validate(value), isNull, reason: value);
    }
    expect(
      PhoneValidationService.normalizeForComparison('٠١٠ ١٢٣٤ ٥٦٧٨'),
      '01012345678',
    );
    expect(
      PhoneValidationService.normalizeForComparison('+20 10 1234 5678'),
      '01012345678',
    );
  });

  test('rejects blank, letters, wrong length, prefix, and foreign phones', () {
    expect(
      PhoneValidationService.validate(''),
      PhoneValidationService.requiredMessage,
    );
    expect(
      PhoneValidationService.validate('010abc12345678'),
      PhoneValidationService.charactersMessage,
    );
    expect(
      PhoneValidationService.validate('010123'),
      PhoneValidationService.lengthMessage,
    );
    expect(
      PhoneValidationService.validate('010123456789'),
      PhoneValidationService.lengthMessage,
    );
    expect(
      PhoneValidationService.validate('01312345678'),
      PhoneValidationService.prefixMessage,
    );
    expect(PhoneValidationService.validate('+966501234567'), isNotNull);
    expect(
      PhoneValidationService.validate('010+12345678'),
      PhoneValidationService.charactersMessage,
    );
  });

  test('input formatter rejects letters and keeps Arabic digits and +20', () {
    final formatter = PhoneInputFormatter();
    const old = TextEditingValue(text: '010');
    expect(
      formatter.formatEditUpdate(old, const TextEditingValue(text: '010a')),
      old,
    );
    expect(
      formatter.formatEditUpdate(
        old,
        const TextEditingValue(text: '01012345678x'),
      ),
      old,
    );
    expect(
      formatter
          .formatEditUpdate(old, const TextEditingValue(text: '٠١٠١٢٣٤٥٦٧٨'))
          .text,
      '٠١٠١٢٣٤٥٦٧٨',
    );
    expect(
      formatter
          .formatEditUpdate(
            old,
            const TextEditingValue(text: '+20 10 1234 5678'),
          )
          .text,
      '+20 10 1234 5678',
    );
  });
}
