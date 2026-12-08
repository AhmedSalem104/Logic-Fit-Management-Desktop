import 'package:flutter/material.dart';

import '../localization/top_gym_text.dart';
import 'top_workspace_tabs.dart';

/// Keeps page identity and page actions readable when the workspace narrows.
class WorkspacePageHeading extends StatelessWidget {
  const WorkspacePageHeading({
    super.key,
    required this.title,
    required this.subtitle,
    this.titleKey,
    this.actions = const [],
    this.dense = false,
  });

  final String title;
  final String subtitle;
  final Key? titleKey;
  final List<Widget> actions;
  final bool dense;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 760;
      final stacked = constraints.maxWidth < 480;
      final heading = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            topGymKnownText(context, title),
            key: titleKey,
            maxLines: compact ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontSize: dense ? (compact ? 20 : 24) : (compact ? 23 : 28),
              fontWeight: FontWeight.w800,
              color: TopGymPageIdentityScope.maybeOf(context),
            ),
          ),
          SizedBox(height: dense ? 3 : 5),
          Text(
            topGymKnownText(context, subtitle),
            maxLines: compact ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style:
                (dense
                        ? Theme.of(context).textTheme.bodySmall
                        : Theme.of(context).textTheme.bodyMedium)
                    ?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
          ),
        ],
      );
      if (actions.isEmpty) return heading;
      final actionRow = Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: actions,
      );
      if (stacked) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading,
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: actionRow,
            ),
          ],
        );
      }
      return Row(
        children: [
          Expanded(child: heading),
          const SizedBox(width: 16),
          Flexible(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: actionRow,
            ),
          ),
        ],
      );
    },
  );
}

class WorkspaceAddButton extends StatelessWidget {
  const WorkspaceAddButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.add_rounded,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onPressed,
    icon: Icon(icon, size: 22),
    label: Text(topGymKnownText(context, label)),
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 50),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 20),
      textStyle: Theme.of(
        context,
      ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
    ),
  );
}
