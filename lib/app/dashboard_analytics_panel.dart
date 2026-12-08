import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/gym_repository.dart';
import '../domain/business_clock.dart';
import '../domain/calendar_rules.dart';
import 'members_screen.dart';
import 'providers.dart';
import 'dashboard_palette.dart';
import 'widgets/compact_filter_tabs.dart';
import 'widgets/user_avatar.dart';
import 'widgets/workspace_list_toolbar.dart';
import 'widgets/top_gym_notification.dart';
import '../design_system/formatters/top_gym_display_format.dart';
import 'localization/top_gym_text.dart';

enum _PeriodPreset { today, last7Days, thisMonth, thisYear, custom }

class DashboardAnalyticsPanel extends ConsumerStatefulWidget {
  const DashboardAnalyticsPanel({
    super.key,
    required this.actorId,
    required this.canManageFinance,
    required this.permissions,
  });

  final String actorId;
  final bool canManageFinance;
  final Set<String> permissions;

  @override
  ConsumerState<DashboardAnalyticsPanel> createState() =>
      _DashboardAnalyticsPanelState();
}

class _DashboardAnalyticsPanelState
    extends ConsumerState<DashboardAnalyticsPanel> {
  _PeriodPreset _preset = _PeriodPreset.thisMonth;
  DateTime? _customStart;
  DateTime? _customEnd;
  int _expiringWithinDays = 7;

  @override
  Widget build(BuildContext context) {
    final clock = ref.watch(businessClockProvider);
    final today = dateOnly(clock.cairoDate(clock.nowUtc()));
    final range = _rangeFor(today);
    final analytics = ref.watch(dashboardAnalyticsProvider(range));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WorkspaceListToolbar(
          key: const ValueKey('dashboard-period-toolbar'),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final heading = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    topGymKnownText(
                      context,
                      L10n.tr(context, 'periodAnalyticsffe0f6'),
                    ),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${_formatDate(range.start)} — ${_formatDate(range.end)}',
                    key: const ValueKey('dashboard-period-range'),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              );
              final filters = CompactFilterTabs<_PeriodPreset>(
                key: const ValueKey('dashboard-period-tabs'),
                options: [
                  FilterTabOption(
                    value: _PeriodPreset.today,
                    label: L10n.tr(context, 'todayb76444'),
                  ),
                  FilterTabOption(
                    value: _PeriodPreset.last7Days,
                    label: L10n.tr(context, 'lastDays551b43'),
                  ),
                  FilterTabOption(
                    value: _PeriodPreset.thisMonth,
                    label: L10n.tr(context, 'thisMonthb75238'),
                  ),
                  FilterTabOption(
                    value: _PeriodPreset.thisYear,
                    label: L10n.tr(context, 'thisYear795ee8'),
                  ),
                  FilterTabOption(
                    value: _PeriodPreset.custom,
                    label: L10n.tr(context, 'customPeriod7f6599'),
                  ),
                ],
                selectedValue: _preset,
                onChanged: _selectPreset,
              );
              final refresh = IconButton(
                key: const ValueKey('dashboard-analytics-refresh'),
                tooltip: L10n.tr(context, 'refreshAnalyticsc10fad'),
                onPressed: () =>
                    ref.invalidate(dashboardAnalyticsProvider(range)),
                icon: const Icon(Icons.refresh_rounded, size: 20),
              );
              return constraints.maxWidth >= 800
                  ? Row(
                      children: [
                        heading,
                        const SizedBox(width: 16),
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: filters,
                          ),
                        ),
                        refresh,
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: heading),
                            refresh,
                          ],
                        ),
                        filters,
                      ],
                    );
            },
          ),
        ),
        const SizedBox(height: 8),
        analytics.when(
          loading: () => const SizedBox(
            height: 180,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => _AnalyticsStateMessage(
            icon: Icons.error_outline,
            title: topGymKnownText(
              context,
              L10n.tr(context, 'couldNotLoadAnalytics99bc1e'),
            ),
            detail: '$error',
            action: TextButton.icon(
              onPressed: () =>
                  ref.invalidate(dashboardAnalyticsProvider(range)),
              icon: const Icon(Icons.refresh),
              label: Text(
                topGymKnownText(context, L10n.tr(context, 'retry2e47b5')),
              ),
            ),
          ),
          data: (data) => _analyticsBody(context, data, range, clock),
        ),
      ],
    );
  }

  DashboardAnalyticsRange _rangeFor(DateTime today) {
    final DateTime start;
    final DateTime end;
    switch (_preset) {
      case _PeriodPreset.today:
        start = today;
        end = today;
      case _PeriodPreset.last7Days:
        start = DateTime(today.year, today.month, today.day - 6);
        end = today;
      case _PeriodPreset.thisMonth:
        start = DateTime(today.year, today.month);
        end = today;
      case _PeriodPreset.thisYear:
        start = DateTime(today.year);
        end = today;
      case _PeriodPreset.custom:
        start = _customStart ?? DateTime(today.year, today.month);
        end = _customEnd ?? today;
    }
    return (
      start: dateOnly(start),
      end: dateOnly(end),
      expiringWithinDays: _expiringWithinDays,
    );
  }

  Future<void> _selectPreset(_PeriodPreset preset) async {
    if (preset == _PeriodPreset.custom) {
      final clock = ref.read(businessClockProvider);
      final today = dateOnly(clock.cairoDate(clock.nowUtc()));
      final initialStart = _customStart ?? DateTime(today.year, today.month);
      final start = await showDatePicker(
        context: context,
        initialDate: initialStart.isAfter(today) ? today : initialStart,
        firstDate: DateTime(2000),
        lastDate: today,
        helpText: L10n.t('periodStart4eff93'),
      );
      if (!mounted || start == null) return;
      final initialEnd = _customEnd ?? today;
      final end = await showDatePicker(
        context: context,
        initialDate: initialEnd.isBefore(start)
            ? start
            : initialEnd.isAfter(today)
            ? today
            : initialEnd,
        firstDate: start,
        lastDate: today,
        helpText: L10n.t('periodEndd6d0b0'),
      );
      if (!mounted || end == null) return;
      setState(() {
        _customStart = dateOnly(start);
        _customEnd = dateOnly(end);
        _preset = preset;
      });
      return;
    }
    setState(() => _preset = preset);
  }

  Widget _analyticsBody(
    BuildContext context,
    DashboardAnalytics data,
    DashboardAnalyticsRange range,
    BusinessClock clock,
  ) {
    final periodMetrics = <({String label, String value, IconData icon})>[
      (
        label: L10n.tr(context, 'netCollectionsb2baaa'),
        value: _money(data.netCollectionsMinor),
        icon: Icons.account_balance_wallet_outlined,
      ),
      (
        label: L10n.tr(context, 'cashCollections89a358'),
        value: _money(data.cashMinor),
        icon: Icons.payments_outlined,
      ),
      (
        label: L10n.tr(context, 'bankTransfers5dff5b'),
        value: _money(data.transferMinor),
        icon: Icons.account_balance_outlined,
      ),
      if (data.walletMinor != 0)
        (
          label: L10n.tr(context, 'storeWallet'),
          value: _money(data.walletMinor),
          icon: Icons.account_balance_wallet_outlined,
        ),
      (
        label: L10n.tr(context, 'refunds3a5afa'),
        value: _money(data.refundsMinor),
        icon: Icons.undo_rounded,
      ),
      if (widget.canManageFinance)
        (
          label: L10n.tr(context, 'expensesTitle'),
          value: _money(data.expensesMinor),
          icon: Icons.receipt_long_outlined,
        ),
      (
        label: L10n.tr(context, 'newSubscriptionSales2c503c'),
        value: _money(data.newSubscriptionSalesMinor),
        icon: Icons.person_add_alt_1,
      ),
      (
        label: L10n.tr(context, 'renewalSales0ddd48'),
        value: _money(data.renewalSalesMinor),
        icon: Icons.autorenew_rounded,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const spacing = 9.0;
        final supports = periodMetrics.length - 1;
        final metricColumns = width >= 1000
            ? (supports >= 7 ? 5 : 4)
            : width >= 720
            ? 3
            : width >= 460
            ? 2
            : 1;
        final metricUnitWidth =
            (width - spacing * (metricColumns - 1)) / metricColumns;
        final pairGap = 12.0;
        final halfChartWidth = (width - pairGap) / 2;
        final revenueMainWidth = width >= 1000
            ? (width - pairGap) * .65
            : width >= 720
            ? halfChartWidth
            : width;
        final revenueSideWidth = width >= 1000
            ? (width - pairGap) * .35
            : width >= 720
            ? halfChartWidth
            : width;
        final pairWidth = width >= 720 ? halfChartWidth : width;
        final metrics = [
          for (var i = 0; i < periodMetrics.length; i++)
            _AnalyticsMetric(
              key: ValueKey('dashboard-period-metric-$i'),
              width: i == 0 && width >= 1000
                  ? metricUnitWidth * 2 + spacing
                  : metricUnitWidth,
              label: periodMetrics[i].label,
              value: periodMetrics[i].value,
              icon: periodMetrics[i].icon,
              highlighted: i == 0,
            ),
        ];
        final charts = <Widget>[
          _ChartCard(
            key: const ValueKey('dashboard-chart-collections'),
            width: revenueMainWidth,
            title: L10n.tr(context, 'dailyCollections2ecad8'),
            subtitle: L10n.tr(context, 'netAfterRefundsAndExpenses'),
            child: _TrendChart(
              semanticLabel: L10n.tr(context, 'dailyNetCollectionsChart075393'),
              days: data.days.map((day) => day.day).toList(),
              values: data.days
                  .map((day) => day.netCollectionsMinor.toDouble())
                  .toList(),
              color: Theme.of(context).colorScheme.primary,
              valueFormat: (value) => _money(value),
            ),
          ),
          _ChartCard(
            key: const ValueKey('dashboard-chart-membership-plans'),
            width: pairWidth,
            title: L10n.tr(context, 'salesByPackagee06168'),
            subtitle: L10n.tr(context, 'subscriptionValueByPackage6442a7'),
            child: _BreakdownChart(items: data.planSales),
          ),
          _ChartCard(
            key: const ValueKey('dashboard-chart-subscriptions'),
            width: pairWidth,
            title: L10n.tr(context, 'subscriptionsRenewals12fb40'),
            subtitle: L10n.tr(context, 'newRenewals913b93', [
              data.newSubscriptions,
              data.renewals,
            ]),
            child: _TrendChart(
              semanticLabel: L10n.tr(
                context,
                'subscriptionsAndRenewalsChartfdb7a9',
              ),
              days: data.days.map((day) => day.day).toList(),
              values: data.days
                  .map((day) => day.newSubscriptions.toDouble())
                  .toList(),
              secondaryValues: data.days
                  .map((day) => day.renewals.toDouble())
                  .toList(),
              color: Theme.of(context).colorScheme.primary,
              secondaryColor: DashboardPalette.success,
            ),
          ),
          _ChartCard(
            key: const ValueKey('dashboard-chart-membership-types'),
            width: pairWidth,
            title: L10n.tr(context, 'salesByMembershipType8f27f4'),
            subtitle: L10n.tr(context, 'subscriptionValueByDurationc621d6'),
            child: _BreakdownChart(items: data.typeSales),
          ),
          _ChartCard(
            key: const ValueKey('dashboard-chart-attendance'),
            width: pairWidth,
            title: L10n.tr(context, 'dailyAttendance5e7022'),
            subtitle: L10n.tr(context, 'visitsAndUniqueMembersInThec75f91'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TrendChart(
                  semanticLabel: L10n.tr(context, 'dailyAttendanceChart05073f'),
                  days: data.days.map((day) => day.day).toList(),
                  values: data.days
                      .map((day) => day.attendanceVisits.toDouble())
                      .toList(),
                  color: const Color(0xFF5E8FCA),
                ),
                const SizedBox(height: 4),
                Wrap(
                  key: const ValueKey('dashboard-attendance-period-summary'),
                  spacing: 10,
                  runSpacing: 3,
                  children: [
                    _CompactAnalyticsValue(
                      label: L10n.tr(context, 'visitsafdacb'),
                      value: data.attendanceVisits,
                    ),
                    _CompactAnalyticsValue(
                      label: L10n.tr(context, 'uniqueMembers05a7cf'),
                      value: data.uniqueVisits,
                    ),
                    _CompactAnalyticsValue(
                      label: L10n.tr(context, 'manualff83aa'),
                      value: data.manualCheckouts,
                    ),
                    _CompactAnalyticsValue(
                      label: L10n.tr(context, 'automaticCheckouts8a9191'),
                      value: data.automaticCheckouts,
                    ),
                    _CompactAnalyticsValue(
                      label: L10n.tr(context, 'overridesba959b'),
                      value: data.overrides,
                    ),
                  ],
                ),
              ],
            ),
          ),
          _ChartCard(
            key: const ValueKey('dashboard-chart-payment-methods'),
            width: revenueSideWidth,
            title: L10n.tr(context, 'cashAndTransfer1f4bd8'),
            subtitle: L10n.tr(context, 'receiptsByPaymentMethodab4045'),
            child: _PaymentSplitChart(
              cashMinor: data.cashMinor,
              transferMinor: data.transferMinor,
              walletMinor: data.walletMinor,
            ),
          ),
        ];
        final main = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DashboardSectionLabel(
              key: const ValueKey('dashboard-financial-overview'),
              title: L10n.tr(context, 'financialDetails95599d'),
              icon: Icons.account_balance_wallet_outlined,
            ),
            Wrap(spacing: spacing, runSpacing: spacing, children: metrics),
            const SizedBox(height: 14),
            _DashboardSectionLabel(
              key: const ValueKey('dashboard-collection-analytics'),
              title: L10n.tr(context, 'collections03c2fc'),
              icon: Icons.payments_outlined,
            ),
            Wrap(
              spacing: pairGap,
              runSpacing: pairGap,
              children: [charts[0], charts[5]],
            ),
            const SizedBox(height: 14),
            _DashboardSectionLabel(
              key: const ValueKey(
                'dashboard-attendance-subscription-analytics',
              ),
              title: L10n.tr(context, 'subscriptionsRenewals12fb40'),
              icon: Icons.insights_rounded,
            ),
            Wrap(
              spacing: pairGap,
              runSpacing: pairGap,
              children: [charts[4], charts[2]],
            ),
            const SizedBox(height: 14),
            _DashboardSectionLabel(
              key: const ValueKey('dashboard-sales-analytics'),
              title: L10n.tr(context, 'salesByPackagee06168'),
              icon: Icons.bar_chart_rounded,
            ),
            Wrap(
              spacing: pairGap,
              runSpacing: pairGap,
              children: [charts[1], charts[3]],
            ),
          ],
        );
        final followUps = _buildFollowUpColumn(context, data, clock, width);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [main, const SizedBox(height: 16), followUps],
        );
      },
    );
  }

  Widget _buildFollowUpColumn(
    BuildContext context,
    DashboardAnalytics data,
    BusinessClock clock,
    double width,
  ) {
    final wide = width >= 900;
    final cardWidth = wide ? (width - 12) / 2 : width;
    Widget alert(
      String title,
      String empty,
      List<DashboardMemberAlert> items, {
      bool monetary = false,
      int tab = 0,
      required String key,
    }) => _AlertListCard(
      key: ValueKey(key),
      width: cardWidth,
      title: title,
      emptyText: empty,
      items: items,
      clock: clock,
      monetary: monetary,
      onTap: (item) => _openMember(item, clock, tab: tab),
    );
    final collections = _RecentCollectionsCard(
      key: const ValueKey('dashboard-follow-up-collections'),
      width: cardWidth,
      items: data.recentCollections,
      clock: clock,
      onTap: (item) => _openMember(item, clock, tab: 2),
    );
    final cards = <Widget>[
      alert(
        L10n.tr(context, 'outstandingBalances7054e2'),
        L10n.tr(context, 'noOutstandingBalancesbd2d7e'),
        data.outstandingMembers,
        monetary: true,
        tab: 2,
        key: 'dashboard-follow-up-outstanding',
      ),
      alert(
        L10n.tr(context, 'membershipsExpiringSoon4f58da'),
        L10n.tr(context, 'noMembershipsExpireWithinDays7d3258', [
          _expiringWithinDays,
        ]),
        data.expiringMembers,
        key: 'dashboard-follow-up-expiring',
      ),
      alert(
        L10n.tr(context, 'recentRenewalsf673dd'),
        L10n.tr(context, 'noRenewalsInThisPeriod8721ee'),
        data.recentRenewals,
        monetary: true,
        tab: 1,
        key: 'dashboard-follow-up-renewals',
      ),
      collections,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DashboardSectionLabel(
          key: const ValueKey('dashboard-operational-monitoring'),
          title: L10n.tr(context, 'operationalFollowUp9488ef'),
          icon: Icons.track_changes_rounded,
        ),
        LayoutBuilder(
          builder: (context, constraints) => Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              Text(
                topGymKnownText(
                  context,
                  L10n.tr(context, 'operationalFollowUp9488ef'),
                ),
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              SizedBox(
                width: math.min(340, constraints.maxWidth),
                child: Row(
                  children: [
                    Text(
                      L10n.tr(context, 'expiringWithin26e992'),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: CompactFilterTabs<int>(
                        key: const ValueKey('dashboard-expiring-horizon-tabs'),
                        options: [
                          FilterTabOption(
                            value: 7,
                            label: L10n.tr(context, 'days17eb7e'),
                          ),
                          FilterTabOption(
                            value: 14,
                            label: L10n.tr(context, 'days3788bb'),
                          ),
                          FilterTabOption(
                            value: 30,
                            label: L10n.tr(context, 'daysc2b335'),
                          ),
                        ],
                        selectedValue: _expiringWithinDays,
                        onChanged: (days) =>
                            setState(() => _expiringWithinDays = days),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 12, runSpacing: 12, children: cards.take(2).toList()),
        const SizedBox(height: 14),
        _DashboardSectionLabel(
          key: const ValueKey('dashboard-recent-activity'),
          title: L10n.tr(context, 'activityMetrics8efb4f'),
          icon: Icons.history_rounded,
        ),
        Wrap(spacing: 12, runSpacing: 12, children: cards.skip(2).toList()),
      ],
    );
  }

  Future<void> _openMember(
    DashboardMemberAlert item,
    BusinessClock clock, {
    int tab = 0,
  }) async {
    try {
      await showMemberDetailsDialogForMember(
        context: context,
        repository: ref.read(gymRepositoryProvider),
        memberId: item.memberId,
        actorId: widget.actorId,
        canManageFinance: widget.canManageFinance,
        permissions: widget.permissions,
        businessDate: clock.cairoDate(clock.nowUtc()),
        nowUtc: clock.nowUtc(),
        initialTabIndex: tab,
        onChanged: () {
          final today = dateOnly(clock.cairoDate(clock.nowUtc()));
          ref.invalidate(dashboardSummaryProvider(today));
          ref.invalidate(dashboardAnalyticsProvider(_rangeFor(today)));
        },
      );
    } catch (error) {
      if (!mounted) return;
      TopGymNotification.show(
        context,
        L10n.t('couldNotOpenMemberProfilee811c6', [L10n.current.error(error)]),
        type: TopGymNotificationType.error,
      );
    }
  }

  String _formatDate(DateTime date) => TopGymDisplayFormat.date(date);

  String _money(int minor) {
    return TopGymDisplayFormat.moneyMinor(minor);
  }
}

class _CompactAnalyticsValue extends StatelessWidget {
  const _CompactAnalyticsValue({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        '$label ',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      Text(
        TopGymDisplayFormat.number(value),
        style: TopGymDisplayFormat.tabularFigures(
          Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    ],
  );
}

class _DashboardSectionLabel extends StatelessWidget {
  const _DashboardSectionLabel({
    super.key,
    required this.title,
    required this.icon,
  });

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 2, bottom: 8),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: colors.primary),
          ),
          const SizedBox(width: 9),
          Text(
            topGymKnownText(context, title),
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(width: 12),
          Expanded(child: Divider(color: colors.outlineVariant, height: 1)),
        ],
      ),
    );
  }
}

