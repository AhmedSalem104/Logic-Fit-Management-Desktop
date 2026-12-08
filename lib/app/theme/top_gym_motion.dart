import 'package:flutter/material.dart';

/// Shared timing and easing tokens for Logic Fit interactions.
abstract final class TopGymMotion {
  static const Duration instant = Duration(milliseconds: 120);
  static const Duration hover = Duration(milliseconds: 140);
  static const Duration press = Duration(milliseconds: 120);
  static const Duration micro = Duration(milliseconds: 160);
  static const Duration page = Duration(milliseconds: 280);
  static const Duration routeReveal = Duration(milliseconds: 280);
  static const Duration dialog = Duration(milliseconds: 180);
  static const Duration sidebar = Duration(milliseconds: 280);
  static const Duration selection = Duration(milliseconds: 240);
  static const Duration sidebarContent = Duration(milliseconds: 220);
  static const Duration sidebarLabel = Duration(milliseconds: 150);
  static const Duration loading = Duration(milliseconds: 240);
  static const Duration sidebarHoverEnterDelay = Duration(milliseconds: 120);
  static const Duration sidebarHoverExitDelay = Duration(milliseconds: 220);
  static const Duration toast = Duration(milliseconds: 180);
  static const Duration card = Duration(milliseconds: 200);

  static const Curve enterCurve = Curves.easeOutCubic;
  static const Curve exitCurve = Curves.easeInCubic;
  static const Curve moveCurve = Curves.easeOutCubic;
  static const Curve sidebarCurve = Cubic(.22, 1, .36, 1);
  // A softer start and landing keeps workspace sidebar motion from feeling
  // like a sudden shove while preserving the existing 280ms motion token.
  static const Curve sidebarFlowCurve = Curves.easeInOutCubic;
  static const double pageSlidePixels = 5;
  static const double pageStartOpacity = .65;

