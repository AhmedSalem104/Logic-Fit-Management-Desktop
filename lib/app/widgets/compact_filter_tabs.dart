import 'package:flutter/material.dart';

import '../localization/top_gym_text.dart';
import '../theme/top_gym_theme.dart';

class FilterTabOption<T> {
  const FilterTabOption({required this.value, required this.label});

  final T value;
  final String label;
}

/// A compact, horizontally scrollable filter control for record lists.
class CompactFilterTabs<T> extends StatelessWidget {
  const CompactFilterTabs({
    super.key,
    required this.options,
    required this.selectedValue,
    required this.onChanged,
  });

  final List<FilterTabOption<T>> options;
  final T selectedValue;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 42,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var index = 0; index < options.length; index++) ...[
              if (index > 0) const SizedBox(width: 6),
              ChoiceChip(
                mouseCursor: WidgetStateMouseCursor.clickable,
                label: Text(topGymKnownText(context, options[index].label)),
                selected: options[index].value == selectedValue,
                onSelected: (_) => onChanged(options[index].value),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: options[index].value == selectedValue
                      ? colors.onPrimary
                      : colors.onSurfaceVariant,
                ),
                selectedColor: colors.primary,
                backgroundColor: colors.surfaceContainerHighest.withValues(
                  alpha: .44,
                ),
                side: BorderSide(
                  color: options[index].value == selectedValue
                      ? colors.primary
                      : colors.outlineVariant,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(TopGymRadius.medium),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
