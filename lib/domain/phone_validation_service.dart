/// Shared validation and comparison rules for Egyptian member mobile numbers.
/// Existing stored values are not migrated or rewritten by this service.
class PhoneValidationService {
  const PhoneValidationService._();

  static const requiredMessage = 'رقم الهاتف مطلوب';
  static const charactersMessage = 'رقم الهاتف يجب أن يحتوي على أرقام فقط';
  static const lengthMessage = 'رقم المحمول يجب أن يتكون من 11 رقمًا';
  static const prefixMessage =
      'رقم المحمول يجب أن يبدأ بـ 010 أو 011 أو 012 أو 015';
  static const duplicateMessage = 'رقم الهاتف مسجل بالفعل لعضو آخر';

  static final _allowedCharacters = RegExp(r'^[0-9٠-٩۰-۹+\s()\-]*$');
  static final _egyptianMobile = RegExp(r'^01[0125][0-9]{8}$');

  /// Provides a stable comparison key for historical formatted values too.
  static String normalizeForComparison(String value) {
    final compact = StringBuffer();
    for (final rune in value.runes) {
      if (rune >= 0x30 && rune <= 0x39) {
        compact.writeCharCode(rune);
      } else if (rune >= 0x0660 && rune <= 0x0669) {
        compact.writeCharCode(0x30 + rune - 0x0660);
      } else if (rune >= 0x06f0 && rune <= 0x06f9) {
        compact.writeCharCode(0x30 + rune - 0x06f0);
      } else if (rune == 0x2b && compact.isEmpty) {
        compact.writeCharCode(rune);
      }
    }
    final number = compact.toString();
    if (number.startsWith('+20')) return '0${number.substring(3)}';
    if (number.startsWith('0020')) return '0${number.substring(4)}';
    if (number.startsWith('20') && number.length == 12) {
      return '0${number.substring(2)}';
    }
    return number;
  }

  /// Returns an Arabic validation message, or null when the number is valid.
  static String? validate(String? input) {
    final value = input?.trim() ?? '';
    if (value.isEmpty) return requiredMessage;
    if (!_allowedCharacters.hasMatch(value) ||
        (value.contains('+') &&
            (!value.startsWith('+') || '+'.allMatches(value).length != 1))) {
      return charactersMessage;
    }
    final number = normalizeForComparison(value);
    if (number.length != 11) return lengthMessage;
    if (!_egyptianMobile.hasMatch(number)) return prefixMessage;
    return null;
  }

  static void requireValid(String value) {
    final error = validate(value);
    if (error != null) throw InvalidMemberPhoneException(error);
  }
}

class InvalidMemberPhoneException implements Exception {
  const InvalidMemberPhoneException(this.message);
  final String message;

  @override
  String toString() => message;
}
