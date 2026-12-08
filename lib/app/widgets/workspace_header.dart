import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:flutter/material.dart';

import '../theme/top_gym_theme.dart';
import 'user_avatar.dart';
import 'workspace_sliding_toggle.dart';

/// Three balanced workspace zones: branch, live status, and utility controls.
/// Layout depends on the content width, including when the sidebar is expanded.
class WorkspaceHeader extends StatelessWidget {
  const WorkspaceHeader({
    super.key,
    required this.currentUser,
    required this.locale,
    required this.branchBuilder,
    required this.syncBuilder,
    required this.onLocaleChanged,
    required this.onThemeToggle,
    required this.onProfile,
    required this.onRefresh,
    required this.onSignOut,
    this.compactNavigation,
    this.currentUserPhotoPath,
  });

  final String currentUser;
  final String locale;
  final Widget Function(bool compact) branchBuilder;
  final Widget Function(bool compact) syncBuilder;
  final ValueChanged<String> onLocaleChanged;
  final VoidCallback onThemeToggle;
  final VoidCallback onProfile;
  final VoidCallback onRefresh;
  final VoidCallback onSignOut;
  final Widget? compactNavigation;
  final String? currentUserPhotoPath;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Reserve the expanded sidebar budget so utility groups do not switch
        // structure midway through a hover animation.
        final viewportWidth = MediaQuery.sizeOf(context).width;
        final budget =
            viewportWidth -
            (viewportWidth >= 720
                ? TopGymShellMetrics.sidebarExpandedWidth
                : 0);
        final available = constraints.maxWidth < budget
            ? constraints.maxWidth
            : budget;
        final compact = available < 760 * scale.clamp(1, 1.5);
        final iconOnlyBranch = available < 480 * scale.clamp(1, 1.3);
        final useOverflowActions =
            compact && available < 480 * scale.clamp(1, 1.3);
        final actions = Row(
          key: const ValueKey('header-utilities'),
          mainAxisSize: MainAxisSize.min,
          children: [
            ?compactNavigation,
            if (compact)
              _HeaderControl(
                key: const ValueKey('header-language-toggle'),
                tooltip: L10n.tr(context, 'arabicEnglish8be038'),
                onPressed: () => onLocaleChanged(locale == 'ar' ? 'en' : 'ar'),
                child: Text(locale == 'ar' ? 'EN' : 'AR'),
              )
            else
              WorkspaceSlidingToggle(
                key: const ValueKey('header-language-toggle'),
                id: 'header-language',
                selectedIndex: locale == 'ar' ? 1 : 0,
                children: [
                  for (final language in ['en', 'ar'])
                    _HeaderControl(
                      key: ValueKey('header-language-$language'),
                      tooltip: language == 'ar'
                          ? L10n.tr(context, 'arabic997063')
                          : 'English',
                      selected: locale == language,
                      externalThumb: true,
                      onPressed: () => onLocaleChanged(language),
                      child: Text(language.toUpperCase()),
                    ),
                ],
              ),
            const SizedBox(width: TopGymSpacing.xs),
            if (compact)
              _HeaderControl(
                key: const ValueKey('theme-toggle'),
                tooltip: L10n.tr(context, 'toggleTheme52667a'),
                onPressed: onThemeToggle,
                child: Icon(
                  dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                ),
              )
            else
              WorkspaceSlidingToggle(
                id: 'header-theme',
                selectedIndex: dark ? 0 : 1,
                children: [
                  for (final isDark in [true, false])
                    _HeaderControl(
                      key: ValueKey(
                        dark != isDark
                            ? 'theme-toggle'
                            : 'header-current-theme',
                      ),
                      tooltip: isDark
                          ? L10n.tr(context, 'darkModeb5dbf3')
                          : L10n.tr(context, 'lightModeb29185'),
                      selected: dark == isDark,
                      externalThumb: true,
                      onPressed: dark == isDark ? () {} : onThemeToggle,
                      child: Icon(
                        isDark
                            ? Icons.dark_mode_outlined
                            : Icons.light_mode_outlined,
                      ),
                    ),
                ],
              ),
            if (useOverflowActions) ...[
              const SizedBox(width: TopGymSpacing.xs),
              SizedBox.square(
                dimension: TopGymShellMetrics.headerActionSize,
                child: PopupMenuButton<_HeaderOverflowAction>(
                  key: const ValueKey('header-overflow-menu'),
                  tooltip: L10n.tr(context, 'moreActions937dc2'),
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.more_vert_rounded),
                  onSelected: (action) {
                    switch (action) {
                      case _HeaderOverflowAction.profile:
                        onProfile();
                      case _HeaderOverflowAction.refresh:
                        onRefresh();
                      case _HeaderOverflowAction.signOut:
                        onSignOut();
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: _HeaderOverflowAction.profile,
                      child: ListTile(
                        dense: true,
                        leading: UserAvatar(
                          photoPath: currentUserPhotoPath,
                          size: 24,
                        ),
                        title: Text(L10n.tr(context, 'profile')),
                      ),
                    ),
                    PopupMenuItem(
                      value: _HeaderOverflowAction.refresh,
                      child: ListTile(
                        dense: true,
                        leading: const Icon(Icons.refresh_rounded),
                        title: Text(L10n.tr(context, 'refreshData0c93c7')),
                      ),
                    ),
                    PopupMenuItem(
                      value: _HeaderOverflowAction.signOut,
                      child: ListTile(
                        dense: true,
                        leading: const Icon(Icons.logout_rounded),
                        title: Text(L10n.tr(context, 'signOut8710d6')),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              const SizedBox(width: TopGymSpacing.xs),
              _HeaderControl(
                key: const ValueKey('header-profile-button'),
                tooltip: L10n.tr(context, 'profile'),
                onPressed: onProfile,
                child: UserAvatar(photoPath: currentUserPhotoPath, size: 24),
              ),
              const SizedBox(width: TopGymSpacing.xs),
              _HeaderControl(
                key: const ValueKey('header-refresh-button'),
                tooltip: L10n.tr(context, 'refreshData0c93c7'),
                onPressed: onRefresh,
                child: const Icon(Icons.refresh_rounded),
              ),
              const SizedBox(width: TopGymSpacing.sm),
              _HeaderControl(
                key: const ValueKey('sign-out-button'),
                tooltip: L10n.tr(context, 'signOut8710d6'),
                onPressed: onSignOut,
                danger: true,
                child: const Icon(Icons.logout_rounded),
              ),
            ],
          ],
        );
        final branch = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: branchBuilder(iconOnlyBranch)),
            if (!compact) ...[
              const SizedBox(width: TopGymSpacing.sm),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 132),
                child: Tooltip(
                  message: currentUser,
                  child: Semantics(
                    label: currentUser,
                    child: Text(
                      currentUser,
                      key: const ValueKey('header-current-user'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TopGymTypography.headerUser.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
        return Container(
          key: const ValueKey('top-workspace-header'),
          height: TopGymShellMetrics.appBarHeightForTextScale(scale),
          padding: EdgeInsets.symmetric(
            horizontal: compact
                ? TopGymShellMetrics.headerCompactHorizontalPadding
                : TopGymShellMetrics.headerHorizontalPadding,
          ),
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: branch,
                ),
              ),
              const SizedBox(width: TopGymSpacing.sm),
              syncBuilder(compact),
              const SizedBox(width: TopGymSpacing.sm),
              if (compact)
                actions
              else
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: actions,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

enum _HeaderOverflowAction { profile, refresh, signOut }

class _HeaderControl extends StatelessWidget {
  const _HeaderControl({
    super.key,
    required this.tooltip,
    required this.onPressed,
    required this.child,
    this.selected = false,
    this.externalThumb = false,
    this.danger = false,
  });
  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;
  final bool selected;
  final bool externalThumb;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = danger
        ? scheme.error
        : selected
        ? scheme.onPrimary
        : scheme.onSurfaceVariant;
    return Semantics(
      selected: selected,
      child: SizedBox.square(
        dimension: TopGymShellMetrics.headerActionSize,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: DefaultTextStyle(
            style: TopGymTypography.headerControl.copyWith(color: foreground),
            child: child,
          ),
          iconSize: TopGymShellMetrics.headerIconSize,
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            foregroundColor: foreground,
            backgroundColor: danger
                ? scheme.error.withValues(alpha: .06)
                : selected && !externalThumb
                ? scheme.primary
                : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                danger ? TopGymRadius.small : TopGymRadius.modal,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
