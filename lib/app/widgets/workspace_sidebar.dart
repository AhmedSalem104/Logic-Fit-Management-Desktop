import 'dart:async';
import 'dart:convert';
import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;

import '../../domain/app_brand.dart';
import '../localization/top_gym_text.dart';
import '../navigation/app_route_registry.dart';
import '../navigation/assistant_action_registry.dart';
import '../navigation/assistant_conversation_store.dart';
import '../navigation/assistant_local_preferences.dart';
import '../navigation/navigation_service.dart';
import '../navigation/guided_workflow_engine.dart';
import '../theme/top_gym_motion.dart';
import '../theme/top_gym_theme.dart';
import 'assistant_workspace.dart';

/// One persistent sidebar for all routes. Geometry is driven by one progress
/// value; icons never get replaced and section slots never collapse vertically.
class WorkspaceSidebar extends StatelessWidget {
  const WorkspaceSidebar({
    super.key,
    required this.collapsed,
    required this.pinned,
    required this.clubName,
    required this.sidebarColor,
    required this.primaryColor,
    required this.secondaryColor,
    required this.activeSection,
    required this.onTogglePinned,
    required this.onSelect,
    required this.permissions,
    this.onOpenAssistant,
    this.onOpenSearch,
    this.onOpenQuickCreate,
    this.onToggleFocusMode,
    this.expandedWidth = 270,
    this.favoriteRouteIds = const [],
    this.compactMode = false,
    this.showFavorites = true,
    this.onVisited,
    this.onReorderFavorites,
    this.showAssistantEntry = true,
    this.syncStatusLabel,
    this.pendingSyncOperations,
    this.onOpenSyncStatus,
    this.collapsedGroupIds = const [],
    this.onToggleGroup,
  });
  final bool collapsed;
  final bool pinned;
  final String clubName;
  final int sidebarColor;
  final int primaryColor;
  final int secondaryColor;
  final String activeSection;
  final VoidCallback onTogglePinned;
  final ValueChanged<String> onSelect;
  final Set<String> permissions;
  final VoidCallback? onOpenAssistant;
  final VoidCallback? onOpenSearch;
  final VoidCallback? onOpenQuickCreate;
  final VoidCallback? onToggleFocusMode;
  final double expandedWidth;
  final List<String> favoriteRouteIds;
  final bool compactMode;
  final bool showFavorites;
  final ValueChanged<String>? onVisited;
  final void Function(int oldIndex, int newIndex)? onReorderFavorites;
  final bool showAssistantEntry;
  final String? syncStatusLabel;
  final int? pendingSyncOperations;
  final VoidCallback? onOpenSyncStatus;
  final List<String> collapsedGroupIds;
  final void Function(String groupId, bool expanded)? onToggleGroup;

