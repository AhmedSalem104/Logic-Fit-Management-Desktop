import 'package:flutter/material.dart';

import '../theme/top_gym_theme.dart';

/// Groups search, sorting, page-size and record filters into a distinct,
/// responsive workspace toolbar above the table surface.
class WorkspaceListToolbar extends StatelessWidget {
  const WorkspaceListToolbar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final inputShape = OutlineInputBorder(
      borderRadius: BorderRadius.circular(TopGymRadius.medium),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(TopGymRadius.large),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(
            filled: true,
            fillColor: colors.surface,
            border: inputShape,
            enabledBorder: inputShape,
            focusedBorder: inputShape.copyWith(
              borderSide: BorderSide(color: colors.primary, width: 1.5),
            ),
          ),
        ),
        child: child,
      ),
    );
  }
}