  /// Combines the device accessibility preference with the user's local
  /// preference from Settings. All motion should resolve its duration here.
  static bool isReduced(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations == true ||
      TopGymMotionScope.maybeReduceMotionOf(context);

  static Duration duration(BuildContext context, Duration token) =>
      isReduced(context) ? Duration.zero : token;

  static AnimationStyle dialogStyle(BuildContext context) {
    final effective = duration(context, dialog);
    return AnimationStyle(
      duration: effective,
      reverseDuration: effective,
      curve: enterCurve,
      reverseCurve: exitCurve,
    );
  }

  /// Applies the same interaction duration to Material buttons while still
  /// honoring both the OS accessibility setting and the local preference.
  static ThemeData applyToTheme(
    BuildContext context,
    ThemeData theme, {
    bool reduceMotion = false,
  }) {
    final interactionDuration = reduceMotion || isReduced(context)
        ? Duration.zero
        : micro;
    return theme.copyWith(
      filledButtonTheme: FilledButtonThemeData(
        style: (theme.filledButtonTheme.style ?? const ButtonStyle()).copyWith(
          animationDuration: interactionDuration,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: (theme.outlinedButtonTheme.style ?? const ButtonStyle())
            .copyWith(animationDuration: interactionDuration),
      ),
      textButtonTheme: TextButtonThemeData(
        style: (theme.textButtonTheme.style ?? const ButtonStyle()).copyWith(
          animationDuration: interactionDuration,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: (theme.iconButtonTheme.style ?? const ButtonStyle()).copyWith(
          animationDuration: interactionDuration,
        ),
      ),
    );
  }
}

/// Propagates the device-local reduced-motion preference through the app,
/// including routes and dialogs hosted by the root Navigator.
class TopGymMotionScope extends InheritedWidget {
  const TopGymMotionScope({
    super.key,
    required this.reduceMotion,
    required super.child,
  });

  final bool reduceMotion;

  static bool maybeReduceMotionOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<TopGymMotionScope>()
          ?.reduceMotion ??
      false;

  @override
  bool updateShouldNotify(TopGymMotionScope oldWidget) =>
      reduceMotion != oldWidget.reduceMotion;
}

/// Retains route widget state while exposing exactly one page surface.
///
/// The outgoing route is taken offstage in the same build that makes the
/// destination route visible. Only that destination receives the 280ms
/// entrance motion, so route content can never ghost through underneath it.
class TopGymMotionStack extends StatefulWidget {
  const TopGymMotionStack({
    super.key,
    required this.index,
    required this.children,
    this.routeIdentity,
  });

  final int index;
  final List<Widget> children;
  final Object? routeIdentity;

  Object get effectiveRouteIdentity => routeIdentity ?? index;

  @override
  State<TopGymMotionStack> createState() => _TopGymMotionStackState();
}

class _TopGymMotionStackState extends State<TopGymMotionStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curved;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: TopGymMotion.routeReveal,
      value: 1,
    );
    _curved = CurvedAnimation(
      parent: _controller,
      // Match the sidebar's gentler acceleration so selecting a route feels
      // continuous with the active navigation indicator.
      curve: TopGymMotion.sidebarFlowCurve,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = TopGymMotion.isReduced(context);
    if (_reduced == reduced) return;
    _reduced = reduced;
    if (reduced) {
      _controller.stop();
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant TopGymMotionStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.effectiveRouteIdentity != widget.effectiveRouteIdentity) {
      if (_reduced) {
        _controller.stop();
        _controller.value = 1;
      } else {
        // forward(from: 0) cancels an obsolete route animation immediately;
        // the most recently selected route always becomes the only surface.
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeIndex = widget.index.clamp(0, widget.children.length - 1);
    final pages = Stack(
      key: const ValueKey('single-surface-route-stack'),
      fit: StackFit.expand,
      children: [
        for (var index = 0; index < widget.children.length; index++)
          Positioned.fill(
            key: ValueKey('route-surface-$index'),
            child: Offstage(
              key: ValueKey('route-offstage-$index'),
              offstage: index != activeIndex,
              child: IgnorePointer(
                ignoring: index != activeIndex,
                child: ExcludeSemantics(
                  excluding: index != activeIndex,
                  child: TickerMode(
                    enabled: index == activeIndex,
                    child: RepaintBoundary(
                      key: ValueKey('route-content-$index'),
                      child: widget.children[index],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: ClipRect(
        child: AnimatedBuilder(
          key: const ValueKey('fluid-route-entrance'),
          animation: _curved,
          child: pages,
          builder: (context, child) {
            final progress = _reduced ? 1.0 : _curved.value;
            final opacity =
                TopGymMotion.pageStartOpacity +
                (1 - TopGymMotion.pageStartOpacity) * progress;
            return Opacity(
              key: const ValueKey('fluid-route-opacity'),
              opacity: opacity,
              child: Transform.translate(
                key: const ValueKey('fluid-route-translation'),
                offset: Offset(
                  0,
                  TopGymMotion.pageSlidePixels * (1 - progress),
                ),
                transformHitTests: false,
                child: child,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Central showDialog wrapper so modal timing and reduced-motion behavior stay
/// consistent without changing each dialog's domain flow.
Future<T?> showTopGymDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  String? barrierLabel,
  bool useSafeArea = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  Offset? anchorPoint,
  TraversalEdgeBehavior? traversalEdgeBehavior,
  bool fullscreenDialog = false,
  bool? requestFocus,
}) => showDialog<T>(
  context: context,
  builder: builder,
  barrierDismissible: barrierDismissible,
  barrierColor: barrierColor,
  barrierLabel: barrierLabel,
  useSafeArea: useSafeArea,
  useRootNavigator: useRootNavigator,
  routeSettings: routeSettings,
  anchorPoint: anchorPoint,
  traversalEdgeBehavior: traversalEdgeBehavior,
  fullscreenDialog: fullscreenDialog,
  requestFocus: requestFocus,
  animationStyle: TopGymMotion.dialogStyle(context),
);
