import 'package:flutter/material.dart';
import '../../../app/theme/top_gym_theme.dart';

/// Shared session surfaces use the current club identity in either theme.
class SessionPanel extends StatelessWidget {
  const SessionPanel({super.key, required this.child, this.highlight = false});
  final Widget child;
  final bool highlight;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: highlight ? c.primaryContainer.withValues(alpha: .3) : c.surface,
        borderRadius: BorderRadius.circular(TopGymRadius.large),
        border: Border.all(
          color: highlight ? c.primary.withValues(alpha: .3) : c.outlineVariant,
        ),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

class SessionValue extends StatelessWidget {
  const SessionValue({
    super.key,
    required this.label,
    required this.value,
    this.emphasize = false,
  });
  final String label, value;
  final bool emphasize;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        value,
        style:
            (emphasize
                    ? Theme.of(context).textTheme.titleLarge
                    : Theme.of(context).textTheme.bodyMedium)
                ?.copyWith(fontWeight: FontWeight.w700),
      ),
    ],
  );
}

class SessionBadge extends StatelessWidget {
  const SessionBadge({super.key, required this.label, this.active = true});
  final String label;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active ? c.secondaryContainer : c.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: active ? c.onSecondaryContainer : c.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
