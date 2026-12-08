import '../../sessions/presentation/session_dialogs.dart';
import '../../sessions/presentation/session_history_body.dart';
import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../app/providers.dart';
import '../../../app/services/logic_fit_print_service.dart';
import '../../../app/widgets/compact_filter_tabs.dart';
import '../../../app/widgets/top_gym_date_range_picker.dart';
import '../../../app/widgets/top_gym_notification.dart';
import '../../../app/navigation/navigation_service.dart';
import '../../../app/widgets/workspace_list_toolbar.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';
import '../../../data/repositories/gym_repository.dart';
import '../../../security/app_permission_catalog.dart';
import '../domain/gym_report.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({
    super.key,
    required this.actorId,
    required this.canManageFinance,
    this.permissions,
    this.isActive = true,
    this.initialKind = GymReportKind.members,
    this.onlyKind = false,
    this.assistantRecordSelection,
  });
  final String actorId;
  final bool canManageFinance;
  final Set<String>? permissions;
  final bool isActive;
  final GymReportKind initialKind;
  final bool onlyKind;
  final AssistantRecordSelection? assistantRecordSelection;
  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  late GymReportKind _kind;
  String _planId = '', _staffId = '';
  bool _ascending = false;
  Future<List<Map<String, Object?>>>? _plans, _staff;
  String? _recordId;
  int? _handledAssistantRecordRequest;
  @override
  void initState() {
    super.initState();
    final selection = widget.assistantRecordSelection;
    _kind = selection?.reportKind ?? widget.initialKind;
    if (selection?.reportKind != null) {
      _recordId = selection!.id;
      _handledAssistantRecordRequest = selection.requestId;
      _period = 'all';
    }
  }

  final _search = TextEditingController();
  Timer? _debounce;
  GymRepository? _repository;
  Future<GymReport>? _future;
  String _status = '', _period = 'month';
  DateTime? _customStart, _customEnd;
  int _page = 0, _pageSize = 25;
  bool _exporting = false;
  bool _can(String permission) =>
      widget.permissions?.contains(permission) ?? false;

  @override
  void didUpdateWidget(covariant ReportsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selection = widget.assistantRecordSelection;
    if (selection?.reportKind != null &&
        selection?.requestId != oldWidget.assistantRecordSelection?.requestId &&
        selection?.requestId != _handledAssistantRecordRequest) {
      _handledAssistantRecordRequest = selection!.requestId;
      _kind = selection.reportKind!;
      _recordId = selection.id;
      _status = '';
      _planId = '';
      _staffId = '';
      _search.clear();
      _period = 'all';
      _page = 0;
      if (_repository != null) {
        _future = _repository!.readReport(_filter, actor: widget.actorId);
      }
      return;
    }
    if (widget.isActive && !oldWidget.isActive && _repository != null) {
      _future = _repository!.readReport(_filter, actor: widget.actorId);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  GymReportFilter get _filter {
    final clock = ref.read(businessClockProvider);
    final today = clock.cairoDate(clock.nowUtc());
    final start = switch (_period) {
      'today' => today,
      'week' => DateTime(today.year, today.month, today.day - 6),
      'month' => DateTime(today.year, today.month),
      'year' => DateTime(today.year),
      'custom' => _customStart,
      _ => null,
    };
    return GymReportFilter(
      kind: _kind,
      planId: _planId,
      staffId: _staffId,
      ascending: _ascending,
      start: start,
      end: start == null
          ? null
          : _period == 'custom'
          ? _customEnd
          : today,
      search: _search.text,
      status: _status,
      page: _page,
      pageSize: _pageSize,
      recordId: _recordId,
    );
  }

  void _reload({bool reset = false}) {
    if (reset) _page = 0;
    setState(() {
      _future = _repository!.readReport(_filter, actor: widget.actorId);
    });
  }

  Future<void> _periodChanged(String value) async {
    if (value == 'custom') {
      final today = ref
          .read(businessClockProvider)
          .cairoDate(DateTime.now().toUtc());
      final range = await showTopGymDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: DateTime(today.year + 5),
        initialDateRange: DateTimeRange(
          start: _customStart ?? DateTime(today.year, today.month),
          end: _customEnd ?? today,
        ),
      );
      if (!mounted || range == null) return;
      _customStart = range.start;
      _customEnd = range.end;
    }
    _period = value;
    _reload(reset: true);
  }

  Future<void> _print() async {
    if (!_can(AppPermissionCatalog.reportsExport)) return;
    if (_exporting) return;
    final filter = _filter;
    final repository = _repository!;
    final settings = ref.read(systemSettingsProvider);
    setState(() => _exporting = true);
    try {
      final report = await repository.readReport(
        filter,
        actor: widget.actorId,
        exportAll: true,
      );
      const service = LogicFitPrintService();
      final bytes = await service.buildReportPdf(
        report: report,
        settings: settings,
      );
      if (!mounted || repository != _repository) return;
      await showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          child: SizedBox(
            width: 1000,
            height: 760,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          L10n.t('preview9ed80b', [filter.kind.title]),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          try {
                            await service.savePdf(
                              bytes: bytes,
                              suggestedName: 'LogicFit-${filter.kind.name}.pdf',
                            );
                          } catch (e) {
                            if (context.mounted) {
                              TopGymNotification.show(
                                context,
                                L10n.t('couldNotSavePdf06d9fd', [
                                  L10n.current.error(e),
                                ]),
                                type: TopGymNotificationType.error,
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.download_outlined),
                        label: Text(L10n.t('savePdfd65acb')),
                      ),
                      IconButton(
                        tooltip: L10n.t('closePreview03f658'),
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PdfPreview(
                    build: (_) async => bytes,
                    canChangePageFormat: false,
                    canChangeOrientation: false,
                    allowSharing: false,
                    pdfFileName: 'LogicFit-${filter.kind.name}.pdf',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        TopGymNotification.show(
          context,
          L10n.t('couldNotPrepareReport6e6d43', [L10n.current.error(e)]),
          type: TopGymNotificationType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(gymRepositoryProvider);
    if (_repository != repository) {
      _repository = repository;
      _plans = ref.read(sessionsRepositoryProvider).reportPriceOptions();
      _staff = ref.read(sessionsRepositoryProvider).reportStaffOptions();
      _page = 0;
      _future = repository.readReport(_filter, actor: widget.actorId);
    }
    final colors = Theme.of(context).colorScheme;
    if (_kind == GymReportKind.sessions) return _sessionsWorkspace();
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      L10n.tr(
                        context,
                        widget.onlyKind
                            ? 'sessionHistory'
                            : 'reportsAnalytics610438',
                      ),
                      key: const ValueKey('reports-title'),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      L10n.tr(
                        context,
                        'actualRecordsCurrentBranchPrintAll0fd9ee',
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                key: const ValueKey('report-print'),
                onPressed: _exporting ? null : _print,
                icon: _exporting
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.print_outlined),
                label: Text(L10n.tr(context, 'printPdf9eff1c')),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (!widget.onlyKind)
            CompactFilterTabs<GymReportKind>(
              key: const ValueKey('report-tabs'),
              options: [
                for (final kind in GymReportKind.values)
                  if (!kind.financial ||
                      _can(AppPermissionCatalog.reportsFinancial))
                    FilterTabOption(value: kind, label: kind.title),
              ],
              selectedValue: _kind,
              onChanged: (kind) {
                _kind = kind;
                _recordId = null;
                _status = '';
                _planId = '';
                _staffId = '';
                _search.clear();
                _debounce?.cancel();
                _period =
                    kind == GymReportKind.catalog ||
                        kind == GymReportKind.balances
                    ? 'all'
                    : 'month';
                _reload(reset: true);
              },
            ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: widget.onlyKind ? 180 : 230),
            child: SingleChildScrollView(
              child: WorkspaceListToolbar(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) => Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: math.min(300, constraints.maxWidth),
                            child: TextField(
                              key: const ValueKey('report-search'),
                              controller: _search,
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: L10n.tr(context, 'searchf71a2f', [
                                  _kind.title,
                                ]),
                                prefixIcon: const Icon(Icons.search),
                                suffixIcon: IconButton(
                                  tooltip: L10n.tr(
                                    context,
                                    'clearSearch2d8ed6',
                                  ),
                                  onPressed: () {
                                    _search.clear();
                                    _recordId = null;
                                    _debounce?.cancel();
                                    _reload(reset: true);
                                  },
                                  icon: const Icon(Icons.close, size: 18),
                                ),
                              ),
                              onChanged: (_) {
                                _recordId = null;
                                _debounce?.cancel();
                                _debounce = Timer(
                                  const Duration(milliseconds: 500),
                                  () {
                                    if (mounted) _reload(reset: true);
                                  },
                                );
                              },
                            ),
                          ),
                          SizedBox(
                            width: math.min(580, constraints.maxWidth),
                            child: CompactFilterTabs<String>(
                              options: [
                                FilterTabOption(
                                  value: 'today',
                                  label: L10n.tr(context, 'todayb76444'),
                                ),
                                FilterTabOption(
                                  value: 'week',
                                  label: L10n.tr(context, 'lastDays551b43'),
                                ),
                                FilterTabOption(
                                  value: 'month',
                                  label: L10n.tr(context, 'thisMonthb75238'),
                                ),
                                FilterTabOption(
                                  value: 'year',
                                  label: L10n.tr(context, 'thisYear795ee8'),
                                ),
                                FilterTabOption(
                                  value: 'custom',
                                  label: L10n.tr(context, 'customPeriod7f6599'),
                                ),
                                FilterTabOption(
                                  value: 'all',
                                  label: L10n.tr(context, 'allDatesa214cd'),
                                ),
                              ],
                              selectedValue: _period,
                              onChanged: _periodChanged,
                            ),
                          ),
                          IconButton(
                            tooltip: L10n.tr(context, 'refreshReport71ce0c'),
                            onPressed: _reload,
                            icon: const Icon(Icons.refresh),
                          ),
                        ],
                      ),
                    ),
                    if (_kind == GymReportKind.sessions) ...[
                      Text(
                        L10n.tr(context, 'sessionBranchScope'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      FutureBuilder(
                        future: _plans,
                        builder: (context, s) => CompactFilterTabs<String>(
                          options: [
                            FilterTabOption(
                              value: '',
                              label: L10n.tr(context, 'sessionAllPackages'),
                            ),
                            for (final p in s.data ?? <Map<String, Object?>>[])
                              FilterTabOption(
                                value: p['plan_id'] as String,
                                label: '${p['plan_name']}',
                              ),
                          ],
                          selectedValue: _planId,
                          onChanged: (v) {
                            _planId = v;
                            _reload(reset: true);
                          },
                        ),
                      ),
                      FutureBuilder(
                        future: _staff,
                        builder: (context, s) => CompactFilterTabs<String>(
                          options: [
                            FilterTabOption(
                              value: '',
                              label: L10n.tr(context, 'sessionAllStaff'),
                            ),
                            for (final u in s.data ?? <Map<String, Object?>>[])
                              FilterTabOption(
                                value: u['id'] as String,
                                label: '${u['display_name']}',
                              ),
                          ],
                          selectedValue: _staffId,
                          onChanged: (v) {
                            _staffId = v;
                            _reload(reset: true);
                          },
                        ),
                      ),
                      CompactFilterTabs<bool>(
                        options: [
                          FilterTabOption(
                            value: false,
                            label: L10n.tr(context, 'sessionNewest'),
                          ),
                          FilterTabOption(
                            value: true,
                            label: L10n.tr(context, 'sessionOldest'),
                          ),
                        ],
                        selectedValue: _ascending,
                        onChanged: (v) {
                          _ascending = v;
                          _reload(reset: true);
                        },
                      ),
                    ],
                    if (_kind.statuses.isNotEmpty)
                      CompactFilterTabs<String>(
                        options: [
                          FilterTabOption(
                            value: '',
                            label: L10n.tr(context, 'all11fdef'),
                          ),
                          for (final entry in _kind.statuses.entries)
                            FilterTabOption(
                              value: entry.key,
                              label: entry.value,
                            ),
                        ],
                        selectedValue: _status,
                        onChanged: (value) {
                          _status = value;
                          _reload(reset: true);
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: FutureBuilder<GymReport>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          L10n.tr(context, 'couldNotLoadReport5ab0b5', [
                            L10n.of(context).error(snapshot.error),
                          ]),
                          textAlign: TextAlign.center,
                        ),
                        TextButton(
                          onPressed: _reload,
                          child: Text(L10n.tr(context, 'retry2e47b5')),
                        ),
                      ],
                    ),
                  );
                }
                final report = snapshot.requireData;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${report.branchName} · ${report.scopeLabel}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (report.metrics.isNotEmpty)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 116),
                        child: SingleChildScrollView(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final metric in report.metrics.entries)
                                Chip(
                                  label: Text(
                                    '${L10n.tr(context, metric.key)}: ${['sessionCount', 'sessionVisits'].contains(metric.key) ? TopGymDisplayFormat.number(metric.value) : GymReport.money(metric.value)}',
                                  ),
                                ),
                              for (final group in report.breakdowns.entries)
                                Tooltip(
                                  message: group.value.entries
                                      .map(
                                        (e) =>
                                            '${e.key}: ${TopGymDisplayFormat.number(e.value)}',
                                      )
                                      .join(' ? '),
                                  child: Chip(
                                    label: Text(
                                      '${L10n.tr(context, group.key)}: ${group.value.entries.map((e) => '${e.key} (${TopGymDisplayFormat.number(e.value)})').join(' ? ')}',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surface,
                          border: Border.all(color: colors.outlineVariant),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: report.rows.isEmpty
                            ? Center(
                                child: Text(
                                  L10n.tr(
                                    context,
                                    'noRecordsMatchTheseFilters205cf4',
                                  ),
                                ),
                              )
                            : _ReportRowsTable(
                                report: report,
                                colorScheme: colors,
                                onRowTap: _kind == GymReportKind.sessions
                                    ? (row) => showSessionDetails(
                                        context,
                                        repository: ref.read(
                                          sessionsRepositoryProvider,
                                        ),
                                        report: report,
                                        row: row,
                                        canManage: _can(
                                          AppPermissionCatalog.sessionsCancel,
                                        ),
                                        fromReports: true,
                                        onChanged: () {
                                          _reload();
                                          ref.invalidate(
                                            dashboardSummaryProvider,
                                          );
                                          ref.invalidate(
                                            dashboardAnalyticsProvider,
                                          );
                                        },
                                      )
                                    : null,
                              ),
                      ),
                    ),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      children: [
                        Text(
                          L10n.tr(context, 'results4b1f2a', [
                            TopGymDisplayFormat.number(report.count),
                            report.totalMinor == null
                                ? ''
                                : L10n.tr(context, 'total6462fc', [
                                    GymReport.money(report.totalMinor!),
                                  ]),
                          ]),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            DropdownButton<int>(
                              value: _pageSize,
                              items: [
                                for (final n in [10, 25, 50])
                                  DropdownMenuItem(
                                    value: n,
                                    child: Text(
                                      L10n.tr(context, 'rows43b7e0', [n]),
                                    ),
                                  ),
                              ],
                              onChanged: (n) {
                                if (n != null) {
                                  _pageSize = n;
                                  _reload(reset: true);
                                }
                              },
                            ),
                            IconButton(
                              tooltip: L10n.tr(context, 'previousPagef42b4e'),
                              onPressed: _page == 0
                                  ? null
                                  : () {
                                      _page--;
                                      _reload();
                                    },
                              icon: const Icon(Icons.chevron_right),
                            ),
                            Text(
                              '${TopGymDisplayFormat.number(_page + 1)} / ${TopGymDisplayFormat.number(math.max(1, (report.count / _pageSize).ceil()))}',
                            ),
                            IconButton(
                              tooltip: L10n.tr(context, 'nextPagedaebc8'),
                              onPressed: (_page + 1) * _pageSize >= report.count
                                  ? null
                                  : () {
                                      _page++;
                                      _reload();
                                    },
                              icon: const Icon(Icons.chevron_left),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _sessionsWorkspace() {
    String t(String k) => L10n.tr(context, k);
    Widget filterLine(String label, Widget tabs) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(label, style: Theme.of(context).textTheme.labelMedium),
          ),
          Expanded(child: tabs),
        ],
      ),
    );
    return SingleChildScrollView(
      key: const PageStorageKey('session-history-scroll'),
      padding: EdgeInsets.all(widget.onlyKind ? 0 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.onlyKind) ...[
            Text(
              t('reportsAnalytics610438'),
              key: const ValueKey('reports-title'),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            CompactFilterTabs<GymReportKind>(
              key: const ValueKey('report-tabs'),
              options: [
                for (final k in GymReportKind.values.where(
                  (k) =>
                      _can(AppPermissionCatalog.reportsFinancial) ||
                      !k.financial,
                ))
                  FilterTabOption(value: k, label: k.title),
              ],
              selectedValue: _kind,
              onChanged: (kind) {
                _kind = kind;
                _recordId = null;
                _status = '';
                _planId = '';
                _staffId = '';
                _search.clear();
                _debounce?.cancel();
                _period =
                    kind == GymReportKind.catalog ||
                        kind == GymReportKind.balances
                    ? 'all'
                    : 'month';
                _reload(reset: true);
              },
            ),
            const SizedBox(height: 12),
          ],
          WorkspaceListToolbar(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, c) => Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: math.min(360, c.maxWidth),
                        child: TextField(
                          key: const ValueKey('report-search'),
                          controller: _search,
                          decoration: InputDecoration(
                            hintText: t('sessionSearch'),
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: IconButton(
                              tooltip: t('clearSearch2d8ed6'),
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () {
                                _search.clear();
                                _recordId = null;
                                _debounce?.cancel();
                                _reload(reset: true);
                              },
                            ),
                          ),
                          onChanged: (_) {
                            _recordId = null;
                            _debounce?.cancel();
                            _debounce = Timer(
                              const Duration(milliseconds: 500),
                              () {
                                if (mounted) _reload(reset: true);
                              },
                            );
                          },
                        ),
                      ),
                      OutlinedButton.icon(
                        key: const ValueKey('report-print'),
                        onPressed: _exporting ? null : _print,
                        icon: _exporting
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.print_outlined),
                        label: Text(t('printPdf9eff1c')),
                      ),
                      IconButton(
                        tooltip: t('refreshReport71ce0c'),
                        onPressed: _reload,
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                ),
                filterLine(
                  t('sessionPeriodLabel'),
                  CompactFilterTabs<String>(
                    options: [
                      FilterTabOption(value: 'today', label: t('todayb76444')),
                      FilterTabOption(
                        value: 'week',
                        label: t('lastDays551b43'),
                      ),
                      FilterTabOption(
                        value: 'month',
                        label: t('thisMonthb75238'),
                      ),
                      FilterTabOption(
                        value: 'year',
                        label: t('thisYear795ee8'),
                      ),
                      FilterTabOption(
                        value: 'custom',
                        label: t('customPeriod7f6599'),
                      ),
                      FilterTabOption(value: 'all', label: t('allDatesa214cd')),
                    ],
                    selectedValue: _period,
                    onChanged: _periodChanged,
                  ),
                ),
                filterLine(
                  t('statusd63704'),
                  CompactFilterTabs<String>(
                    options: [
                      FilterTabOption(value: '', label: t('all11fdef')),
                      for (final e in _kind.statuses.entries)
                        FilterTabOption(value: e.key, label: e.value),
                    ],
                    selectedValue: _status,
                    onChanged: (v) {
                      _status = v;
                      _reload(reset: true);
                    },
                  ),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: ExpansionTile(
                    key: const PageStorageKey('session-history-more-filters'),
                    tilePadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(t('sessionMoreFilters')),
                    leading: const Icon(Icons.tune_rounded, size: 20),
                    children: [
                      FutureBuilder<List<Map<String, Object?>>>(
                        future: _plans,
                        builder: (context, s) => filterLine(
                          t('packagebcbc89'),
                          CompactFilterTabs<String>(
                            options: [
                              FilterTabOption(
                                value: '',
                                label: t('sessionAllPackages'),
                              ),
                              for (final p
                                  in s.data ?? <Map<String, Object?>>[])
                                FilterTabOption(
                                  value: p['plan_id'] as String,
                                  label: '${p['plan_name']}',
                                ),
                            ],
                            selectedValue: _planId,
                            onChanged: (v) {
                              _planId = v;
                              _reload(reset: true);
                            },
                          ),
                        ),
                      ),
                      FutureBuilder<List<Map<String, Object?>>>(
                        future: _staff,
                        builder: (context, s) => filterLine(
                          t('staffMember130fe1'),
                          CompactFilterTabs<String>(
                            options: [
                              FilterTabOption(
                                value: '',
                                label: t('sessionAllStaff'),
                              ),
                              for (final p
                                  in s.data ?? <Map<String, Object?>>[])
                                FilterTabOption(
                                  value: p['id'] as String,
                                  label: '${p['display_name']}',
                                ),
                            ],
                            selectedValue: _staffId,
                            onChanged: (v) {
                              _staffId = v;
                              _reload(reset: true);
                            },
                          ),
                        ),
                      ),
                      filterLine(
                        t('sessionOrder'),
                        CompactFilterTabs<bool>(
                          options: [
                            FilterTabOption(
                              value: false,
                              label: t('sessionNewest'),
                            ),
                            FilterTabOption(
                              value: true,
                              label: t('sessionOldest'),
                            ),
                          ],
                          selectedValue: _ascending,
                          onChanged: (v) {
                            _ascending = v;
                            _reload(reset: true);
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          t('sessionBranchScope'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SessionHistoryBody(
            future: _future,
            onRetry: _reload,
            page: _page,
            pageSize: _pageSize,
            onPage: (v) {
              _page = v;
              _reload();
            },
            onPageSize: (v) {
              _pageSize = v;
              _reload(reset: true);
            },
            onOpen: (report, row) => showSessionDetails(
              context,
              repository: ref.read(sessionsRepositoryProvider),
              report: report,
              row: row,
              canManage: _can(AppPermissionCatalog.sessionsCancel),
              fromReports: true,
              onChanged: () {
                _reload();
                ref.invalidate(dashboardSummaryProvider);
                ref.invalidate(dashboardAnalyticsProvider);
              },
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// A bounded, lazy report table. Flutter's DataTable measures every cell to
/// infer intrinsic column widths on each layout pass; report columns are now
/// given stable widths and rows are built only as they enter the viewport.
class _ReportRowsTable extends StatelessWidget {
  const _ReportRowsTable({
    required this.report,
    required this.colorScheme,
    this.onRowTap,
  });

  final GymReport report;
  final ColorScheme colorScheme;
  final ValueChanged<GymReportRow>? onRowTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = report.filter.kind.columns;
      if (columns.isEmpty) return const SizedBox.shrink();
      final columnWidth = math.max(
        160.0,
        math.min(260.0, constraints.maxWidth / columns.length),
      );
      final tableWidth = math.max(
        constraints.maxWidth,
        columnWidth * columns.length,
      );
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: tableWidth,
          height: constraints.maxHeight,
          child: Column(
            children: [
              Container(
                height: 44,
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: .08),
                  border: Border(
                    bottom: BorderSide(color: colorScheme.outlineVariant),
                  ),
                ),
                child: Row(
                  children: [
                    for (final title in columns)
                      SizedBox(
                        width: columnWidth,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  key: const ValueKey('report-result-rows'),
                  itemCount: report.rows.length,
                  itemBuilder: (context, index) {
                    final row = report.rows[index];
                    final cells = report.localizedCells(row, L10n.of(context));
                    return Material(
                      color: colorScheme.surface,
                      child: InkWell(
                        onTap: onRowTap == null ? null : () => onRowTap!(row),
                        child: Container(
                          key: ValueKey('report-row-${row.id}'),
                          constraints: const BoxConstraints(
                            minHeight: 48,
                            maxHeight: 70,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: colorScheme.outlineVariant.withValues(
                                  alpha: .55,
                                ),
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              for (
                                var cellIndex = 0;
                                cellIndex < columns.length;
                                cellIndex++
                              )
                                SizedBox(
                                  width: columnWidth,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    child: Center(
                                      child: Text(
                                        cellIndex < cells.length
                                            ? cells[cellIndex]
                                            : '',
                                        textAlign: TextAlign.center,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
