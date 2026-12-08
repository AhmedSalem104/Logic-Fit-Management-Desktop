import 'package:flutter/services.dart';

/// Rejects letters and unsupported punctuation without silently altering paste.
class PhoneInputFormatter extends TextInputFormatter {
  final _allowed = RegExp(r'^[0-9٠-٩۰-۹+\s()\-]*$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!_allowed.hasMatch(newValue.text)) return oldValue;
    final value = newValue.text.trimLeft();
    if (value.contains('+') &&
        (!value.startsWith('+') || '+'.allMatches(value).length != 1)) {
      return oldValue;
    }
    return newValue;
  }
}
