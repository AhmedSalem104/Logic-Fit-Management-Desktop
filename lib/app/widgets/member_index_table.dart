import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/repositories/gym_repository.dart';
import '../../design_system/formatters/top_gym_display_format.dart';
import '../theme/top_gym_theme.dart';
import 'user_avatar.dart';

/// Presentation of repository summaries only: all actions and accounting stay
/// in the existing member workflow. The two axes scroll independently.
class MemberIndexTable extends StatefulWidget {
  const MemberIndexTable({
    super.key,
    required this.rows,
    required this.businessDate,
    required this.onOpen,
    required this.actions,
    required this.statusBadge,
  });

  final List<MemberSummary> rows;
  final DateTime businessDate;
  final ValueChanged<MemberSummary> onOpen;
  final Widget Function(MemberSummary) actions;
  final Widget Function(String) statusBadge;

  @override
  State<MemberIndexTable> createState() => _MemberIndexTableState();
}

class _MemberIndexTableState extends State<MemberIndexTable> {
  final _horizontal = ScrollController();
  final _vertical = ScrollController();
  String? _selectedId;
  static const _weights = [20, 23, 16, 18, 16, 18];
  static List<String> get _headings => [
    L10n.t('member02e6a3'),
    L10n.t('latestMembership9e618f'),
    L10n.t('statusDaysRemaining856dfc'),
    L10n.t('latestMembershipAccount6e53b8'),
    L10n.t('memberFreezescdfa05'),
    L10n.t('actions732b0b'),
  ];

  @override
  void dispose() {
    _horizontal.dispose();
    _vertical.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.5);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math
            .max(constraints.maxWidth, 1060 * math.min(scale, 1.4))
            .toDouble();
        return Scrollbar(
          controller: _horizontal,
          thumbVisibility: width > constraints.maxWidth,
          notificationPredicate: (notification) =>
              notification.metrics.axis == Axis.horizontal,
          child: SingleChildScrollView(
            controller: _horizontal,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: width,
              height: constraints.maxHeight,
              child: Column(
                children: [
                  Container(
                    key: const Key('members-grouped-header'),
                    height: 44 * scale,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: .055),
                      border: Border(
                        bottom: BorderSide(color: colors.outlineVariant),
                      ),
                    ),
                    child: Row(
                      children: [
                        for (var index = 0; index < _headings.length; index++)
                          Expanded(
                            flex: _weights[index],
                            child: Semantics(
                              header: true,
                              child: Text(
                                _headings[index],
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: colors.onSurface,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Scrollbar(
                      controller: _vertical,
                      child: ListView.builder(
                        controller: _vertical,
                        padding: const EdgeInsets.only(bottom: 12),
                        itemCount: widget.rows.length,
                        itemBuilder: (context, index) =>
                            _row(context, widget.rows[index], scale),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, MemberSummary row, double scale) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sub = row.latestSubscription;
    final current = row.currentSubscription;
    // Business dates are date-only. UTC component subtraction avoids DST
    // making an inclusive calendar day appear one day shorter.
    final days = current == null
        ? null
        : DateTime.utc(
                    current.endDateInclusive.year,
                    current.endDateInclusive.month,
                    current.endDateInclusive.day,
                  )
                  .difference(
                    DateTime.utc(
                      widget.businessDate.year,
                      widget.businessDate.month,
                      widget.businessDate.day,
                    ),
                  )
                  .inDays +
              1;
    final remaining = (3 - row.freezesUsed).clamp(0, 3);
    final selected = _selectedId == row.member.id;
    final cells = <Widget>[
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          UserAvatar(photoPath: row.photoPath, size: 38),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _text(context, row.member.name, strong: true),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: _text(context, row.member.phone, secondary: true),
                ),
                _text(
                  context,
                  row.member.memberCode,
                  secondary: true,
                  size: 10,
                ),
              ],
            ),
          ),
        ],
      ),
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _text(
            context,
            sub?.planNameSnapshot ??
                L10n.tr(context, 'noActiveMembership820349'),
            strong: true,
          ),
          _text(
            context,
            sub?.membershipTypeNameSnapshot ?? '—',
            secondary: true,
            size: 11,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _dateCell(
                  context,
                  L10n.tr(context, 'start76f96e'),
                  sub?.startDate,
                ),
              ),
              Container(width: 1, height: 22, color: colors.outlineVariant),
              Expanded(
                child: _dateCell(
                  context,
                  L10n.tr(context, 'expiry653f67'),
                  sub?.endDateInclusive,
                ),
              ),
            ],
          ),
        ],
      ),
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          widget.statusBadge(row.status),
          const SizedBox(height: 6),
          _text(
            context,
            days == null
                ? L10n.tr(context, 'noActiveMembership3dfb15')
                : L10n.tr(context, 'daysRemaining7cbaed', [days]),
            secondary: true,
            size: 11,
          ),
        ],
      ),
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _text(
            context,
            L10n.tr(context, 'paid5706b1', [_money(row.paidMinor)]),
            size: 11,
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: row.outstandingMinor > 0
                  ? TopGymSemanticColors.warning.withValues(alpha: .1)
                  : colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(TopGymRadius.small),
            ),
            child: _text(
              context,
              L10n.tr(context, 'balancef0914b', [_money(row.outstandingMinor)]),
              strong: row.outstandingMinor > 0,
              size: 11,
            ),
          ),
        ],
      ),
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _text(
            context,
            L10n.tr(context, 'usedacfd39', [row.freezesUsed]),
            size: 11,
          ),
          const SizedBox(height: 6),
          _text(
            context,
            L10n.tr(context, 'balancef0914b', [remaining]),
            strong: true,
            size: 11,
          ),
          _text(
            context,
            L10n.tr(context, 'lifetimeAllowance63bc4c'),
            secondary: true,
            size: 10,
          ),
        ],
      ),
      Center(child: widget.actions(row)),
    ];
    return Semantics(
      selected: selected,
      child: Material(
        color: selected
            ? colors.primary.withValues(alpha: .065)
            : colors.surface,
        child: InkWell(
          key: ValueKey('member-row-${row.member.id}'),
          mouseCursor: SystemMouseCursors.click,
          hoverColor: colors.primary.withValues(alpha: .035),
          onTap: () {
            setState(() => _selectedId = row.member.id);
            widget.onOpen(row);
          },
          child: Container(
            height: 84 * scale,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: .65),
                ),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < cells.length; i++)
                  Expanded(
                    flex: _weights[i],
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: i == 5 ? 4 : 8),
                      decoration: BoxDecoration(
                        border: i == 0
                            ? null
                            : BorderDirectional(
                                start: BorderSide(
                                  color: colors.outlineVariant.withValues(
                                    alpha: .35,
                                  ),
                                ),
                              ),
                      ),
                      child: cells[i],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dateCell(BuildContext context, String label, DateTime? date) =>
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _text(context, label, secondary: true, size: 10),
          _text(
            context,
            date == null ? '—' : TopGymDisplayFormat.date(date),
            size: 10,
          ),
        ],
      );

  Widget _text(
    BuildContext context,
    String value, {
    bool strong = false,
    bool secondary = false,
    double? size,
  }) => Tooltip(
    message: value,
    child: Text(
      value,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        fontSize: size,
        fontWeight: strong ? FontWeight.w800 : FontWeight.w500,
        color: secondary
            ? Theme.of(context).colorScheme.onSurfaceVariant
            : null,
      ),
    ),
  );

  String _money(int amount) => TopGymDisplayFormat.moneyMinor(amount);
}
