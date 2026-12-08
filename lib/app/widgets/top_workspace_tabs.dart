import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:flutter/material.dart';

import '../theme/top_gym_motion.dart';

@immutable
class TopWorkspaceDestination {
  const TopWorkspaceDestination({
    required this.id,
    required this.label,
    required this.icon,
    required this.identityColor,
  });
  final String id;
  final String label;
  final IconData icon;
  final Color identityColor;
}

/// A single-row workspace navigator. Destinations that do not fit remain in
/// their original order in the accessible overflow menu.
class TopWorkspaceTabs extends StatelessWidget {
  const TopWorkspaceTabs({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });
  final List<TopWorkspaceDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final style = Theme.of(
        context,
      ).textTheme.labelLarge!.copyWith(fontWeight: FontWeight.w700);
      final widths = destinations.map((destination) {
        final painter = TextPainter(
          text: TextSpan(text: destination.label, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        return painter.width + 46;
      }).toList();
      final allWidth = widths.fold<double>(0, (sum, width) => sum + width + 4);
      final available = constraints.maxWidth;
      var visible = destinations.length;
      if (allWidth > available) {
        visible = 0;
        var used = 0.0;
        for (final width in widths) {
          if (used + width + 4 + 64 > available) break;
          used += width + 4;
          visible++;
        }
      }
      return Container(
        key: const ValueKey('workspace-tabs-surface'),
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < visible; i++) ...[
              _WorkspaceTab(
                key: ValueKey('workspace-tab-${destinations[i].id}'),
                destination: destinations[i],
                selected: selectedIndex == i,
                onTap: () => onSelected(i),
              ),
              const SizedBox(width: 4),
            ],
            if (visible < destinations.length)
              PopupMenuButton<int>(
                key: const ValueKey('workspace-more'),
                tooltip: L10n.tr(context, 'morePages521ba5'),
                onSelected: onSelected,
                itemBuilder: (context) => [
                  for (var i = visible; i < destinations.length; i++)
                    PopupMenuItem<int>(
                      key: ValueKey('workspace-overflow-${destinations[i].id}'),
                      value: i,
                      child: Row(
                        children: [
                          Icon(destinations[i].icon, size: 18),
                          const SizedBox(width: 10),
                          Expanded(child: Text(destinations[i].label)),
                          if (selectedIndex == i)
                            const Icon(Icons.check_rounded, size: 18),
                        ],
                      ),
                    ),
                ],
                child: Container(
                  height: 40,
                  width: 60,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selectedIndex >= visible
                        ? Theme.of(
                            context,
                          ).colorScheme.primary.withValues(alpha: .15)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.more_horiz_rounded, size: 20),
                      SizedBox(width: 2),
                      Icon(Icons.expand_more_rounded, size: 16),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _WorkspaceTab extends StatelessWidget {
  const _WorkspaceTab({
    super.key,
    required this.destination,
    required this.selected,
    required this.onTap,
  });
  final TopWorkspaceDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final duration = TopGymMotion.duration(context, TopGymMotion.micro);
    final foreground = selected
        ? const Color(0xFF211600)
        : theme.colorScheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: Tooltip(
        message: destination.label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            hoverColor: theme.colorScheme.onSurface.withValues(alpha: .06),
            child: AnimatedContainer(
              key: ValueKey('workspace-surface-${destination.id}'),
              duration: duration,
              curve: TopGymMotion.moveCurve,
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                gradient: selected
                    ? const LinearGradient(
                        colors: [Color(0xFFF3B847), Color(0xFFE59500)],
                      )
                    : null,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    destination.icon,
                    key: ValueKey('workspace-icon-${destination.id}'),
                    size: 16,
                    color: foreground,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    destination.label,
                    key: ValueKey('workspace-label-${destination.id}'),
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: foreground,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TopGymPageIdentityScope extends InheritedWidget {
  const TopGymPageIdentityScope({
    super.key,
    required this.color,
    required super.child,
  });
  final Color color;
  static Color? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<TopGymPageIdentityScope>()
      ?.color;
  @override
  bool updateShouldNotify(TopGymPageIdentityScope oldWidget) =>
      color != oldWidget.color;
}
