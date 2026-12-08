import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/top_gym_motion.dart';
import '../theme/top_gym_theme.dart';

enum TopGymNotificationType { success, error, warning, info }

/// Shows one compact, accessible notification above the current route.
abstract final class TopGymNotification {
  static final _active = Expando<_NotificationHandle>();
  static bool enabled = true;

  static void show(
    BuildContext context,
    String message, {
    TopGymNotificationType type = TopGymNotificationType.info,
  }) {
    if (!enabled) return;
    final overlay = Overlay.of(context, rootOverlay: true);
    _active[overlay]?.dismiss();
    final handle = _NotificationHandle();
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    final direction = Directionality.of(context);
    final motionDuration = TopGymMotion.duration(context, TopGymMotion.toast);
    final entry = OverlayEntry(
      builder: (_) => _NotificationOverlay(
        message: message,
        type: type,
        theme: theme,
        media: media,
        direction: direction,
        handle: handle,
        motionDuration: motionDuration,
      ),
    );
    handle.entry = entry;
    _active[overlay] = handle;
    overlay.insert(entry);
  }
}

class _NotificationHandle {
  _NotificationHandle();
  OverlayEntry? entry;
  VoidCallback? requestAnimatedDismiss;

  void dismiss() {
    final requestDismiss = requestAnimatedDismiss;
    if (requestDismiss != null) {
      requestDismiss();
      return;
    }
    remove();
  }

  void remove() {
    final current = entry;
    if (current == null) return;
    entry = null;
    // OverlayEntry.remove() also clears its owning OverlayState reference when
    // that overlay has already unmounted. Skipping remove in that case leaves
    // dispose() with an attached entry and triggers an assertion on route/app
    // teardown.
    current.remove();
    current.dispose();
  }
}

class _NotificationOverlay extends StatefulWidget {
  const _NotificationOverlay({
    required this.message,
    required this.type,
    required this.theme,
    required this.media,
    required this.direction,
    required this.handle,
    required this.motionDuration,
  });

  final String message;
  final TopGymNotificationType type;
  final ThemeData theme;
  final MediaQueryData media;
  final TextDirection direction;
  final _NotificationHandle handle;
  final Duration motionDuration;

  @override
  State<_NotificationOverlay> createState() => _NotificationOverlayState();
}

class _NotificationOverlayState extends State<_NotificationOverlay>
    with SingleTickerProviderStateMixin {
  Timer? _timer;
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.motionDuration,
      reverseDuration: widget.motionDuration,
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: TopGymMotion.enterCurve,
      reverseCurve: TopGymMotion.exitCurve,
    );
    _opacity = curved;
    _slide = Tween<Offset>(
      begin: const Offset(-0.025, -0.015),
      end: Offset.zero,
    ).animate(curved);
    widget.handle.requestAnimatedDismiss = _dismissAnimated;
    _controller.forward();
    if (!widget.media.accessibleNavigation) {
      _timer = Timer(
        Duration(seconds: widget.type == TopGymNotificationType.error ? 9 : 6),
        _dismissAnimated,
      );
    }
  }

  void _dismissAnimated() {
    if (_dismissing) return;
    _dismissing = true;
    _timer?.cancel();
    if (widget.motionDuration == Duration.zero) {
      widget.handle.remove();
      return;
    }
    _controller.reverse().whenCompleteOrCancel(widget.handle.remove);
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.handle.requestAnimatedDismiss = null;
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.theme.brightness == Brightness.dark;
    final (color, icon, label) = switch (widget.type) {
      TopGymNotificationType.success => (
        dark ? const Color(0xFF82D8AE) : const Color(0xFF176D47),
        Icons.check_circle_outline_rounded,
        L10n.tr(context, 'success2eb748'),
      ),
      TopGymNotificationType.error => (
        dark ? const Color(0xFFFFABAB) : const Color(0xFFAC3036),
        Icons.error_outline_rounded,
        L10n.tr(context, 'error6a2ef8'),
      ),
      TopGymNotificationType.warning => (
        dark ? const Color(0xFFFFD586) : const Color(0xFF805500),
        Icons.warning_amber_rounded,
        L10n.tr(context, 'noticea44859'),
      ),
      TopGymNotificationType.info => (
        dark ? const Color(0xFFA6C9FF) : const Color(0xFF285FA5),
        Icons.info_outline_rounded,
        L10n.tr(context, 'informationabeb5f'),
      ),
    };
    final maxWidth = math.max(0.0, widget.media.size.width - 32);
    return Positioned(
      top: widget.media.padding.top + 16,
      left: 16,
      child: FadeTransition(
        opacity: _opacity,
        child: SlideTransition(
          position: _slide,
          child: Theme(
            data: widget.theme,
            child: Directionality(
              textDirection: L10n.of(context).direction,
              child: Stack(
                children: [
                  // Notifications are informational, not modal. Their surface
                  // must not intercept navigation or form controls underneath.
                  IgnorePointer(
                    child: Semantics(
                      liveRegion: true,
                      label:
                          '$label: ${L10n.of(context).feedback(widget.message)}',
                      child: Material(
                        key: const ValueKey('top-gym-notification'),
                        color: dark ? TopGymColors.darkElevated : Colors.white,
                        elevation: 6,
                        shadowColor: Colors.black26,
                        borderRadius: BorderRadius.circular(TopGymRadius.large),
                        child: Container(
                          width: math.min(400, maxWidth),
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            12,
                            12,
                            8,
                            12,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: color.withValues(alpha: .7),
                            ),
                            borderRadius: BorderRadius.circular(
                              TopGymRadius.large,
                            ),
                          ),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: math.max(
                                0,
                                math.min(320, widget.media.size.height - 56),
                              ),
                            ),
                            child: SingleChildScrollView(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(icon, color: color, size: 23),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          label,
                                          style: TextStyle(
                                            color: color,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          L10n.of(
                                            context,
                                          ).feedback(widget.message),
                                          style:
                                              widget.theme.textTheme.bodyMedium,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 40, height: 40),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    end: 8,
                    top: 8,
                    child: IconButton(
                      tooltip: L10n.tr(context, 'dismissNotification6f0f58'),
                      onPressed: _dismissAnimated,
                      icon: const Icon(Icons.close_rounded, size: 19),
                      constraints: const BoxConstraints(
                        minHeight: 40,
                        minWidth: 40,
                      ),
                      padding: EdgeInsets.zero,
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
