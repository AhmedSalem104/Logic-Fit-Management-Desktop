import 'package:flutter/material.dart';
import '../theme/top_gym_motion.dart';
import '../theme/top_gym_theme.dart';

/// Shared physical ordering keeps the thumb continuous even when AR/EN flips
/// the application's reading direction. Text/icon semantics remain localized.
class WorkspaceSlidingToggle extends StatelessWidget {
  const WorkspaceSlidingToggle({
    super.key,
    required this.id,
    required this.selectedIndex,
    required this.children,
  });
  final String id;
  final int selectedIndex;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const extent = TopGymShellMetrics.headerActionSize;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        width: extent * children.length,
        height: extent,
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: .04),
          borderRadius: BorderRadius.circular(TopGymRadius.modal),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: AnimatedAlign(
                  key: ValueKey('$id-thumb-position'),
                  duration: TopGymMotion.duration(
                    context,
                    TopGymMotion.selection,
                  ),
                  curve: TopGymMotion.sidebarCurve,
                  alignment: Alignment(
                    -1 + 2 * selectedIndex / (children.length - 1),
                    0,
                  ),
                  child: SizedBox(
                    width: extent - 6,
                    height: extent - 6,
                    child: DecoratedBox(
                      key: ValueKey('$id-thumb'),
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(TopGymRadius.modal),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [for (final child in children) Expanded(child: child)],
            ),
          ],
        ),
      ),
    );
  }
}