  @override
  Widget build(BuildContext context) {
    final primary = Color(primaryColor);
    final base = sidebarColor == 0
        ? TopGymColors.sidebarNavy
        : Color(sidebarColor);
    final foreground = base.computeLuminance() > .48
        ? TopGymColors.lightText
        : TopGymColors.darkText;
    final scheme = Theme.of(context).colorScheme.copyWith(
      surface: base,
      onSurface: foreground,
      onSurfaceVariant: foreground.withValues(alpha: .76),
      primary: primary,
      outlineVariant: foreground.withValues(alpha: .13),
    );
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final normalRowHeight = math.max(
      TopGymShellMetrics.sidebarItemHeight,
      TopGymTypography.sidebarItem.fontSize! *
              TopGymTypography.sidebarItem.height! *
              scale +
          16,
    );
    final rowHeight = math.max(
      TopGymShellMetrics.sidebarItemHeight - 2,
      normalRowHeight - (compactMode ? 6 : 0),
    );
    final sectionHeight = math.max(
      TopGymShellMetrics.sidebarSectionHeight,
      TopGymTypography.sidebarSection.fontSize! *
              TopGymTypography.sidebarSection.height! *
              scale +
          24,
    );
    final menuEntries = <_SidebarMenuEntry>[
      if (showFavorites && favoriteRouteIds.isNotEmpty) ...[
        const _SidebarMenuEntry.section(
          'sidebar-favorites-section',
          'favorites',
        ),
        for (final id in _validRouteIds(favoriteRouteIds))
          _SidebarMenuEntry.route(
            id,
            instanceId: 'favorite-${id.name}',
            selectionEligible: false,
          ),
      ],
      for (final group in NavigationGroupId.values) ...[
        _SidebarMenuEntry.groupSection(
          group.sectionId,
          group.labelKey,
          group.groupKey,
        ),
        for (final route in AppRouteRegistry.inGroup(group))
          _SidebarMenuEntry.route(route.id),
      ],
    ];
    return Theme(
      data: Theme.of(context).copyWith(colorScheme: scheme),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: collapsed ? 0 : 1, end: collapsed ? 0 : 1),
        duration: TopGymMotion.duration(context, TopGymMotion.sidebar),
        curve: TopGymMotion.sidebarFlowCurve,
        builder: (context, progress, _) {
          final textOpacity = ((progress - .30) / .55).clamp(0.0, 1.0);
          Widget section(
            String id,
            String labelKey, {
            String? groupId,
            bool isExpanded = true,
          }) => SizedBox(
            key: ValueKey('$id-slot'),
            height: sectionHeight,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: groupId == null
                    ? null
                    : () => onToggleGroup?.call(groupId, !isExpanded),
                mouseCursor: groupId == null
                    ? MouseCursor.defer
                    : SystemMouseCursors.click,
                child: Stack(
                  children: [
                    PositionedDirectional(
                      start: 14,
                      end: 14,
                      bottom: 7,
                      child: _SidebarLabel(
                        opacity: textOpacity,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: IntrinsicWidth(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  id == 'sidebar-favorites-section'
                                      ? (topGymIsEnglish(context)
                                            ? 'Favorites'
                                            : 'المفضلة')
                                      : L10n.tr(context, labelKey),
                                  maxLines: 1,
                                  style: TopGymTypography.sidebarSection
                                      .copyWith(color: scheme.onSurfaceVariant),
                                ),
                                const SizedBox(height: 5),
                                DecoratedBox(
                                  key: ValueKey('$id-accent'),
                                  decoration: BoxDecoration(
                                    color: primary.withValues(alpha: .8),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                  child: const SizedBox(height: 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (progress < 1)
                      PositionedDirectional(
                        start: 18,
                        end: 18,
                        bottom: 8,
                        child: Opacity(
                          opacity: 1 - progress,
                          child: Divider(
                            height: 1,
                            color: scheme.outlineVariant,
                          ),
                        ),
                      ),
                    if (groupId != null && textOpacity > .4)
                      PositionedDirectional(
                        end: 12,
                        top: 3,
                        child: Icon(
                          isExpanded
                              ? Icons.keyboard_arrow_down_rounded
                              : Icons.keyboard_arrow_left_rounded,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
          Widget item(_SidebarMenuEntry entry, {bool favorite = false}) {
            final id = entry.routeId!;
            final route = AppRouteRegistry.of(id);
            if (!permissions.contains(route.permissionCode)) {
              return const SizedBox.shrink();
            }
            return _StableSidebarItem(
              id: entry.instanceId ?? route.sidebarKey,
              label: topGymRouteLabel(context, route.sidebarKey),
              icon: route.icon,
              selected:
                  entry.selectionEligible && activeSection == route.sidebarKey,
              opacity: textOpacity,
              height: rowHeight,
              dragHandle: favorite,
              onTap: () {
                onSelect(route.sidebarKey);
                onVisited?.call(route.id.name);
              },
            );
          }

          final authorizedEntries = menuEntries
              .where((entry) {
                if (entry.routeId == null &&
                    entry.id == 'sidebar-favorites-section' &&
                    _validRouteIds(favoriteRouteIds)
                        .where(
                          (id) => permissions.contains(
                            AppRouteRegistry.of(id).permissionCode,
                          ),
                        )
                        .isEmpty) {
                  return false;
                }
                if (entry.isSection) {
                  return true;
                }
                return permissions.contains(
                  AppRouteRegistry.of(entry.routeId!).permissionCode,
                );
              })
              .toList(growable: false);
          final visibleEntries = <_SidebarMenuEntry>[];
          var groupExpanded = true;
          for (final entry in authorizedEntries) {
            if (entry.isSection) {
              groupExpanded =
                  entry.groupId == null ||
                  !collapsedGroupIds.contains(entry.groupId);
              visibleEntries.add(entry);
            } else if (groupExpanded) {
              visibleEntries.add(entry);
            }
          }
          double? selectedTop;
          var menuHeight = 0.0;
          for (final entry in visibleEntries) {
            if (entry.isSection) {
              menuHeight += sectionHeight;
            } else {
              if (entry.selectionEligible &&
                  entry.navigationKey == activeSection) {
                selectedTop = menuHeight;
              }
              menuHeight += rowHeight + TopGymShellMetrics.sidebarItemBottomGap;
            }
          }

          final menuChildren = <Widget>[];
          for (var index = 0; index < visibleEntries.length; index++) {
            final entry = visibleEntries[index];
            if (!entry.isSection) {
              menuChildren.add(item(entry));
              continue;
            }

            menuChildren.add(
              section(
                entry.id,
                entry.labelKey,
                groupId: entry.groupId,
                isExpanded:
                    entry.groupId == null ||
                    !collapsedGroupIds.contains(entry.groupId),
              ),
            );
            if (entry.id != 'sidebar-favorites-section') continue;

            final favoriteEntries = <_SidebarMenuEntry>[];
            var cursor = index + 1;
            while (cursor < visibleEntries.length &&
                !visibleEntries[cursor].isSection &&
                visibleEntries[cursor].instanceId?.startsWith('favorite-') ==
                    true) {
              favoriteEntries.add(visibleEntries[cursor]);
              cursor++;
            }
            if (favoriteEntries.isEmpty) continue;
            if (onReorderFavorites == null || favoriteEntries.length < 2) {
              menuChildren.addAll([
                for (final favorite in favoriteEntries)
                  item(favorite, favorite: true),
              ]);
            } else {
              final itemExtent =
                  rowHeight + TopGymShellMetrics.sidebarItemBottomGap;
              menuChildren.add(
                SizedBox(
                  key: const ValueKey('sidebar-favorites-reorder-region'),
                  height: itemExtent * favoriteEntries.length,
                  child: ReorderableListView.builder(
                    key: const ValueKey('sidebar-favorites-reorder'),
                    itemCount: favoriteEntries.length,
                    itemExtent: itemExtent,
                    shrinkWrap: true,
                    primary: false,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    onReorderItem: onReorderFavorites,
                    itemBuilder: (context, favoriteIndex) {
                      final favorite = favoriteEntries[favoriteIndex];
                      final route = AppRouteRegistry.of(favorite.routeId!);
                      return ReorderableDragStartListener(
                        key: ValueKey('sidebar-favorite-drag-${route.id.name}'),
                        index: favoriteIndex,
                        child: item(favorite, favorite: true),
                      );
                    },
                  ),
                ),
              );
            }
            index = cursor - 1;
          }

          return Container(
            key: const ValueKey('primary-sidebar-width'),
            width:
                TopGymShellMetrics.sidebarCollapsedWidth +
                progress *
                    (expandedWidth - TopGymShellMetrics.sidebarCollapsedWidth),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(base, Colors.white, .035)!,
                  base,
                  Color.lerp(base, Colors.black, .22)!,
                ],
              ),
              border: BorderDirectional(
                end: BorderSide(color: scheme.outlineVariant),
              ),
            ),
            child: ClipRect(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        key: const ValueKey('sidebar-wave-layer'),
                        painter: _SidebarWavePainter(
                          accent: Color(secondaryColor),
                        ),
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        key: const ValueKey('sidebar-brand-header'),
                        height: TopGymShellMetrics.appBarHeightForTextScale(
                          scale,
                        ),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: scheme.outlineVariant),
                          ),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            PositionedDirectional(
                              start: 12,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  TopGymRadius.small,
                                ),
                                child: Image.asset(
                                  'assets/branding/logic_fit_app_icon.png',
                                  key: const ValueKey('sidebar-brand-logo'),
                                  width: TopGymShellMetrics.sidebarLogoSize,
                                  height: TopGymShellMetrics.sidebarLogoSize,
                                ),
                              ),
                            ),
                            PositionedDirectional(
                              start: 52,
                              width: 164,
                              child: _SidebarLabel(
                                opacity: textOpacity,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppBrand.name,
                                      maxLines: 1,
                                      style: TopGymTypography.sidebarBrand
                                          .copyWith(color: foreground),
                                    ),
                                    if (clubName.trim() != AppBrand.name)
                                      Text(
                                        clubName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TopGymTypography.sidebarClub
                                            .copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            PositionedDirectional(
                              end: 36,
                              child: IconButton(
                                key: const ValueKey('sidebar-focus-mode'),
                                tooltip: topGymIsEnglish(context)
                                    ? 'Focus mode'
                                    : 'وضع التركيز',
                                onPressed: onToggleFocusMode,
                                constraints: const BoxConstraints.tightFor(
                                  width: 34,
                                  height: 34,
                                ),
                                padding: EdgeInsets.zero,
                                icon: const Icon(
                                  Icons.center_focus_strong_rounded,
                                  size: 18,
                                ),
                              ),
                            ),
                            PositionedDirectional(
                              end: 0,
                              child: IconButton(
                                key: const ValueKey('sidebar-pin-toggle'),
                                tooltip: pinned
                                    ? L10n.tr(context, 'unpinSidebar2ea509')
                                    : L10n.tr(context, 'pinSidebarOpenef748e'),
                                onPressed: onTogglePinned,
                                constraints: const BoxConstraints.tightFor(
                                  width: 36,
                                  height: 36,
                                ),
                                padding: EdgeInsets.zero,
                                icon: Icon(
                                  pinned
                                      ? Icons.push_pin_rounded
                                      : Icons.push_pin_outlined,
                                  size: TopGymShellMetrics.headerIconSize,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          key: const PageStorageKey('workspace-sidebar-scroll'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: TopGymShellMetrics.sidebarContentInset,
                            vertical: 4,
                          ),
                          child: SizedBox(
                            width: double.infinity,
                            height: menuHeight,
                            child: Stack(
                              children: [
                                if (selectedTop != null)
                                  AnimatedPositionedDirectional(
                                    key: const ValueKey(
                                      'sidebar-shared-selection-indicator',
                                    ),
                                    start: 0,
                                    end: 0,
                                    top: selectedTop,
                                    duration: TopGymMotion.duration(
                                      context,
                                      TopGymMotion.selection,
                                    ),
                                    curve: TopGymMotion.sidebarFlowCurve,
                                    child: _SidebarSelectionSurface(
                                      height: rowHeight,
                                      color: scheme.primary,
                                      markerColor: scheme.onPrimary,
                                    ),
                                  ),
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: menuChildren,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 2,
                          children: [
                            IconButton(
                              key: const ValueKey('sidebar-quick-create'),
                              tooltip: topGymIsEnglish(context)
                                  ? 'Quick create'
                                  : 'إنشاء سريع',
                              onPressed: onOpenQuickCreate,
                              constraints: const BoxConstraints.tightFor(
                                width: 36,
                                height: 36,
                              ),
                              padding: EdgeInsets.zero,
                              icon: const Icon(
                                Icons.add_circle_outline_rounded,
                              ),
                            ),
                            IconButton(
                              key: const ValueKey('sidebar-command-search'),
                              tooltip: topGymIsEnglish(context)
                                  ? 'Search and commands (Ctrl+K)'
                                  : 'البحث والأوامر (Ctrl+K)',
                              onPressed: onOpenSearch,
                              constraints: const BoxConstraints.tightFor(
                                width: 36,
                                height: 36,
                              ),
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.search_rounded),
                            ),
                            if (showAssistantEntry)
                              IconButton(
                                key: const ValueKey('sidebar-assistant-entry'),
                                tooltip: topGymIsEnglish(context)
                                    ? 'Logic Fit Assistant'
                                    : 'مساعد Logic Fit',
                                onPressed: onOpenAssistant,
                                constraints: const BoxConstraints.tightFor(
                                  width: 36,
                                  height: 36,
                                ),
                                padding: EdgeInsets.zero,
                                icon: const Icon(Icons.auto_awesome_rounded),
                              ),
                          ],
                        ),
                      ),
                      if (syncStatusLabel != null && onOpenSyncStatus != null)
                        Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            8,
                            0,
                            8,
                            8,
                          ),
                          child: Tooltip(
                            message: syncStatusLabel!,
                            child: InkWell(
                              key: const ValueKey('sidebar-sync-status'),
                              borderRadius: BorderRadius.circular(10),
                              onTap: onOpenSyncStatus,
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.sync_rounded,
                                      size: 18,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _SidebarLabel(
                                        opacity: textOpacity,
                                        child: Text(
                                          syncStatusLabel!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelMedium
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ),
                                    if (textOpacity > .5 &&
                                        pendingSyncOperations != null &&
                                        pendingSyncOperations! > 0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: scheme.primary.withValues(
                                            alpha: .16,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          '$pendingSyncOperations',
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                color: scheme.onSurface,
                                              ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Labels retain a full expanded canvas behind a clip. No threshold switches,
/// repeated ellipsis reflow, or icon cross-fades during width interpolation.
class _SidebarLabel extends StatelessWidget {
  const _SidebarLabel({required this.opacity, required this.child});
  final double opacity;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    final inlineSign = direction == TextDirection.rtl ? 1.0 : -1.0;
    final offset = Offset(inlineSign * 5 * (1 - opacity), 0);
    return ExcludeSemantics(
      excluding: opacity == 0,
      child: ClipRect(
        child: OverflowBox(
          fit: OverflowBoxFit.deferToChild,
          alignment: AlignmentDirectional.centerStart,
          minWidth: 164,
          maxWidth: 164,
          child: Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: offset,
              transformHitTests: false,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarMenuEntry {
  const _SidebarMenuEntry.section(this.id, this.labelKey)
    : routeId = null,
      instanceId = null,
      selectionEligible = false,
      groupId = null;

  const _SidebarMenuEntry.groupSection(this.id, this.labelKey, this.groupId)
    : routeId = null,
      instanceId = null,
      selectionEligible = false;

  const _SidebarMenuEntry.route(
    this.routeId, {
    this.instanceId,
    this.selectionEligible = true,
  }) : id = '',
       labelKey = '',
       groupId = null;

  final String id;
  final String labelKey;
  final AppRouteId? routeId;
  final String? instanceId;
  final bool selectionEligible;
  final String? groupId;
  String? get navigationKey =>
      routeId == null ? null : AppRouteRegistry.of(routeId!).sidebarKey;
  bool get isSection => routeId == null;
}

List<AppRouteId> _validRouteIds(List<String> ids) {
  final routes = <AppRouteId>[];
  for (final id in ids) {
    try {
      routes.add(AppRouteId.values.byName(id));
    } on ArgumentError {
      // Obsolete per-user navigation preferences are safely ignored.
    }
  }
  return routes;
}

class _SidebarSelectionSurface extends StatelessWidget {
  const _SidebarSelectionSurface({
    required this.height,
    required this.color,
    required this.markerColor,
  });

  final double height;
  final Color color;
  final Color markerColor;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            end: 0,
            top: height * .24,
            bottom: height * .24,
            child: DecoratedBox(
              key: const ValueKey('sidebar-shared-side-marker'),
              decoration: BoxDecoration(
                color: markerColor.withValues(alpha: .92),
                borderRadius: BorderRadius.circular(3),
              ),
              child: const SizedBox(width: 3),
            ),
          ),
        ],
      ),
    ),
  );
}

class _StableSidebarItem extends StatelessWidget {
  const _StableSidebarItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.selected,
    required this.opacity,
    required this.height,
    required this.onTap,
    this.dragHandle = false,
  });
  final String id;
  final String label;
  final IconData icon;
  final bool selected;
  final double opacity;
  final double height;
  final VoidCallback onTap;
  final bool dragHandle;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: selected ? 1 : 0, end: selected ? 1 : 0),
    duration: TopGymMotion.duration(context, TopGymMotion.selection),
    curve: Curves.easeInOutCubic,
    builder: (context, selectedProgress, _) {
      final colors = Theme.of(context).colorScheme;
      final foreground = Color.lerp(
        colors.onSurfaceVariant,
        colors.onPrimary,
        selectedProgress,
      )!;
      final weight = selectedProgress >= .5 ? FontWeight.w700 : FontWeight.w500;
      return Padding(
        padding: const EdgeInsets.only(
          bottom: TopGymShellMetrics.sidebarItemBottomGap,
        ),
        child: Semantics(
          key: ValueKey('sidebar-semantic-$id'),
          button: true,
          selected: selected,
          label: label,
          excludeSemantics: true,
          child: Tooltip(
            message: label,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey('workspace-tab-$id'),
                onTap: onTap,
                mouseCursor: SystemMouseCursors.click,
                borderRadius: BorderRadius.circular(TopGymRadius.medium),
                hoverColor: colors.onSurface.withValues(alpha: .06),
                child: SizedBox(
                  height: height,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PositionedDirectional(
                        start: TopGymShellMetrics.sidebarIconLeading,
                        child: Icon(
                          icon,
                          key: ValueKey('sidebar-icon-$id'),
                          size: TopGymShellMetrics.sidebarIconSize,
                          color: foreground,
                        ),
                      ),
                      PositionedDirectional(
                        start: TopGymShellMetrics.sidebarLabelLeading,
                        width: 164,
                        child: _SidebarLabel(
                          opacity: opacity,
                          child: Text(
                            label,
                            key: ValueKey('workspace-label-$id'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TopGymTypography.sidebarItem.copyWith(
                              color: foreground,
                              fontWeight: weight,
                            ),
                          ),
                        ),
                      ),
                      if (dragHandle)
                        PositionedDirectional(
                          end: 8,
                          child: Opacity(
                            opacity: opacity.clamp(.35, .8),
                            child: const Icon(
                              Icons.drag_indicator_rounded,
                              key: ValueKey('sidebar-favorite-drag-handle'),
                              size: 18,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _SidebarWavePainter extends CustomPainter {
  const _SidebarWavePainter({required this.accent});
  final Color accent;
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height * .8)
      ..cubicTo(
        size.width * .3,
        size.height * .7,
        size.width * .7,
        size.height * .9,
        size.width,
        size.height * .78,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = accent.withValues(alpha: .035));
  }

  @override
  bool shouldRepaint(covariant _SidebarWavePainter oldDelegate) =>
      oldDelegate.accent != accent;
}

/// Owns sidebar hover/pin motion independently from the workspace page tree.
/// Temporary hover expansion is an overlay; only an explicit pin changes the
/// content reservation, so charts and tables do not relayout during hover.
class WorkspaceSidebarHost extends StatefulWidget {
  const WorkspaceSidebarHost({
    super.key,
    required this.clubName,
    required this.sidebarColor,
    required this.primaryColor,
    required this.secondaryColor,
    required this.activeRoute,
    required this.onSelect,
    required this.permissions,
    required this.child,
    this.userId = 'local',
    this.workspaceId = 'default',
    this.reducedMotion = false,
    this.quickActions = const [],
    this.recordSearch,
    this.onOpenRecord,
    this.syncStatusLabel,
    this.pendingSyncOperations,
    this.onOpenSyncStatus,
    this.workflowSession,
    this.conversationStore = AssistantConversationStore.instance,
  });

  final String clubName;
  final int sidebarColor;
  final int primaryColor;
  final int secondaryColor;
  final AppRouteId activeRoute;
  final ValueChanged<String> onSelect;
  final Set<String> permissions;
  final Widget child;
  final String userId;
  final String workspaceId;
  final bool reducedMotion;
  final List<AssistantQuickAction> quickActions;
  final AssistantRecordSearch? recordSearch;
  final AssistantRecordOpen? onOpenRecord;
  final String? syncStatusLabel;
  final int? pendingSyncOperations;
  final VoidCallback? onOpenSyncStatus;
  final GuidedWorkflowSession? workflowSession;
  final AssistantConversationStore conversationStore;

  @override
  State<WorkspaceSidebarHost> createState() => _WorkspaceSidebarHostState();
}

class _WorkspaceSidebarHostState extends State<WorkspaceSidebarHost> {
  String get _pinnedPreferenceKey =>
      'logic_fit_sidebar_pinned_${base64Url.encode(utf8.encode(widget.userId)).replaceAll('=', '')}_v1';

  bool _pinned = false;
  bool _hoverExpanded = false;
  bool _pointerInside = false;
  bool _focusWithin = false;
  bool _dismissedUntilPointerExit = false;
  Timer? _enterTimer;
  Timer? _exitTimer;
  final AssistantLocalPreferences _preferences =
      AssistantLocalPreferences.instance;
  GuidedWorkflowSession get _workflowSession =>
      widget.workflowSession ?? AssistantWorkflowRuntime.session;
  late final ValueNotifier<AppRouteId> _currentRoute;
  double _expandedWidth = 270;
  bool _resizing = false;
  bool _focusMode = false;
  bool _preferenceUpdateScheduled = false;
  bool _routeUpdateScheduled = false;
  bool _preferencePersistenceBaselineReady = false;
  bool _lastConversationPersistenceEnabled = true;
  bool _suppressWorkflowPersistence = false;
  Timer? _workflowSnapshotSaveTimer;
  int _workflowRestoreGeneration = 0;

  @override
  void initState() {
    super.initState();
    _currentRoute = ValueNotifier(widget.activeRoute);
    _expandedWidth = _preferences.sidebarWidth;
    _preferences.addListener(_preferencesChanged);
    _workflowSession.addListener(_workflowChanged);
    GuideTargetRegistry.instance.addListener(_guideTargetSelected);
    _restorePinPreference();
    _loadPreferencesForCurrentUser();
    _preferences.recordVisit(widget.activeRoute.name);
  }

  void _loadPreferencesForCurrentUser() {
    _preferencePersistenceBaselineReady = false;
    _workflowRestoreGeneration++;
    _preferences
        .load(userId: widget.userId, reducedMotion: widget.reducedMotion)
        .then((_) {
          if (!mounted) return;
          _lastConversationPersistenceEnabled =
              _preferences.conversationPersistenceEnabled;
          _preferencePersistenceBaselineReady = true;
          if (_lastConversationPersistenceEnabled) {
            if (_workflowSession.workflow == null) {
              _restoreWorkflowSnapshot();
            } else {
              _persistWorkflowSnapshot();
            }
          }
        });
  }

  void _preferencesChanged() {
    if (!mounted) return;
    if (_preferencePersistenceBaselineReady && _preferences.loaded) {
      final enabled = _preferences.conversationPersistenceEnabled;
      if (enabled != _lastConversationPersistenceEnabled) {
        _lastConversationPersistenceEnabled = enabled;
        if (enabled) {
          _restoreWorkflowSnapshot();
        } else {
          _workflowSnapshotSaveTimer?.cancel();
          unawaited(_clearPersistedAssistantState());
        }
      }
    }
    if ((_expandedWidth - _preferences.sidebarWidth).abs() < .01) return;
    void applyWidth() {
      _preferenceUpdateScheduled = false;
      if (!mounted) return;
      final width = _preferences.sidebarWidth;
      if ((_expandedWidth - width).abs() < .01) return;
      setState(() => _expandedWidth = width);
    }

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_preferenceUpdateScheduled) return;
      _preferenceUpdateScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => applyWidth());
      return;
    }
    applyWidth();
  }

  Future<void> _clearPersistedAssistantState() async {
    try {
      await widget.conversationStore.clear(
        userId: widget.userId,
        workspaceId: widget.workspaceId,
      );
      await widget.conversationStore.clearWorkflowSnapshot(
        userId: widget.userId,
        workspaceId: widget.workspaceId,
      );
    } on Object {
      // Privacy is improved when storage is available; UI remains functional.
    }
  }

  @override
  void didUpdateWidget(covariant WorkspaceSidebarHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeRoute != widget.activeRoute && !_routeUpdateScheduled) {
      // Route and preference notifiers are observed by the persistent
      // assistant/sidebar widgets. didUpdateWidget runs during the parent
      // build, so notifying listeners here can call setState on a descendant
      // while that descendant tree is being built. Defer the side effects
      // until the current frame has completed; read widget.activeRoute then
      // so rapid route changes coalesce to the latest destination.
      _routeUpdateScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _routeUpdateScheduled = false;
        if (!mounted) return;
        final route = widget.activeRoute;
        if (_currentRoute.value != route) _currentRoute.value = route;
        unawaited(_preferences.recordVisit(route.name));
        unawaited(
          _preferences.setGroupExpanded(
            AppRouteRegistry.of(route).groupId.groupKey,
            true,
          ),
        );
      });
    }
    if (oldWidget.userId != widget.userId ||
        oldWidget.reducedMotion != widget.reducedMotion) {
      _loadPreferencesForCurrentUser();
      _restorePinPreference();
    }
    if (oldWidget.userId != widget.userId ||
        oldWidget.workspaceId != widget.workspaceId) {
      _workflowRestoreGeneration++;
      unawaited(_preserveWorkflowForScope(oldWidget));
      _suppressWorkflowPersistence = true;
      _workflowSession.cancel();
      _suppressWorkflowPersistence = false;
      if (oldWidget.userId == widget.userId &&
          _preferences.conversationPersistenceEnabled) {
        _restoreWorkflowSnapshot();
      }
    }
    final activeWorkflow = _workflowSession.workflow;
    if (activeWorkflow != null &&
        !widget.permissions.containsAll(activeWorkflow.requiredPermissions)) {
      _workflowSession.cancel();
    } else if (oldWidget.permissions.length != widget.permissions.length ||
        !oldWidget.permissions.containsAll(widget.permissions) ||
        !widget.permissions.containsAll(oldWidget.permissions)) {
      _workflowRestoreGeneration++;
      if (activeWorkflow != null && !_workflowSession.paused) {
        _workflowSession.pause();
      } else if (activeWorkflow == null &&
          _preferences.conversationPersistenceEnabled) {
        _restoreWorkflowSnapshot();
      }
    }
  }

  Future<void> _preserveWorkflowForScope(WorkspaceSidebarHost oldWidget) async {
    final workflow = _workflowSession.workflow;
    if (workflow == null || _workflowSession.completed) return;
    final permissions = oldWidget.permissions;
    if (!permissions.containsAll(workflow.requiredPermissions)) return;
    try {
      await widget.conversationStore.saveWorkflowSnapshot(
        userId: oldWidget.userId,
        workspaceId: oldWidget.workspaceId,
        permissions: permissions,
        snapshot: AssistantWorkflowSnapshot(
          workflowId: workflow.id,
          stepIndex: _workflowSession.stepIndex,
          permissionScope: widget.conversationStore.permissionScope(
            permissions,
          ),
          savedAt: DateTime.now().toUtc(),
        ),
      );
    } on Object {
      // Account switching remains available if optional guide storage fails.
    }
  }

  void _workflowChanged() {
    if (!mounted || _suppressWorkflowPersistence) return;
    _workflowSnapshotSaveTimer?.cancel();
    _workflowSnapshotSaveTimer = Timer(
      const Duration(milliseconds: 180),
      _persistWorkflowSnapshot,
    );
  }

  Future<void> _persistWorkflowSnapshot() async {
    if (!_preferences.conversationPersistenceEnabled ||
        !_preferencePersistenceBaselineReady) {
      return;
    }
    final workflow = _workflowSession.workflow;
    try {
      if (workflow == null || _workflowSession.completed) {
        await widget.conversationStore.clearWorkflowSnapshot(
          userId: widget.userId,
          workspaceId: widget.workspaceId,
        );
      } else if (widget.permissions.containsAll(workflow.requiredPermissions)) {
        await widget.conversationStore.saveWorkflowSnapshot(
          userId: widget.userId,
          workspaceId: widget.workspaceId,
          permissions: widget.permissions,
          snapshot: AssistantWorkflowSnapshot(
            workflowId: workflow.id,
            stepIndex: _workflowSession.stepIndex,
            permissionScope: widget.conversationStore.permissionScope(
              widget.permissions,
            ),
            savedAt: DateTime.now().toUtc(),
          ),
        );
      }
    } on Object {
      // Guide persistence never blocks a business action.
    }
  }

  Future<void> _restoreWorkflowSnapshot() async {
    if (!_preferences.conversationPersistenceEnabled ||
        _workflowSession.workflow != null) {
      return;
    }
    final generation = ++_workflowRestoreGeneration;
    final userId = widget.userId;
    final workspaceId = widget.workspaceId;
    final permissionScope = widget.conversationStore.permissionScope(
      widget.permissions,
    );
    try {
      final snapshot = await widget.conversationStore.loadWorkflowSnapshot(
        userId: userId,
        workspaceId: workspaceId,
        permissions: widget.permissions,
      );
      if (!mounted ||
          generation != _workflowRestoreGeneration ||
          userId != widget.userId ||
          workspaceId != widget.workspaceId ||
          permissionScope !=
              widget.conversationStore.permissionScope(widget.permissions) ||
          snapshot == null ||
          _workflowSession.workflow != null) {
        return;
      }
      GuidedWorkflowDefinition? workflow;
      for (final candidate in GuidedWorkflowRegistry.workflows) {
        if (candidate.id == snapshot.workflowId) workflow = candidate;
      }
      final definition = workflow;
      if (definition == null ||
          !_preferences.conversationPersistenceEnabled ||
          !widget.permissions.containsAll(definition.requiredPermissions) ||
          definition.steps.isEmpty ||
          snapshot.stepIndex >= definition.steps.length ||
          !const NavigationService().canOpen(
            AppRouteRegistry.of(definition.steps[snapshot.stepIndex].route),
            widget.permissions,
          )) {
        await widget.conversationStore.clearWorkflowSnapshot(
          userId: widget.userId,
          workspaceId: widget.workspaceId,
        );
        return;
      }
      _workflowSession.restorePaused(definition, snapshot.stepIndex);
    } on Object {
      // The local workflow registry remains usable when secure storage is locked.
    }
  }

  Future<void> _openAssistant({
    bool commandMode = false,
    GuideTargetRegistration? explainTarget,
  }) {
    if (!_preferences.localHelpEnabled && !commandMode) return Future.value();
    return showAssistantWorkspace(
      context: context,
      userId: widget.userId,
      workspaceId: widget.workspaceId,
      currentRoute: _currentRoute,
      permissions: widget.permissions,
      onNavigate: (destination) =>
          widget.onSelect(AppRouteRegistry.of(destination).sidebarKey),
      onOpenRecord: widget.onOpenRecord,
      quickActions: widget.quickActions,
      recordSearch: widget.recordSearch,
      preferences: _preferences,
      workflowSession: _workflowSession,
      conversationStore: widget.conversationStore,
      commandMode: commandMode,
      explainTarget: explainTarget,
    );
  }

  Future<void> _openQuickCreate() async {
    if (widget.quickActions.isEmpty) {
      await _openAssistant(commandMode: true);
      return;
    }
    final action = await showModalBottomSheet<AssistantQuickAction>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 12),
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 10),
              child: Text(
                topGymIsEnglish(context) ? 'Quick create' : 'إنشاء سريع',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final action in widget.quickActions)
              ListTile(
                leading: Icon(action.icon),
                title: Text(action.label(context)),
                onTap: () => Navigator.of(sheetContext).pop(action),
              ),
          ],
        ),
      ),
    );
    if (action != null && mounted) await action.onRun();
  }

  void _guideTargetSelected() {
    final target = GuideTargetRegistry.instance.takePendingExplanation();
    if (target != null && mounted) _openAssistant(explainTarget: target);
  }

  void _toggleFocusMode() => setState(() => _focusMode = !_focusMode);

  Future<void> _restorePinPreference() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final pinned = preferences.getBool(_pinnedPreferenceKey) ?? false;
      if (mounted && pinned != _pinned) setState(() => _pinned = pinned);
    } on Object {
      // The sidebar remains usable with its default collapsed preference.
    }
  }

  bool _supportsHover(double width) {
    if (width < 1050 || !_preferences.hoverExpansion) return false;
    return kIsWeb ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  void _pointerEntered(bool supportsHover) {
    _pointerInside = true;
    _dismissedUntilPointerExit = false;
    _exitTimer?.cancel();
    _exitTimer = null;
    if (!supportsHover || _pinned || _hoverExpanded) return;
    _enterTimer?.cancel();
    _enterTimer = Timer(TopGymMotion.sidebarHoverEnterDelay, () {
      _enterTimer = null;
      if (!mounted || _pinned || !_pointerInside) return;
      setState(() => _hoverExpanded = true);
    });
  }

  void _pointerExited(bool supportsHover) {
    _pointerInside = false;
    _enterTimer?.cancel();
    _enterTimer = null;
    _dismissedUntilPointerExit = false;
    if (supportsHover) _scheduleCollapse();
  }

  void _focusChanged(bool focused, bool supportsHover) {
    _focusWithin = focused;
    if (focused) {
      _enterTimer?.cancel();
      _enterTimer = null;
      _exitTimer?.cancel();
      _exitTimer = null;
      if (supportsHover && !_pinned && !_hoverExpanded) {
        setState(() => _hoverExpanded = true);
      }
    } else {
      _scheduleCollapse();
    }
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        _pinned ||
        !_hoverExpanded) {
      return KeyEventResult.ignored;
    }
    _enterTimer?.cancel();
    _exitTimer?.cancel();
    _enterTimer = null;
    _exitTimer = null;
    _dismissedUntilPointerExit = _pointerInside;
    setState(() => _hoverExpanded = false);
    return KeyEventResult.handled;
  }

  void _scheduleCollapse() {
    _enterTimer?.cancel();
    _enterTimer = null;
    if (_pinned || !_hoverExpanded || _focusWithin || _pointerInside) return;
    _exitTimer?.cancel();
    _exitTimer = Timer(TopGymMotion.sidebarHoverExitDelay, () {
      _exitTimer = null;
      if (!mounted || _pinned || _focusWithin || _pointerInside) return;
      setState(() => _hoverExpanded = false);
    });
  }

  void _togglePinned() {
    final nextPinned = !_pinned;
    setState(() {
      _pinned = nextPinned;
      _exitTimer?.cancel();
      _exitTimer = null;
      if (_pinned) {
        _hoverExpanded = false;
      } else if (_pointerInside && !_dismissedUntilPointerExit) {
        _hoverExpanded = true;
      }
    });
    _savePinPreference(nextPinned);
  }

  Future<void> _savePinPreference(bool pinned) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_pinnedPreferenceKey, pinned);
    } on Object {
      // The active sidebar state still works if local preferences are unavailable.
    }
  }

  @override
  void dispose() {
    _preferences.removeListener(_preferencesChanged);
    _workflowSession.removeListener(_workflowChanged);
    GuideTargetRegistry.instance.removeListener(_guideTargetSelected);
    _currentRoute.dispose();
    _enterTimer?.cancel();
    _exitTimer?.cancel();
    _workflowSnapshotSaveTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    // Below tablet landscape width, keep the workspace at full width and use
    // the compact header navigation entry point instead of reserving a rail.
    final sidebarVisible = width >= 720 && !_focusMode;
    final supportsHover = _supportsHover(width);
    final expanded = _pinned || (supportsHover && _hoverExpanded);
    final reservedWidth = !sidebarVisible
        ? 0.0
        : _pinned
        ? _expandedWidth
        : TopGymShellMetrics.sidebarCollapsedWidth;
    final motionDuration = TopGymMotion.duration(context, TopGymMotion.sidebar);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            _openAssistant(commandMode: true),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () =>
            _openAssistant(commandMode: true),
        const SingleActivator(
          LogicalKeyboardKey.keyB,
          control: true,
          shift: true,
        ): _toggleFocusMode,
      },
      child: Focus(
        autofocus: true,
        child: Stack(
          key: const ValueKey('workspace-sidebar-shell'),
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            AnimatedPadding(
              key: const ValueKey('workspace-content-reservation'),
              padding: EdgeInsetsDirectional.only(start: reservedWidth),
              duration: _resizing || widget.reducedMotion
                  ? Duration.zero
                  : motionDuration,
              curve: TopGymMotion.sidebarFlowCurve,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  widget.child,
                  GuidedCoachmarkOverlay(
                    session: _workflowSession,
                    currentRoute: widget.activeRoute,
                    onNavigate: (route) =>
                        widget.onSelect(AppRouteRegistry.of(route).sidebarKey),
                    reducedMotion: widget.reducedMotion,
                  ),
                ],
              ),
            ),
            if (sidebarVisible)
              PositionedDirectional(
                key: const ValueKey('sidebar-overlay-position'),
                start: 0,
                top: 0,
                bottom: 0,
                child: Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  onFocusChange: (focused) =>
                      _focusChanged(focused, supportsHover),
                  onKeyEvent: _handleKey,
                  child: MouseRegion(
                    key: const ValueKey('primary-sidebar-hover-region'),
                    onEnter: (_) => _pointerEntered(supportsHover),
                    onExit: (_) => _pointerExited(supportsHover),
                    child: ListenableBuilder(
                      listenable: _preferences,
                      builder: (context, _) => WorkspaceSidebar(
                        key: const ValueKey('primary-sidebar'),
                        collapsed: !expanded,
                        pinned: _pinned,
                        clubName: widget.clubName,
                        sidebarColor: widget.sidebarColor,
                        primaryColor: widget.primaryColor,
                        secondaryColor: widget.secondaryColor,
                        activeSection: AppRouteRegistry.of(
                          widget.activeRoute,
                        ).sidebarKey,
                        onTogglePinned: _togglePinned,
                        onSelect: widget.onSelect,
                        permissions: widget.permissions,
                        onOpenAssistant: () => _openAssistant(),
                        onOpenSearch: () => _openAssistant(commandMode: true),
                        onOpenQuickCreate: _openQuickCreate,
                        onToggleFocusMode: _toggleFocusMode,
                        expandedWidth: _expandedWidth,
                        favoriteRouteIds: _preferences.favorites,
                        compactMode: _preferences.compact,
                        showFavorites: _preferences.showFavorites,
                        onVisited: (id) => _preferences.recordVisit(id),
                        onReorderFavorites: _preferences.reorderFavorites,
                        collapsedGroupIds: _preferences.collapsedGroups,
                        onToggleGroup: _preferences.setGroupExpanded,
                        showAssistantEntry: _preferences.localHelpEnabled,
                        syncStatusLabel: widget.syncStatusLabel,
                        pendingSyncOperations: widget.pendingSyncOperations,
                        onOpenSyncStatus: widget.onOpenSyncStatus,
                      ),
                    ),
                  ),
                ),
              ),
            if (_preferences.launcherVisible && _preferences.localHelpEnabled)
              PositionedDirectional(
                end: 22,
                bottom: 22,
                child: _AssistantLauncher(
                  animate: _preferences.launcherMotion && !widget.reducedMotion,
                  onPressed: () => _openAssistant(),
                ),
              ),
            if (_pinned && sidebarVisible)
              PositionedDirectional(
                start: reservedWidth - 5,
                top: 0,
                bottom: 0,
                child: MouseRegion(
                  cursor: SystemMouseCursors.resizeLeftRight,
                  child: GestureDetector(
                    key: const ValueKey('sidebar-resize-handle'),
                    behavior: HitTestBehavior.translucent,
                    onHorizontalDragStart: (_) =>
                        setState(() => _resizing = true),
                    onHorizontalDragUpdate: (details) {
                      final delta =
                          Directionality.of(context) == TextDirection.rtl
                          ? -details.delta.dx
                          : details.delta.dx;
                      setState(
                        () => _expandedWidth = (_expandedWidth + delta).clamp(
                          240,
                          340,
                        ),
                      );
                    },
                    onHorizontalDragEnd: (_) {
                      setState(() => _resizing = false);
                      _preferences.setSidebarWidth(_expandedWidth);
                    },
                    child: SizedBox(
                      width: 10,
                      child: Center(
                        child: Container(
                          width: 2,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.outlineVariant,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (_focusMode && width >= 720)
              PositionedDirectional(
                start: 12,
                top: 12,
                child: IconButton.filledTonal(
                  key: const ValueKey('restore-sidebar-from-focus-mode'),
                  tooltip: topGymIsEnglish(context)
                      ? 'Show navigation'
                      : 'إظهار القائمة الجانبية',
                  onPressed: _toggleFocusMode,
                  icon: const Icon(Icons.menu_open_rounded),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AssistantLauncher extends StatefulWidget {
  const _AssistantLauncher({required this.animate, required this.onPressed});
  final bool animate;
  final Future<void> Function() onPressed;

  @override
  State<_AssistantLauncher> createState() => _AssistantLauncherState();
}

class _AssistantLauncherState extends State<_AssistantLauncher>
    with SingleTickerProviderStateMixin {
  Timer? _restTimer;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1,
        end: 1.08,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 35,
    ),
    TweenSequenceItem(tween: ConstantTween<double>(1.08), weight: 15),
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1.08,
        end: 1,
      ).chain(CurveTween(curve: Curves.easeIn)),
      weight: 50,
    ),
  ]).animate(_controller);

  @override
  void initState() {
    super.initState();
    if (widget.animate) _startPulse();
  }

  @override
  void didUpdateWidget(covariant _AssistantLauncher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate == widget.animate) return;
    if (widget.animate) {
      _startPulse();
    } else {
      _pausePulse();
    }
  }

  @override
  void dispose() {
    _restTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startPulse() {
    _restTimer?.cancel();
    _restTimer = null;
    if (!mounted || !widget.animate) return;
    _controller.forward(from: 0).whenCompleteOrCancel(() {
      if (!mounted || !widget.animate) return;
      _restTimer = Timer(const Duration(seconds: 4), _startPulse);
    });
  }

  void _pausePulse() {
    _restTimer?.cancel();
    _restTimer = null;
    _controller.stop();
    _controller.value = 0;
  }

  Future<void> _openAssistant() async {
    _pausePulse();
    await widget.onPressed();
    if (mounted && widget.animate) {
      _restTimer = Timer(const Duration(seconds: 4), _startPulse);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _scale,
    builder: (context, child) => child!,
    child: FloatingActionButton.extended(
      key: const ValueKey('global-assistant-launcher'),
      heroTag: 'logic-fit-assistant-launcher',
      onPressed: _openAssistant,
      icon: AnimatedBuilder(
        animation: _scale,
        builder: (context, child) =>
            Transform.scale(scale: _scale.value, child: child),
        child: const Icon(Icons.auto_awesome_rounded),
      ),
      label: Text(topGymIsEnglish(context) ? 'AI Assistant' : 'المساعد الذكي'),
    ),
  );
}
