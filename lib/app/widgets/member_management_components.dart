import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:flutter/material.dart';

import '../navigation/app_route_registry.dart';
import '../navigation/guided_workflow_engine.dart';
import '../theme/top_gym_theme.dart';

class MemberActionStrip extends StatelessWidget {
  const MemberActionStrip({
    required this.children,
    this.spacing = 8,
    this.runSpacing = 8,
    super.key,
  });
  final List<Widget> children;
  final double spacing, runSpacing;
  @override
  Widget build(BuildContext context) => _AdaptiveTabLayout(
    spacing: spacing,
    runSpacing: runSpacing,
    children: children,
  );
}

/// One responsive frame for the member's transactional forms.
class MemberActionDialog extends StatelessWidget {
  const MemberActionDialog({
    required this.title,
    required this.content,
    required this.actions,
    this.subtitle,
    this.icon = Icons.edit_outlined,
    this.busy = false,
    this.width = 600,
    super.key,
  });
  final String title;
  final String? subtitle;
  final Widget content;
  final List<Widget> actions;
  final IconData icon;
  final bool busy;
  final double width;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Dialog(
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.modal),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: width,
          maxHeight: MediaQuery.sizeOf(context).height - 32,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(icon, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: L10n.tr(context, 'close5bf826'),
                    onPressed: busy ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: content,
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 12,
                  runSpacing: 8,
                  children: actions,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The actions move below the content on compact windows; no ListTile trailing
/// area competes with multiline Arabic history text.
class MemberHistoryCard extends StatelessWidget {
  const MemberHistoryCard({
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.selected = false,
    super.key,
  });
  final Widget title;
  final Widget? subtitle, leading, trailing;
  final VoidCallback? onTap;
  final bool selected;
  @override
  Widget build(BuildContext context) => Card(
    color: selected ? Theme.of(context).colorScheme.primaryContainer : null,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(TopGymRadius.large),
      side: selected
          ? BorderSide(color: Theme.of(context).colorScheme.primary, width: 1.5)
          : BorderSide.none,
    ),
    margin: const EdgeInsets.only(bottom: 12),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(TopGymRadius.large),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(
          builder: (context, box) {
            final content = Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 12)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DefaultTextStyle.merge(
                        style: const TextStyle(fontWeight: FontWeight.w700),
                        child: title,
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 8),
                        DefaultTextStyle.merge(
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            height: 1.6,
                          ),
                          child: subtitle!,
                        ),
                      ],
                    ],
                  ),
                ),
                if (box.maxWidth >= 600 && trailing != null) ...[
                  const SizedBox(width: 16),
                  trailing!,
                ],
              ],
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                content,
                if (box.maxWidth < 600 && trailing != null) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: trailing!,
                  ),
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}

class MemberManagementTabs extends StatelessWidget {
  const MemberManagementTabs({super.key, required this.visibleTabs});
  final List<(String, String, IconData)> visibleTabs;

  static List<(String, String, IconData)> get entries => [
    ('profile', L10n.t('profilec47369'), Icons.badge_outlined),
    (
      'subscriptions',
      L10n.t('memberships004eb9'),
      Icons.card_membership_outlined,
    ),
    (
      'finance',
      L10n.t('paymentsAccount8328d1'),
      Icons.account_balance_wallet_outlined,
    ),
    ('freezes', L10n.t('freezec54209'), Icons.ac_unit_outlined),
    (
      'attendance',
      L10n.t('attendanceCheckout9e99a9'),
      Icons.fact_check_outlined,
    ),
    ('qr', 'QR Code', Icons.qr_code_2_rounded),
  ];
  @override
  Widget build(BuildContext context) {
    final controller = DefaultTabController.of(context);
    final colors = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(TopGymRadius.large),
        ),
        child: _AdaptiveTabLayout(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < visibleTabs.length; i++)
              GuideTarget(
                id: 'members.details.tab.${visibleTabs[i].$1}',
                route: AppRouteId.members,
                explanationAr: _memberDetailTabHelp(visibleTabs[i].$1).$1,
                explanationEn: _memberDetailTabHelp(visibleTabs[i].$1).$2,
                child: ChoiceChip(
                  key: ValueKey('member-detail-tab-${visibleTabs[i].$1}'),
                  selected: controller.index == i,
                  showCheckmark: false,
                  avatar: Icon(
                    visibleTabs[i].$3,
                    size: 18,
                    color: controller.index == i
                        ? colors.onPrimaryContainer
                        : colors.onSurfaceVariant,
                  ),
                  label: Text(visibleTabs[i].$2),
                  selectedColor: colors.primaryContainer,
                  labelStyle: TextStyle(
                    fontWeight: controller.index == i
                        ? FontWeight.w800
                        : FontWeight.w500,
                    color: controller.index == i
                        ? colors.onPrimaryContainer
                        : colors.onSurfaceVariant,
                  ),
                  onSelected: (_) => controller.animateTo(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

(String, String) _memberDetailTabHelp(String id) => switch (id) {
  'profile' => (
    'بيانات الملف وحالة العضو والإجراءات المتاحة.',
    'Member profile data, status, and available actions.',
  ),
  'subscriptions' => (
    'الاشتراكات المسجلة وسجلها حسب الصلاحيات.',
    'Recorded memberships and their history, subject to permission.',
  ),
  'finance' => (
    'المدفوعات والاستردادات والتسويات والرصيد المسجل.',
    'Recorded payments, refunds, adjustments and outstanding balance.',
  ),
  'freezes' => (
    'فترات تجميد العضوية وحالتها.',
    'Membership freeze periods and their status.',
  ),
  'attendance' => (
    'سجل زيارات العضو والحضور والانصراف.',
    'The member’s visit, check-in and check-out history.',
  ),
  'qr' => (
    'رمز العضو المستخدم في التعرف أو التحقق بحسب الوظائف المتاحة.',
    'The member QR code used by supported identification and verification flows.',
  ),
  _ => ('قسم من تفاصيل العضو.', 'A member-details section.'),
};

class _AdaptiveTabLayout extends StatelessWidget {
  const _AdaptiveTabLayout({
    required this.children,
    required this.spacing,
    required this.runSpacing,
  });
  final List<Widget> children;
  final double spacing, runSpacing;
  @override
  Widget build(BuildContext context) => MediaQuery.sizeOf(context).height < 600
      ? SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final child in children)
                Padding(
                  padding: EdgeInsetsDirectional.only(end: spacing),
                  child: child,
                ),
            ],
          ),
        )
      : Wrap(spacing: spacing, runSpacing: runSpacing, children: children);
}
