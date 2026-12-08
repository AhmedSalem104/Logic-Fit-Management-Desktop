import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';
import '../../reports/domain/gym_report.dart';
import 'session_components.dart';

/// Compact presentation of the existing report; no financial calculations.
class SessionHistoryBody extends StatelessWidget {
  const SessionHistoryBody({
    super.key,
    required this.future,
    required this.onRetry,
    required this.onOpen,
    required this.page,
    required this.pageSize,
    required this.onPage,
    required this.onPageSize,
  });
  final Future<GymReport>? future;
  final VoidCallback onRetry;
  final void Function(GymReport, GymReportRow) onOpen;
  final int page, pageSize;
  final ValueChanged<int> onPage, onPageSize;

  @override
  Widget build(BuildContext context) => FutureBuilder<GymReport>(
    future: future,
    builder: (context, snapshot) {
      String t(String k) => L10n.tr(context, k);
      if (snapshot.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.all(48),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (snapshot.hasError) {
        return SessionPanel(
          child: Column(
            children: [
              Text(L10n.of(context).error(snapshot.error)),
              TextButton(onPressed: onRetry, child: Text(t('retry2e47b5'))),
            ],
          ),
        );
      }
      final report = snapshot.requireData;
      final c = Theme.of(context).colorScheme;
      const primary = [
        'sessionCount',
        'sessionSales',
        'sessionNet',
        'sessionRefunded',
      ];
      String metric(String key, int value) =>
          ['sessionCount', 'sessionVisits'].contains(key)
          ? '$value'
          : GymReport.money(value);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              '${report.branchName} · ${report.scopeLabel}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 850
                  ? 4
                  : constraints.maxWidth >= 400
                  ? 2
                  : 1;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final key in primary)
                    SizedBox(
                      width:
                          (constraints.maxWidth - 12 * (columns - 1)) / columns,
                      child: SessionPanel(
                        highlight: key == 'sessionNet',
                        child: SessionValue(
                          label: t(key),
                          value: metric(key, report.metrics[key] ?? 0),
                          emphasize: true,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Material(
            type: MaterialType.transparency,
            child: ExpansionTile(
              key: const PageStorageKey('session-extra-statistics'),
              tilePadding: const EdgeInsets.symmetric(horizontal: 12),
              title: Text(t('sessionStatistics')),
              leading: const Icon(Icons.query_stats_rounded),
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: LayoutBuilder(
                    builder: (context, constraints) => Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        for (final e in report.metrics.entries.where(
                          (e) => !primary.contains(e.key),
                        ))
                          SizedBox(
                            width: math.min(210, constraints.maxWidth),
                            child: SessionValue(
                              label: t(e.key),
                              value: metric(e.key, e.value),
                            ),
                          ),
                        for (final group in report.breakdowns.entries)
                          SizedBox(
                            width: math.min(360, constraints.maxWidth),
                            child: SessionValue(
                              label: t(group.key),
                              value: group.value.entries
                                  .map((e) => '${e.key}: ${e.value}')
                                  .join('  ·  '),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (report.rows.isEmpty)
            SessionPanel(
              child: Padding(
                padding: const EdgeInsets.all(36),
                child: Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.receipt_long_outlined,
                        size: 36,
                        color: c.onSurfaceVariant,
                      ),
                      const SizedBox(height: 12),
                      Text(t('noRecordsMatchTheseFilters205cf4')),
                    ],
                  ),
                ),
              ),
            )
          else
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: c.surface,
                border: Border.all(color: c.outlineVariant),
                borderRadius: BorderRadius.circular(16),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const flexes = [3, 2, 2.5, 1.7, 1.7, 1.5, 2, 1];
                  Widget cells(List<Widget> values) => Row(
                    children: [
                      for (var i = 0; i < values.length; i++)
                        Expanded(
                          flex: (flexes[i] * 10).toInt(),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Center(child: values[i]),
                          ),
                        ),
                    ],
                  );
                  Widget text(String value, {bool bold = false}) => Text(
                    value,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                    ),
                  );
                  Widget stack(String first, String second) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      text(first, bold: true),
                      const SizedBox(height: 4),
                      text(second),
                    ],
                  );
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: math.max(1040, constraints.maxWidth),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            color: c.primary.withValues(alpha: .08),
                            child: cells([
                              for (final k in [
                                'sessionVisitor',
                                'packagebcbc89',
                                'sessionDateStaff',
                                'sessionPrice',
                                'sessionCollected',
                                'sessionRefunded',
                                'statusd63704',
                                'sessionActions',
                              ])
                                text(t(k), bold: true),
                            ]),
                          ),
                          for (final row in report.rows)
                            Builder(
                              builder: (context) {
                                final v = report.localizedCells(
                                  row,
                                  L10n.of(context),
                                );
                                return Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    key: ValueKey('report-row-${row.id}'),
                                    onTap: () => onOpen(report, row),
                                    child: Container(
                                      constraints: const BoxConstraints(
                                        minHeight: 76,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        border: Border(
                                          top: BorderSide(
                                            color: c.outlineVariant.withValues(
                                              alpha: .55,
                                            ),
                                          ),
                                        ),
                                      ),
                                      child: cells([
                                        Tooltip(
                                          message: row.id,
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              text(
                                                v[1] == '—'
                                                    ? t('sessionAnonymous')
                                                    : v[1],
                                                bold: true,
                                              ),
                                              text(
                                                '${v[2]} · #${row.id.substring(0, math.min(8, row.id.length))}',
                                              ),
                                            ],
                                          ),
                                        ),
                                        text(v[3], bold: true),
                                        stack(v[8], v[9]),
                                        text(v[4], bold: true),
                                        stack(v[5], v[11]),
                                        text(v[6]),
                                        SessionBadge(
                                          label: v[10],
                                          active: row.cells[10] == 'paid',
                                        ),
                                        IconButton(
                                          tooltip: t('sessionDetails'),
                                          onPressed: () => onOpen(report, row),
                                          icon: const Icon(
                                            Icons.visibility_outlined,
                                            size: 20,
                                          ),
                                        ),
                                      ]),
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Text(
                L10n.tr(context, 'results4b1f2a', [report.count, '']),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButton<int>(
                    value: pageSize,
                    items: [
                      for (final n in [10, 25, 50])
                        DropdownMenuItem(
                          value: n,
                          child: Text(L10n.tr(context, 'rows43b7e0', [n])),
                        ),
                    ],
                    onChanged: (n) {
                      if (n != null) onPageSize(n);
                    },
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    tooltip: t('previousPagef42b4e'),
                    onPressed: page == 0 ? null : () => onPage(page - 1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text(
                    '${TopGymDisplayFormat.number(page + 1)} / ${TopGymDisplayFormat.number(math.max(1, (report.count / pageSize).ceil()))}',
                  ),
                  IconButton(
                    tooltip: t('nextPagedaebc8'),
                    onPressed: (page + 1) * pageSize >= report.count
                        ? null
                        : () => onPage(page + 1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ],
          ),
        ],
      );
    },
  );
}
