import '../../../l10n/logic_fit_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../design_system/formatters/top_gym_display_format.dart';
import '../theme/top_gym_theme.dart';

/// Shared TOP GYM text input used by profile and subscription forms.
/// The app theme supplies Cairo typography, outlined borders and theme colors.
class TopGymTextFormField extends StatelessWidget {
  const TopGymTextFormField({
    super.key,
    this.fieldKey,
    required this.label,
    this.controller,
    this.initialValue,
    this.helperText,
    this.icon,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.autofocus = false,
    this.readOnly = false,
    this.minLines = 1,
    this.maxLines = 1,
    this.alignLabelWithHint = false,
    this.onChanged,
    this.enabled = true,
    this.inputFormatters,
    this.forceErrorText,
    this.autovalidateMode,
    this.currencyAmount = false,
  }) : assert(controller == null || initialValue == null);

  final String label;
  final Key? fieldKey;
  final TextEditingController? controller;
  final String? initialValue;
  final String? helperText;
  final IconData? icon;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool autofocus;
  final bool readOnly;
  final int minLines;
  final int? maxLines;
  final bool alignLabelWithHint;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final List<TextInputFormatter>? inputFormatters;
  final String? forceErrorText;
  final AutovalidateMode? autovalidateMode;
  final bool currencyAmount;

  @override
  Widget build(BuildContext context) => TopGymFormFieldLayout(
    label: label,
    child: TextFormField(
      key: fieldKey,
      controller: controller,
      initialValue: initialValue,
      validator: validator == null
          ? null
          : (value) {
              final error = validator!(value);
              return error == null ? null : L10n.of(context).error(error);
            },
      forceErrorText: forceErrorText == null
          ? null
          : L10n.of(context).error(forceErrorText),
      // FormField retains its last validation message. Localize at render time
      // too, so an already visible error follows an immediate language change.
      errorBuilder: (context, error) => Text(L10n.of(context).feedback(error)),
      inputFormatters: [
        if (currencyAmount) const CurrencyInputFormatter(),
        ...?inputFormatters,
      ],
      autovalidateMode: autovalidateMode,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofocus: autofocus,
      readOnly: readOnly,
      minLines: minLines,
      maxLines: maxLines,
      onChanged: onChanged,
      enabled: enabled,
      decoration: InputDecoration(
        helperText: helperText,
        prefixIcon: icon == null ? null : Icon(icon),
        alignLabelWithHint: alignLabelWithHint,
      ),
    ),
  );
}

/// Shared external-label layout for text inputs, dropdowns, and other form
/// controls. Keeping labels outside the border avoids crowding and clipping
/// across Arabic RTL, English LTR, validation, and larger text scales.
class TopGymFormFieldLayout extends StatelessWidget {
  const TopGymFormFieldLayout({
    super.key,
    required this.label,
    required this.child,
    this.labelStyle,
  });

  final String label;
  final Widget child;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style:
              labelStyle ??
              Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
        ),
        const SizedBox(height: TopGymSpacing.sm),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: TopGymControlSizes.formField,
          ),
          child: child,
        ),
      ],
    ),
  );
}
