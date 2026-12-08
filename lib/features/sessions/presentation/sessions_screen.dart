import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/providers.dart';
import '../../../app/navigation/app_route_registry.dart';
import '../../../app/navigation/guided_workflow_engine.dart';
import '../../../app/navigation/navigation_service.dart';
import '../../../app/widgets/compact_filter_tabs.dart';
import '../../../app/widgets/workspace_page_heading.dart';
import '../../../app/widgets/top_gym_notification.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../../reports/domain/gym_report.dart';
import '../../reports/presentation/reports_screen.dart';
import '../../../security/app_permission_catalog.dart';
import '../data/sessions_repository.dart';
import 'session_dialogs.dart';
import 'session_components.dart';

class SessionsScreen extends ConsumerStatefulWidget {
  const SessionsScreen({
    super.key,
    required this.actorId,
    this.permissions,
    this.isActive = true,
    this.assistantRecordSelection,
  });
  final String actorId;
  final bool isActive;
  final Set<String>? permissions;
  final AssistantRecordSelection? assistantRecordSelection;
  @override
  ConsumerState<SessionsScreen> createState() => _SessionsState();
}

class _SessionsState extends ConsumerState<SessionsScreen> {
  int _tab = 0, _revision = 0;
  SessionsRepository? _repository;
  Future<List<Map<String, Object?>>>? _prices, _history;
  final Map<String, GlobalKey> _priceKeys = {};
  int? _queuedSelectionRequest;
  String? _selectedPriceId;
  bool _can(String permission) =>
      widget.permissions?.contains(permission) ?? false;

  @override
  void initState() {
    super.initState();
    final selection = widget.assistantRecordSelection;
    if (selection?.entityType == 'sessionPrice') {
      _selectedPriceId = selection!.id;
      _tab = 0;
    }
  }

  void _reload() {
    _prices = _repository!.prices();
    _history = _repository!.priceHistory();
    _revision++;
  }

  @override
  void didUpdateWidget(covariant SessionsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selection = widget.assistantRecordSelection;
    if (selection?.requestId != oldWidget.assistantRecordSelection?.requestId &&
        selection?.entityType == 'sessionPrice') {
      _selectedPriceId = selection!.id;
      _tab = 0;
      _queuedSelectionRequest = null;
    }
    if (widget.isActive && !oldWidget.isActive && _repository != null) {
      _reload();
    }
  }

  String _date(Object? value) => value == null
      ? '—'
      : GymReport.date(
          ref
              .read(businessClockProvider)
              .cairoLocalDateTime(
                DateTime.fromMillisecondsSinceEpoch(
                  (value as int) * 1000,
                  isUtc: true,
                ),
              ),
        );

  Future<void> _add() async {
    if (!_can(AppPermissionCatalog.sessionsCreate)) return;
    final result = showQuickSession(context, _repository!);
    AssistantWorkflowRuntime.session.completeEvent('session.registration.open');
    if (await result == true && mounted) {
      setState(_reload);
      ref.invalidate(dashboardSummaryProvider);
      ref.invalidate(dashboardAnalyticsProvider);
      if (mounted) {
        TopGymNotification.show(context, L10n.tr(context, 'sessionSaved'));
      }
    }
  }

