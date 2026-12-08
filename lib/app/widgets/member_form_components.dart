import 'package:flutter/material.dart';

/// Shared visual building blocks used by both member registration and edit.
/// Keeping these components common prevents the two workflows drifting apart.
class MemberFormSection extends StatelessWidget {
  const MemberFormSection({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    ),
  );
}

class MemberFormValueField extends StatelessWidget {
  const MemberFormValueField({
    required this.label,
    required this.value,
    required this.icon,
    this.emphasize = false,
    this.helperText,
    super.key,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool emphasize;
  final String? helperText;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      helperText: helperText,
      prefixIcon: Icon(
        icon,
        color: emphasize ? Theme.of(context).colorScheme.primary : null,
      ),
    ),
    child: Text(
      value,
      style: TextStyle(
        fontWeight: emphasize ? FontWeight.w800 : FontWeight.w500,
        color: emphasize ? Theme.of(context).colorScheme.primary : null,
      ),
    ),
  );
}

Widget memberFormResponsiveRow(
  BuildContext context,
  List<Widget> children, {
  double breakpoint = 620,
}) => LayoutBuilder(
  builder: (context, constraints) => constraints.maxWidth < breakpoint
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: 14),
              children[i],
            ],
          ],
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: 14),
              Expanded(child: children[i]),
            ],
          ],
        ),
);