class _AnalyticsMetric extends StatelessWidget {
  const _AnalyticsMetric({
    super.key,
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    this.highlighted = false,
  });

  final double width;
  final String label;
  final String value;
  final IconData icon;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = highlighted
        ? colors.onPrimaryContainer
        : colors.onSurface;
    final secondary = highlighted
        ? colors.onPrimaryContainer.withValues(alpha: .78)
        : colors.onSurfaceVariant;
    return SizedBox(
      width: width,
      child: Card(
        color: highlighted ? colors.primaryContainer : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: highlighted ? colors.primary : colors.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      topGymKnownText(context, label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: secondary),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: foreground,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    super.key,
    required this.width,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final double width;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    ),
  );
}

class _TrendChart extends StatefulWidget {
  const _TrendChart({
    required this.semanticLabel,
    required this.days,
    required this.values,
    required this.color,
    this.secondaryValues = const [],
    this.secondaryColor = const Color(0xFF059669),
    this.valueFormat,
  });

  final String semanticLabel;
  final List<DateTime> days;
  final List<double> values;
  final List<double> secondaryValues;
  final Color color;
  final Color secondaryColor;
  final String Function(int minorUnits)? valueFormat;

  @override
  State<_TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<_TrendChart> {
  int? _hoverIndex;

  @override
  Widget build(BuildContext context) {
    final nonzero =
        widget.values.any((value) => value != 0) ||
        widget.secondaryValues.any((value) => value != 0);
    if (!nonzero) return const _EmptyChart();
    // Keep long ranges readable; sum exact daily values into labeled buckets.
    final bucket = widget.days.length > 90
        ? 30
        : widget.days.length > 45
        ? 7
        : 1;
    List<double> grouped(List<double> input) => input.isEmpty
        ? []
        : [
            for (var start = 0; start < input.length; start += bucket)
              input
                  .sublist(start, math.min(start + bucket, input.length))
                  .fold<double>(0, (sum, v) => sum + v),
          ];
    final values = grouped(widget.values);
    final secondary = grouped(widget.secondaryValues);
    final days = [
      for (var i = 0; i < widget.days.length; i += bucket) widget.days[i],
    ];
    final points = days.length;
    return Semantics(
      label:
          '${widget.semanticLabel}: ${widget.values.map((value) => value.round()).join(', ')}',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final chartWidth = constraints.maxWidth;
          final index = _hoverIndex == null || points == 0
              ? null
              : _hoverIndex!.clamp(0, points - 1);
          final tooltipLeft = index == null
              ? 0.0
              : (chartWidth * (index + .5) / points - 72)
                    .clamp(0.0, (chartWidth - 144).clamp(0.0, chartWidth))
                    .toDouble();
          final tooltipText = index == null
              ? ''
              : '${TopGymDisplayFormat.date(days[index])}${bucket == 1 ? '' : ' - ${TopGymDisplayFormat.date(widget.days[math.min((index + 1) * bucket - 1, widget.days.length - 1)])}'}\n${_format(index, values)}'
                    '${secondary.isEmpty ? '' : ' / ${_format(index, secondary)}'}';
          return MouseRegion(
            onExit: (_) => setState(() => _hoverIndex = null),
            child: Column(
              children: [
                MouseRegion(
                  onHover: (event) {
                    if (points == 0 || chartWidth <= 0) return;
                    final next = (event.localPosition.dx / chartWidth * points)
                        .floor()
                        .clamp(0, points - 1);
                    if (_hoverIndex != next) setState(() => _hoverIndex = next);
                  },
                  child: SizedBox(
                    height: 136,
                    width: double.infinity,
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _TrendPainter(
                              values: values,
                              secondaryValues: secondary,
                              primary: widget.color,
                              secondary: widget.secondaryColor,
                              grid: Theme.of(context).dividerColor,
                              isDark:
                                  Theme.of(context).brightness ==
                                  Brightness.dark,
                            ),
                          ),
                        ),
                        if (index != null)
                          Positioned(
                            top: 4,
                            left: tooltipLeft,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.inverseSurface,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 5,
                                  ),
                                  child: Text(
                                    tooltipText,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onInverseSurface,
                                      fontSize: 11,
                                      height: 1.25,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (points > 0) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _dayLabel(
                          Directionality.of(context) == TextDirection.rtl
                              ? widget.days.last
                              : widget.days.first,
                        ),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      if (widget.secondaryValues.isNotEmpty)
                        Row(
                          children: [
                            _legendDot(widget.color),
                            const SizedBox(width: 4),
                            Text(
                              L10n.tr(context, 'newSubscriptions470a2c'),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            const SizedBox(width: 10),
                            _legendDot(widget.secondaryColor),
                            const SizedBox(width: 4),
                            Text(
                              L10n.tr(context, 'renewals62636a'),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      Text(
                        TopGymDisplayFormat.shortDate(
                          Directionality.of(context) == TextDirection.rtl
                              ? widget.days.first
                              : widget.days.last,
                        ),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  String _format(int index, List<double> values) {
    final value = index < values.length ? values[index].round() : 0;
    return widget.valueFormat?.call(value) ?? TopGymDisplayFormat.number(value);
  }

  Widget _legendDot(Color color) => Container(
    width: 8,
    height: 8,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );

  String _dayLabel(DateTime day) => TopGymDisplayFormat.shortDate(day);
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({
    required this.values,
    required this.secondaryValues,
    required this.primary,
    required this.secondary,
    required this.grid,
    required this.isDark,
  });

  final List<double> values;
  final List<double> secondaryValues;
  final Color primary;
  final Color secondary;
  final Color grid;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    const insets = EdgeInsets.fromLTRB(4, 10, 4, 8);
    final rect = Rect.fromLTRB(
      insets.left,
      insets.top,
      size.width - insets.right,
      size.height - insets.bottom,
    );
    final gridPaint = Paint()
      ..color = grid.withValues(alpha: isDark ? .42 : .65)
      ..strokeWidth = 1;
    for (var row = 0; row <= 3; row++) {
      final y = rect.top + rect.height * row / 3;
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), gridPaint);
    }
    final allValues = [...values, ...secondaryValues];
    if (allValues.isEmpty) return;
    final maxValue = allValues.fold<double>(0, math.max);
    final minValue = allValues.fold<double>(0, math.min);
    final span = math.max(1.0, maxValue - minValue);
    final baseline =
        rect.top + rect.height * .09 + maxValue / span * rect.height * .82;
    canvas.drawLine(
      Offset(rect.left, baseline),
      Offset(rect.right, baseline),
      gridPaint,
    );
    final barCount = math.max(values.length, secondaryValues.length);
    if (barCount == 0) return;
    final groupWidth = rect.width / barCount;
    final barWidth = math.min(
      14.0,
      groupWidth * (secondaryValues.isEmpty ? .62 : .28),
    );
    void bars(List<double> series, Color color, double offset) {
      final paint = Paint()..color = color.withValues(alpha: .84);
      for (var i = 0; i < series.length; i++) {
        final value = series[i];
        final height = (value.abs() / span) * rect.height * .82;
        final centerX = rect.left + groupWidth * (i + .5) + offset;
        final top = value >= 0 ? baseline - height : baseline;
        final bar = RRect.fromRectAndRadius(
          Rect.fromLTWH(centerX - barWidth / 2, top, barWidth, height),
          const Radius.circular(3),
        );
        canvas.drawRRect(bar, paint);
      }
    }

    if (secondaryValues.isEmpty) {
      bars(values, primary, 0);
    } else {
      bars(values, primary, -barWidth * .62);
      bars(secondaryValues, secondary, barWidth * .62);
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      values != oldDelegate.values ||
      secondaryValues != oldDelegate.secondaryValues ||
      primary != oldDelegate.primary ||
      secondary != oldDelegate.secondary ||
      grid != oldDelegate.grid ||
      isDark != oldDelegate.isDark;
}

class _BreakdownChart extends StatelessWidget {
  const _BreakdownChart({required this.items});
  final List<DashboardBreakdown> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty || items.every((item) => item.count == 0)) {
      return const _EmptyChart();
    }
    final maxSales = items
        .map((item) => item.salesMinor)
        .fold<int>(1, math.max);
    return SizedBox(
      height: 136,
      child: ListView.separated(
        itemCount: items.length,
        separatorBuilder: (_, index) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final item = items[index];
          final colors = Theme.of(context).colorScheme;
          return Tooltip(
            message:
                '${item.label}: ${TopGymDisplayFormat.number(item.count)} / ${_money(item.salesMinor)}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item.label} (${TopGymDisplayFormat.number(item.count)})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                    Text(
                      _money(item.salesMinor),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    minHeight: 6,
                    value: item.salesMinor / maxSales,
                    backgroundColor: colors.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation(colors.primary),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _money(int minor) => TopGymDisplayFormat.moneyMinor(minor);
}

class _PaymentSplitChart extends StatelessWidget {
  const _PaymentSplitChart({
    required this.cashMinor,
    required this.transferMinor,
    required this.walletMinor,
  });
  final int cashMinor;
  final int transferMinor;
  final int walletMinor;

  @override
  Widget build(BuildContext context) {
    final total = cashMinor + transferMinor + walletMinor;
    if (total == 0) return const _EmptyChart();
    final transferColor = const Color(0xFF5E8FCA);
    final walletColor = Theme.of(context).colorScheme.tertiary;
    return SizedBox(
      height: 136,
      child: Row(
        children: [
          Expanded(
            child: Center(
              child: SizedBox(
                width: 112,
                height: 112,
                child: CustomPaint(
                  painter: _DonutPainter(
                    cash: cashMinor,
                    transfer: transferMinor,
                    wallet: walletMinor,
                    cashColor: Theme.of(context).colorScheme.primary,
                    transferColor: transferColor,
                    walletColor: walletColor,
                    track: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          TopGymDisplayFormat.decimalMinor(total),
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: TopGymDisplayFormat.tabularFigures(
                            Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          TopGymDisplayFormat.currencyLabel(
                            locale: L10n.of(context).isEnglish ? 'en' : 'ar',
                          ),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _paymentLegend(
                  context,
                  Theme.of(context).colorScheme.primary,
                  L10n.tr(context, 'cashbaaa80'),
                  cashMinor,
                  total,
                ),
                if (walletMinor != 0) ...[
                  const SizedBox(height: 8),
                  _paymentLegend(
                    context,
                    walletColor,
                    L10n.tr(context, 'storeWallet'),
                    walletMinor,
                    total,
                  ),
                ],
                const SizedBox(height: 8),
                _paymentLegend(
                  context,
                  transferColor,
                  L10n.tr(context, 'transfer0326e4'),
                  transferMinor,
                  total,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentLegend(
    BuildContext context,
    Color color,
    String label,
    int value,
    int total,
  ) => Row(
    children: [
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 7),
      Expanded(child: Text(label)),
      Text(
        '${TopGymDisplayFormat.moneyMinor(value)} · ${TopGymDisplayFormat.number((100 * value / total).round())}%',
        style: TopGymDisplayFormat.tabularFigures(
          Theme.of(context).textTheme.labelSmall,
        ),
      ),
    ],
  );
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.cash,
    required this.transfer,
    required this.wallet,
    required this.cashColor,
    required this.transferColor,
    required this.walletColor,
    required this.track,
  });

  final int cash;
  final int transfer;
  final int wallet;
  final Color cashColor;
  final Color transferColor;
  final Color walletColor;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    const stroke = 15.0;
    final ring = rect.deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(ring, 0, math.pi * 2, false, paint..color = track);
    final total = cash + transfer + wallet;
    if (total <= 0) return;
    final cashSweep = math.pi * 2 * cash / total;
    canvas.drawArc(
      ring,
      -math.pi / 2,
      cashSweep,
      false,
      paint..color = cashColor,
    );
    if (transfer > 0) {
      canvas.drawArc(
        ring,
        -math.pi / 2 + cashSweep,
        math.pi * 2 * transfer / total,
        false,
        paint..color = transferColor,
      );
    }
    if (wallet > 0) {
      canvas.drawArc(
        ring,
        -math.pi / 2 + cashSweep + math.pi * 2 * transfer / total,
        math.pi * 2 * wallet / total,
        false,
        paint..color = walletColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      cash != oldDelegate.cash ||
      transfer != oldDelegate.transfer ||
      wallet != oldDelegate.wallet ||
      cashColor != oldDelegate.cashColor ||
      transferColor != oldDelegate.transferColor ||
      walletColor != oldDelegate.walletColor ||
      track != oldDelegate.track;
}

class _RecentCollectionsCard extends StatelessWidget {
  const _RecentCollectionsCard({
    super.key,
    required this.width,
    required this.items,
    required this.clock,
    required this.onTap,
  });

  final double width;
  final List<DashboardMemberAlert> items;
  final BusinessClock clock;
  final ValueChanged<DashboardMemberAlert> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final visibleRows = math.min(items.length, 5);
    Widget cell(String text, {bool bold = false, int flex = 1}) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ),
    );

    return SizedBox(
      width: width,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                L10n.tr(context, 'recentCollections025f5a'),
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: .06),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    cell(L10n.tr(context, 'member02e6a3'), bold: true, flex: 2),
                    cell(L10n.tr(context, 'paymentMethodc37662'), bold: true),
                    cell(L10n.tr(context, 'dated94d70'), bold: true),
                    cell(L10n.tr(context, 'amount070521'), bold: true),
                  ],
                ),
              ),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    L10n.tr(context, 'noCollectionsInThisPeriodbd900f'),
                    textAlign: TextAlign.center,
                  ),
                )
              else
                SizedBox(
                  height: visibleRows * 64,
                  child: Scrollbar(
                    child: ListView.builder(
                      key: const ValueKey('dashboard-collections-list'),
                      itemCount: items.length,
                      itemExtent: 64,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return InkWell(
                          onTap: () => onTap(item),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: colors.outlineVariant.withValues(
                                    alpha: .5,
                                  ),
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    child: Row(
                                      children: [
                                        UserAvatar(
                                          photoPath: item.photoPath,
                                          size: 34,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '${item.name}\n${item.memberCode}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                cell(
                                  item.description == 'cash'
                                      ? L10n.tr(context, 'cashbaaa80')
                                      : item.description == 'transfer'
                                      ? L10n.tr(context, 'transfer0326e4')
                                      : '—',
                                ),
                                cell(
                                  item.date == null
                                      ? '—'
                                      : TopGymDisplayFormat.date(
                                          clock.cairoLocalDateTime(item.date!),
                                        ),
                                ),
                                cell(
                                  TopGymDisplayFormat.moneyMinor(
                                    item.valueMinor,
                                  ),
                                  bold: true,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlertListCard extends StatelessWidget {
  const _AlertListCard({
    super.key,
    required this.width,
    required this.title,
    required this.emptyText,
    required this.items,
    required this.clock,
    required this.onTap,
    this.monetary = false,
  });

  final double width;
  final String title;
  final String emptyText;
  final List<DashboardMemberAlert> items;
  final BusinessClock clock;
  final bool monetary;
  final ValueChanged<DashboardMemberAlert> onTap;

  @override
  Widget build(BuildContext context) {
    final visibleRows = math.min(items.length, 5);
    return SizedBox(
      width: width,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 8),
                child: Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    emptyText,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                SizedBox(
                  height: visibleRows * 64,
                  child: Scrollbar(
                    child: ListView.builder(
                      key: ValueKey('dashboard-list-${title.hashCode}'),
                      itemCount: items.length,
                      itemExtent: 64,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return Container(
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: Theme.of(context)
                                    .colorScheme
                                    .outlineVariant
                                    .withValues(alpha: .5),
                              ),
                            ),
                          ),
                          child: ListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            leading: UserAvatar(
                              photoPath: item.photoPath,
                              size: 36,
                            ),
                            onTap: () => onTap(item),
                            title: Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              [
                                item.memberCode,
                                if (item.description != null &&
                                    item.description!.isNotEmpty)
                                  item.description!,
                                if (item.date != null)
                                  TopGymDisplayFormat.date(
                                    clock.cairoLocalDateTime(item.date!),
                                  ),
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: monetary
                                ? Text(
                                    _money(item.valueMinor),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  )
                                : const Icon(Icons.chevron_left_rounded),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _money(int minor) => TopGymDisplayFormat.moneyMinor(minor);
}

class _AnalyticsStateMessage extends StatelessWidget {
  const _AnalyticsStateMessage({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(
            icon,
            size: 30,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          Text(
            topGymKnownText(context, title),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(detail, textAlign: TextAlign.center),
          ?action,
        ],
      ),
    ),
  );
}

class _EmptyChart extends StatelessWidget {
  const _EmptyChart();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 136,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.insert_chart_outlined_rounded,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 6),
          Text(
            topGymKnownText(
              context,
              L10n.tr(context, 'noDataForThisPeriod2644da'),
            ),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}