  Widget _priceCard(Map<String, Object?> row) {
    String t(String key) => L10n.tr(context, key);
    final c = Theme.of(context).colorScheme;
    final approved = row['price_minor'] != null;
    final active = row['is_active'] == 1 && row['plan_active'] == 1;
    final priceId = row['price_id'] as String?;
    final selected = priceId != null && priceId == _selectedPriceId;
    return SessionPanel(
      key: priceId == null
          ? null
          : _priceKeys.putIfAbsent(priceId, GlobalKey.new),
      highlight: selected || row['is_default'] == 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.primaryContainer.withValues(alpha: .5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.confirmation_number_outlined,
                  color: c.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${row['plan_name']}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        SessionBadge(
                          label: t(
                            !approved
                                ? 'sessionNeedsApproval'
                                : active
                                ? 'active939bb4'
                                : 'sessionPaused',
                          ),
                          active: approved && active,
                        ),
                        if (row['is_default'] == 1)
                          SessionBadge(label: t('sessionDefaultShort')),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SessionValue(
            label: t('sessionPrice'),
            value: approved ? GymReport.money(row['price_minor'] as int) : '—',
            emphasize: true,
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${t('lastModified2d56dc')}: ${_date(row['updated_at'])}\n${row['updated_by'] ?? '—'}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: c.onSurfaceVariant),
                ),
              ),
              if (_can(AppPermissionCatalog.sessionsPriceManage))
                Tooltip(
                  message: t('sessionPrice'),
                  child: GuideTarget(
                    id: 'sessions.price.edit:${row['plan_id']}',
                    route: AppRouteId.sessions,
                    explanationAr:
                        'يفتح تعديل سعر الحصة لهذه الباقة. يتحقق الحفظ من السعر الافتراضي والحالة ويحفظ سجل تغييرات السعر.',
                    explanationEn:
                        'Edits the session price for this package. Saving validates default-price and status rules and records price history.',
                    child: OutlinedButton.icon(
                      key: ValueKey('sessions-price-edit-${row['plan_id']}'),
                      onPressed: row['plan_active'] != 1
                          ? null
                          : () async {
                              final save = showSessionPriceDialog(
                                context,
                                _repository!,
                                row,
                              );
                              AssistantWorkflowRuntime.session.completeEvent(
                                'sessions.price.configure.form.open',
                              );
                              final saved = await save;
                              if (saved == true && mounted) {
                                AssistantWorkflowRuntime.session.completeEvent(
                                  'sessions.price.configure.saved',
                                );
                                setState(_reload);
                              } else if (saved != true &&
                                  AssistantWorkflowRuntime
                                          .session
                                          .workflow
                                          ?.id ==
                                      'sessions.price.configure') {
                                AssistantWorkflowRuntime.session.cancel();
                              }
                            },
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(t('sessionEditPrice')),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String t(String key) => L10n.tr(context, key);
    final repo = ref.watch(sessionsRepositoryProvider);
    if (repo != _repository) {
      _repository = repo;
      _reload();
    }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WorkspacePageHeading(
            title: t('sessionsTitle'),
            subtitle: t('sessionsSubtitle'),
            dense: true,
            actions: [
              if (_can(AppPermissionCatalog.sessionsCreate))
                GuideTarget(
                  id: 'sessions.add',
                  route: AppRouteId.sessions,
                  explanationEn:
                      'Opens the existing session-registration form. Saving follows the session repository, payment checks, and current permissions.',
                  explanationAr:
                      '\u064a\u0641\u062a\u062d \u0646\u0645\u0648\u0630\u062c \u062a\u0633\u062c\u064a\u0644 \u0627\u0644\u062d\u0635\u0629 \u0627\u0644\u0645\u0648\u062c\u0648\u062f. \u064a\u062a\u0628\u0639 \u0627\u0644\u062d\u0641\u0638 \u0627\u0644\u0645\u0633\u062a\u0648\u062f\u0639 \u0648\u062a\u062d\u0642\u0642\u0627\u062a \u0627\u0644\u062a\u062d\u0635\u064a\u0644 \u0648\u0627\u0644\u0635\u0644\u0627\u062d\u064a\u0627\u062a.',
                  child: WorkspaceAddButton(
                    label: t('sessionAdd'),
                    icon: Icons.add_circle_outline_rounded,
                    onPressed: _add,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          CompactFilterTabs<int>(
            options: [
              FilterTabOption(value: 0, label: t('sessionPrices')),
              FilterTabOption(value: 1, label: t('sessionHistory')),
            ],
            selectedValue: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _tab == 1
                ? ReportsScreen(
                    key: ValueKey('session-history-$_revision'),
                    actorId: widget.actorId,
                    canManageFinance: _can(
                      AppPermissionCatalog.reportsFinancial,
                    ),
                    permissions: widget.permissions,
                    initialKind: GymReportKind.sessions,
                    onlyKind: true,
                  )
                : FutureBuilder<List<Map<String, Object?>>>(
                    future: _prices,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(sessionError(context, snapshot.error!)),
                              TextButton(
                                onPressed: () => setState(_reload),
                                child: Text(t('retry2e47b5')),
                              ),
                            ],
                          ),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return LayoutBuilder(
                        builder: (context, constraints) {
                          _queueAssistantSelection(snapshot.requireData);
                          final columns = constraints.maxWidth >= 1160
                              ? 3
                              : constraints.maxWidth >= 720
                              ? 2
                              : 1;
                          final width =
                              (constraints.maxWidth - 16 * (columns - 1)) /
                              columns;
                          return ListView(
                            children: [
                              SessionPanel(
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        t('sessionPriceNote'),
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: t('refreshReport71ce0c'),
                                      onPressed: () => setState(_reload),
                                      icon: const Icon(Icons.refresh),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              if (snapshot.requireData.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.all(32),
                                  child: Text(
                                    t('noRecordsMatchTheseFilters205cf4'),
                                  ),
                                ),
                              GuideTarget(
                                id: 'sessions.price.list',
                                route: AppRouteId.sessions,
                                explanationAr:
                                    'أسعار الحصص حسب الباقة، مع حالة السعر والسعر الافتراضي وإجراء التعديل المسموح.',
                                explanationEn:
                                    'Session prices by package, including status, default-price state and the authorized edit action.',
                                child: Wrap(
                                  spacing: 16,
                                  runSpacing: 16,
                                  children: [
                                    for (final row in snapshot.requireData)
                                      SizedBox(
                                        width: width,
                                        child: _priceCard(row),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                              SessionPanel(
                                child: ExpansionTile(
                                  key: const PageStorageKey(
                                    'session-price-history',
                                  ),
                                  tilePadding: EdgeInsets.zero,
                                  childrenPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.history_rounded),
                                  title: Text(t('sessionPriceHistory')),
                                  subtitle: Text(t('sessionPriceHistoryHint')),
                                  children: [
                                    FutureBuilder<List<Map<String, Object?>>>(
                                      future: _history,
                                      builder: (context, h) {
                                        if (h.hasError) {
                                          return Text(
                                            sessionError(context, h.error!),
                                          );
                                        }
                                        if (!h.hasData) {
                                          return const Padding(
                                            padding: EdgeInsets.all(16),
                                            child: LinearProgressIndicator(),
                                          );
                                        }
                                        if (h.requireData.isEmpty) {
                                          return Padding(
                                            padding: const EdgeInsets.all(16),
                                            child: Text(
                                              t(
                                                'noRecordsMatchTheseFilters205cf4',
                                              ),
                                            ),
                                          );
                                        }
                                        return Column(
                                          children: [
                                            for (final row
                                                in h.requireData) ...[
                                              const Divider(height: 20),
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Expanded(
                                                    child: SessionValue(
                                                      label:
                                                          '${row['plan_name']}',
                                                      value:
                                                          '${row['actor_name']} · ${_date(row['at'])}',
                                                    ),
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Text(
                                                    GymReport.money(
                                                      (jsonDecode(
                                                                row['after_json']
                                                                    as String,
                                                              )
                                                              as Map)['priceMinor']
                                                          as int,
                                                    ),
                                                    style: Theme.of(
                                                      context,
                                                    ).textTheme.titleSmall,
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ],
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _queueAssistantSelection(List<Map<String, Object?>> rows) {
    final selection = widget.assistantRecordSelection;
    if (selection == null ||
        selection.entityType != 'sessionPrice' ||
        selection.requestId == _queuedSelectionRequest ||
        !rows.any((row) => row['price_id'] == selection.id)) {
      return;
    }
    _queuedSelectionRequest = selection.requestId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          widget.assistantRecordSelection?.requestId != selection.requestId) {
        return;
      }
      final target = _priceKeys[selection.id]?.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          alignment: .2,
          duration: const Duration(milliseconds: 220),
        );
      }
    });
  }
}
