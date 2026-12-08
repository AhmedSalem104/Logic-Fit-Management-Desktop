import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/providers.dart';
import '../../../app/navigation/app_route_registry.dart';
import '../../../app/navigation/navigation_service.dart';
import '../../../app/navigation/guided_workflow_engine.dart';
import '../../../app/theme/top_gym_theme.dart';
import '../../../app/theme/top_gym_motion.dart';
import '../../../app/widgets/top_gym_date_range_picker.dart';
import '../../../app/services/logic_fit_print_service.dart';
import '../../../app/widgets/compact_filter_tabs.dart';
import '../../../app/widgets/workspace_page_heading.dart';
import '../../../app/widgets/workspace_list_toolbar.dart';
import '../../../app/widgets/top_gym_notification.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../../../security/local_auth_service.dart';
import '../../../security/app_permission_catalog.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';
import '../data/store_repository.dart';
import '../domain/store_rules.dart';
import 'store_components.dart';
import 'store_dialogs.dart';
import 'store_format.dart';
import 'store_reversal_dialog.dart';

enum StoreSection {
  dashboard,
  products,
  sales,
  purchases,
  suppliers,
  inventory,
  customers,
  returns,
  reports;

  String get key => 'store${name[0].toUpperCase()}${name.substring(1)}';
}

class StoreScreen extends ConsumerStatefulWidget {
  const StoreScreen({
    super.key,
    required this.section,
    required this.role,
    this.permissions,
    this.assistantRecordSelection,
    this.quickCreateActionId,
    this.quickCreateRequestId = 0,
    this.isActive = true,
  });
  final StoreSection section;
  final StaffRole role;
  final Set<String>? permissions;
  final AssistantRecordSelection? assistantRecordSelection;
  final String? quickCreateActionId;
  final int quickCreateRequestId;
  final bool isActive;
  @override
  ConsumerState<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends ConsumerState<StoreScreen> {
  StoreRepository? repo;
  Future<Object>? future;
  Future<List<List<StoreRow>>>? reportOptions;
  final search = TextEditingController();
  Timer? debounce;
  String status = 'all';
  String categoryFilter = 'all',
      productKind = 'all',
      stockLocation = 'all',
      stockLevel = 'all',
      invoiceStatus = 'all';
  String reportParty = 'all',
      reportProduct = 'all',
      reportCategory = 'all',
      reportLocation = 'all',
      invoiceParty = 'all';
  int period = 2;
  int _lastAssistantRecordRequest = 0;
  int _lastQuickCreateRequest = 0;
  DateTimeRange? custom;
  StoreReportKind reportKind = StoreReportKind.sales;
  bool get manage {
    final code = switch (widget.section) {
      StoreSection.dashboard => AppPermissionCatalog.storeSales,
      StoreSection.products => AppPermissionCatalog.storeProductsManage,
      StoreSection.sales => AppPermissionCatalog.storeSales,
      StoreSection.purchases ||
      StoreSection.suppliers => AppPermissionCatalog.storePurchases,
      StoreSection.inventory => AppPermissionCatalog.storeInventory,
      StoreSection.customers => AppPermissionCatalog.storeCustomers,
      StoreSection.returns => AppPermissionCatalog.storeReturns,
      StoreSection.reports => AppPermissionCatalog.storeReports,
    };
    return widget.permissions?.contains(code) ?? false;
  }

  String reportMethod = 'all';
  String t(String key) => L10n.tr(context, key);

  @override
  void initState() {
    super.initState();
    _queueAssistantRecord(widget.assistantRecordSelection);
    _queueQuickCreate();
  }

  @override
  void dispose() {
    search.dispose();
    debounce?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant StoreScreen old) {
    super.didUpdateWidget(old);
    if (old.section != widget.section) {
      reportOptions = null;
      reportMethod = 'all';
      search.clear();
      status = 'all';
      categoryFilter = 'all';
      productKind = 'all';
      stockLocation = 'all';
      stockLevel = 'all';
      invoiceStatus = 'all';
      invoiceParty = reportParty = reportProduct = reportCategory =
          reportLocation = 'all';
      _reload();
    } else if (widget.isActive && !old.isActive) {
      _reload();
    }
    final selection = widget.assistantRecordSelection;
    if (selection != null &&
        selection.requestId != _lastAssistantRecordRequest) {
      _queueAssistantRecord(selection);
    }
    if (widget.quickCreateRequestId != _lastQuickCreateRequest) {
      _queueQuickCreate();
    }
  }

  void _queueQuickCreate() {
    final requestId = widget.quickCreateRequestId;
    if (!widget.isActive ||
        requestId == 0 ||
        requestId == _lastQuickCreateRequest) {
      return;
    }
    _lastQuickCreateRequest = requestId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.isActive) return;
      final requestedSection = switch (widget.quickCreateActionId) {
        'store.product.create.form' => StoreSection.products,
        'store.customer.create.form' => StoreSection.customers,
        'store.supplier.create.form' => StoreSection.suppliers,
        'store.sale.create.form' => StoreSection.sales,
        'store.purchase.create.form' => StoreSection.purchases,
        _ => null,
      };
      if (requestedSection == widget.section) _add();
    });
  }

  void _queueAssistantRecord(AssistantRecordSelection? selection) {
    if (selection == null ||
        !widget.isActive ||
        selection.requestId == _lastAssistantRecordRequest) {
      return;
    }
    _lastAssistantRecordRequest = selection.requestId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.isActive) _openAssistantRecord(selection);
    });
  }

  Future<void> _openAssistantRecord(AssistantRecordSelection selection) async {
    final repository = repo;
    if (repository == null) return;
    try {
      switch (selection.entityType) {
        case 'storeProduct' when widget.section == StoreSection.products:
          final rows = await repository.products(id: selection.id, limit: 1);
          if (!mounted) return;
          if (rows.isNotEmpty) {
            await _product(rows.single);
          } else {
            _notifyAssistantRecordMissing();
          }
        case 'storeCustomer' when widget.section == StoreSection.customers:
          final rows = await repository.parties(
            'customer',
            id: selection.id,
            limit: 1,
          );
          if (!mounted) return;
          if (rows.isNotEmpty) {
            await _party(rows.single);
          } else {
            _notifyAssistantRecordMissing();
          }
        case 'storeSupplier' when widget.section == StoreSection.suppliers:
          final rows = await repository.parties(
            'supplier',
            id: selection.id,
            limit: 1,
          );
          if (!mounted) return;
          if (rows.isNotEmpty) {
            await _party(rows.single);
          } else {
            _notifyAssistantRecordMissing();
          }
        case 'storeSale' when widget.section == StoreSection.sales:
        case 'storePurchase' when widget.section == StoreSection.purchases:
        case 'storeReturn' when widget.section == StoreSection.returns:
          if (mounted) await _document({'id': selection.id});
      }
    } on StoreFailure catch (error) {
      if (mounted) {
        TopGymNotification.show(
          context,
          storeError(context, error),
          type: TopGymNotificationType.error,
        );
      }
    }
  }

  void _notifyAssistantRecordMissing() => TopGymNotification.show(
    context,
    t('storeNotFound'),
    type: TopGymNotificationType.error,
  );

  (DateTime, DateTime) _range() {
    final clock = ref.read(businessClockProvider),
        today = clock.cairoDate(clock.nowUtc());
    final start = switch (period) {
      0 => today,
      1 => DateTime(today.year, today.month, today.day - 6),
      2 => DateTime(today.year, today.month),
      3 => DateTime(today.year),
      _ => custom?.start ?? today,
    };
    final end = period == 4 ? custom?.end ?? today : today;
    return (clock.cairoDayStartUtc(start), clock.cairoNextDayStartUtc(end));
  }

  void _reload() {
    if (repo == null || !widget.isActive) return;
    final r = repo!, range = _range();
    future = switch (widget.section) {
      StoreSection.products => r.products(
        search: search.text,
        active: status == 'all' ? null : status == 'active',
      ),
      StoreSection.suppliers => r.parties('supplier'),
      StoreSection.customers => r.parties('customer'),
      StoreSection.sales => r.documents(
        kind: 'sale',
        search: search.text,
        start: range.$1,
        end: range.$2,
      ),
      StoreSection.purchases => r.documents(
        kind: 'purchase',
        search: search.text,
        start: range.$1,
        end: range.$2,
      ),
      StoreSection.inventory => r.stock(search: search.text),
      StoreSection.returns => r.report(
        StoreReportKind.returns,
        start: range.$1,
        end: range.$2,
        search: search.text,
      ),
      StoreSection.reports => r.report(
        reportKind,
        start: range.$1,
        end: range.$2,
        search: search.text,
        partyId: reportParty == 'all' ? null : reportParty,
        productId: reportProduct == 'all' ? null : reportProduct,
        categoryId: reportCategory == 'all' ? null : reportCategory,
        locationId: reportLocation == 'all' ? null : reportLocation,
        method: reportMethod == 'all' ? null : reportMethod,
      ),
      StoreSection.dashboard => r.dashboard(start: range.$1, end: range.$2),
    };
  }

  Future<void> _action(
    Future<Object?> Function() action, {
    String? assistantCompletionEvent,
  }) async {
    try {
      final result = await action();
      if (!mounted) return;
      if (result != null) {
        if (result is String && assistantCompletionEvent != null) {
          AssistantWorkflowRuntime.session.completeEvent(
            assistantCompletionEvent,
          );
        }
        reportOptions = null;
        setState(_reload);
        ref.invalidate(dashboardSummaryProvider);
        ref.invalidate(dashboardAnalyticsProvider);
        TopGymNotification.show(
          context,
          t('storeSaved'),
          type: TopGymNotificationType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        TopGymNotification.show(
          context,
          storeError(context, e),
          type: TopGymNotificationType.error,
        );
      }
    }
  }

  Future<void> _add() async {
    final completionEvent = switch (widget.section) {
      StoreSection.products => 'store.product.saved',
      StoreSection.customers => 'store.customer.saved',
      StoreSection.suppliers => 'store.supplier.saved',
      StoreSection.sales => 'store.sale.saved',
      StoreSection.purchases => 'store.purchase.saved',
      _ => null,
    };
    await _action(
      () => switch (widget.section) {
        StoreSection.products => editStoreProduct(context, repo!),
        StoreSection.suppliers => editStoreParty(context, repo!, 'supplier'),
        StoreSection.customers => editStoreParty(context, repo!, 'customer'),
        StoreSection.purchases => createStoreInvoice(
          context,
          repo!,
          purchase: true,
        ),
        _ => createStoreInvoice(context, repo!, purchase: false),
      },
      assistantCompletionEvent: completionEvent,
    );
  }

  String? get _addGuideTarget => switch (widget.section) {
    StoreSection.products => 'store.products.add',
    StoreSection.sales => 'store.sales.add',
    StoreSection.purchases => 'store.purchases.add',
    StoreSection.suppliers => 'store.suppliers.add',
    StoreSection.customers => 'store.customers.add',
    _ => null,
  };

  Widget _addButton() {
    final button = WorkspaceAddButton(
      onPressed: _add,
      icon: widget.section == StoreSection.sales
          ? Icons.point_of_sale
          : Icons.add,
      label: t(
        widget.section == StoreSection.sales ||
                widget.section == StoreSection.dashboard
            ? 'storeNewSale'
            : widget.section == StoreSection.purchases
            ? 'storeNewPurchase'
            : 'storeAdd',
      ),
    );
    final targetId = _addGuideTarget;
    if (targetId == null) return button;
    return GuideTarget(
      id: targetId,
      route: AppRouteId.values.byName(widget.section.key),
      explanationAr:
          'يفتح نموذج المتجر الحالي؛ تحقق من الصلاحية والبيانات المطلوبة قبل الحفظ.',
      explanationEn:
          'Opens the existing store form; review permission and required data before saving.',
      child: button,
    );
  }

  Widget _icon(String label, IconData icon, VoidCallback? pressed) =>
      StoreActionButton(label: t(label), icon: icon, onPressed: pressed);

  Widget _primaryFilters() {
    if ([
      StoreSection.products,
      StoreSection.customers,
      StoreSection.suppliers,
    ].contains(widget.section)) {
      return CompactFilterTabs<String>(
        options: [
          for (final v in ['all', 'active', 'inactive'])
            FilterTabOption(
              value: v,
              label: t('store${v[0].toUpperCase()}${v.substring(1)}'),
            ),
        ],
        selectedValue: status,
        onChanged: (v) => setState(() {
          status = v;
          _reload();
        }),
      );
    }
    if (widget.section == StoreSection.inventory) {
      return const SizedBox.shrink();
    }
    return CompactFilterTabs<int>(
      options: [
        for (var i = 0; i < 5; i++)
          FilterTabOption(
            value: i,
            label: t(
              [
                'storeToday',
                'storeWeek',
                'storeMonth',
                'storeYear',
                'storeCustom',
              ][i],
            ),
          ),
      ],
      selectedValue: period,
      onChanged: (v) async {
        if (v == 4) {
          final result = await showTopGymDateRangePicker(
            context: context,
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
            initialDateRange: custom,
          );
          if (result == null || !mounted) return;
          custom = result;
        }
        setState(() {
          period = v;
          _reload();
        });
      },
    );
  }

  Widget _toolbar() => WorkspaceListToolbar(
    child: LayoutBuilder(
      builder: (context, box) {
        final refresh = _icon(
          'storeRefresh',
          Icons.refresh_rounded,
          () => setState(_reload),
        );
        final field = TextField(
          controller: search,
          onSubmitted: (_) {
            debounce?.cancel();
            setState(_reload);
          },
          decoration: InputDecoration(
            hintText: t('storeSearch'),
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
            suffixIcon: search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: t('storeRemove'),
                    onPressed: () {
                      debounce?.cancel();
                      search.clear();
                      setState(_reload);
                    },
                    icon: const Icon(Icons.close, size: 18),
                  ),
          ),
          onChanged: (_) {
            debounce?.cancel();
            debounce = Timer(const Duration(milliseconds: 250), () {
              if (mounted) setState(_reload);
            });
          },
        );
        if (widget.section == StoreSection.dashboard) {
          return Row(
            children: [
              Expanded(child: _primaryFilters()),
              const SizedBox(width: 12),
              refresh,
            ],
          );
        }
        if (box.maxWidth >= 1050) {
          return Row(
            children: [
              SizedBox(width: 330, child: field),
              const SizedBox(width: 20),
              Expanded(child: _primaryFilters()),
              const SizedBox(width: 12),
              refresh,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: field),
                const SizedBox(width: 12),
                refresh,
              ],
            ),
            if (widget.section != StoreSection.inventory) ...[
              const SizedBox(height: 8),
              _primaryFilters(),
            ],
          ],
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final next = ref.watch(storeRepositoryProvider);
    if (!identical(repo, next)) {
      repo = next;
      reportOptions = null;
      _reload();
    }
    if (!widget.isActive && future == null) return const SizedBox.shrink();
    final canAdd =
        [StoreSection.sales, StoreSection.customers].contains(widget.section) ||
        manage &&
            [
              StoreSection.products,
              StoreSection.suppliers,
              StoreSection.purchases,
              StoreSection.dashboard,
            ].contains(widget.section);
    return SingleChildScrollView(
      key: PageStorageKey('store-${widget.section.name}'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WorkspacePageHeading(
            title: t(widget.section.key),
            subtitle: t('${widget.section.key}Description'),
            dense: true,
            actions: [
              if (canAdd) _addButton(),
              if (widget.section == StoreSection.products && manage)
                OutlinedButton.icon(
                  onPressed: () => _categories(),
                  icon: const Icon(Icons.category_outlined),
                  label: Text(t('storeCategories')),
                ),
              if (widget.section == StoreSection.inventory && manage) ...[
                OutlinedButton.icon(
                  onPressed: () => _inspect(
                    t('storeStockTransfer'),
                    () => repo!.documents(kind: 'transfer'),
                    (data, _) => StoreTable(
                      rows: (data as List<StoreRow>)
                          .map((r) => {...r, 'actor': r['actor_name']})
                          .toList(),
                      columns: const ['number', 'at', 'notes', 'actor'],
                      onOpen: _document,
                    ),
                  ),
                  icon: const Icon(Icons.swap_horiz),
                  label: Text(t('storeStockTransfer')),
                ),
                OutlinedButton.icon(
                  onPressed: () => _inspect(
                    t('storeStockCount'),
                    () => repo!.report(StoreReportKind.counts),
                    (data, _) => _report(data as StoreReport),
                  ),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: Text(t('storeStockCount')),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          _toolbar(),
          const SizedBox(height: 12),
          if (widget.section == StoreSection.reports) ...[
            StorePanel(
              padding: 12,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final k in StoreReportKind.values)
                    ChoiceChip(
                      label: Text(storeReportTitle(L10n.of(context), k)),
                      selected: reportKind == k,
                      showCheckmark: false,
                      avatar: Icon(
                        k == reportKind
                            ? Icons.analytics_rounded
                            : Icons.insert_chart_outlined_rounded,
                        size: 18,
                      ),
                      onSelected: (_) => setState(() {
                        reportKind = k;
                        reportMethod = 'all';
                        reportParty = reportProduct = reportCategory =
                            reportLocation = 'all';
                        _reload();
                      }),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (reportKind == StoreReportKind.collections)
              _filters(
                reportMethod,
                {
                  'all': t('storeMethod'),
                  'cash': t('storeCash'),
                  'transfer': t('storeTransfer'),
                  'wallet': t('storeWallet'),
                },
                (v) {
                  reportMethod = v;
                  _reload();
                },
              ),
            FutureBuilder<List<List<StoreRow>>>(
              future: reportOptions ??= Future.wait([
                repo!.products(),
                repo!.categories(),
                repo!.parties('customer'),
                repo!.parties('supplier'),
              ]),
              builder: (c, s) {
                if (!s.hasData) return const SizedBox.shrink();
                final options = s.data!;
                void change(VoidCallback update) {
                  update();
                  _reload();
                }

                return WorkspaceListToolbar(
                  child: storeFields([
                    _filters(
                      reportProduct,
                      {
                        'all': t('storeProducts'),
                        for (final r in options[0])
                          r['id'] as String: r['name_ar'] as String,
                      },
                      (v) => change(() => reportProduct = v),
                      label: t('storeProducts'),
                    ),
                    _filters(
                      reportCategory,
                      {
                        'all': t('storeCategories'),
                        for (final r in options[1])
                          r['id'] as String: r['name'] as String,
                      },
                      (v) => change(() => reportCategory = v),
                      label: t('storeCategories'),
                    ),
                    if (reportKind != StoreReportKind.products)
                      _filters(
                        reportLocation,
                        {
                          'all': t('storeLocation'),
                          repo!.mainLocation: t('storeMain'),
                          repo!.retailLocation: t('storeRetail'),
                        },
                        (v) => change(() => reportLocation = v),
                        label: t('storeLocation'),
                      ),
                    if (![
                      StoreReportKind.stock,
                      StoreReportKind.products,
                      StoreReportKind.counts,
                    ].contains(reportKind))
                      _filters(
                        reportParty,
                        {
                          'all': t('storeAll'),
                          for (final r in [...options[2], ...options[3]])
                            r['id'] as String: r['name'] as String,
                        },
                        (v) => change(() => reportParty = v),
                        label: t('storePartyFilter'),
                      ),
                  ]),
                );
              },
            ),
            const SizedBox(height: 12),
          ],
          FutureBuilder<Object>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return StorePanel(
                  child: Column(
                    children: [
                      Text(storeError(context, snapshot.error!)),
                      TextButton.icon(
                        onPressed: () => setState(_reload),
                        icon: const Icon(Icons.refresh),
                        label: Text(t('storeRetry')),
                      ),
                    ],
                  ),
                );
              }
              final data = snapshot.data;
              if (data == null) return const SizedBox.shrink();
              if (widget.section == StoreSection.dashboard) {
                return _dashboard(data as StoreRow);
              }
              if (data is StoreReport) return _report(data);
              final original = data as List<StoreRow>;
              final rows = original.where((r) {
                if (widget.section == StoreSection.products) {
                  return (categoryFilter == 'all' ||
                          r['category_id'] == categoryFilter) &&
                      (productKind == 'all' || r['kind'] == productKind);
                }
                if (widget.section == StoreSection.inventory) {
                  return (stockLocation == 'all' ||
                          r['location'] == stockLocation) &&
                      (stockLevel == 'all' ||
                          stockLevel == 'empty' && r['quantity'] == 0 ||
                          stockLevel == 'low' &&
                              (r['quantity'] as int) <=
                                  (r['reorder_point'] as int));
                }
                if ([
                  StoreSection.sales,
                  StoreSection.purchases,
                ].contains(widget.section)) {
                  return (invoiceStatus == 'all' ||
                          r['status'] == invoiceStatus) &&
                      (invoiceParty == 'all' || r['party_id'] == invoiceParty);
                }
                if (![
                  StoreSection.customers,
                  StoreSection.suppliers,
                ].contains(widget.section)) {
                  return true;
                }
                return (status == 'all' ||
                        r['active'] == (status == 'active' ? 1 : 0)) &&
                    ['name', 'phone', 'email'].any(
                      (k) => '${r[k]}'.toLowerCase().contains(
                        search.text.toLowerCase(),
                      ),
                    );
              }).toList();
              final result = rows.isEmpty
                  ? const StorePanel(child: StoreEmptyState())
                  : switch (widget.section) {
                      StoreSection.products => StoreGrid(
                        children: rows.map(_productCard).toList(),
                      ),
                      StoreSection.customers || StoreSection.suppliers =>
                        StoreGrid(children: rows.map(_partyCard).toList()),
                      StoreSection.inventory => StoreTable(
                        rows: rows,
                        columns: const [
                          'name_ar',
                          'code',
                          'location',
                          'condition',
                          'quantity',
                          'reorder_point',
                        ],
                        onOpen: (r) => _action(
                          () =>
                              storeStockAction(context, repo!, r, count: false),
                        ),
                        actions: (r) => [
                          _icon(
                            'storeTransferStock',
                            Icons.swap_horiz,
                            () => _action(
                              () => storeStockAction(
                                context,
                                repo!,
                                r,
                                count: false,
                              ),
                            ),
                          ),
                          if (widget.role == StaffRole.owner)
                            _icon(
                              'storeCount',
                              Icons.fact_check_outlined,
                              () => _action(
                                () => storeStockAction(
                                  context,
                                  repo!,
                                  r,
                                  count: true,
                                ),
                              ),
                            ),
                        ],
                      ),
                      _ => StoreTable(
                        rows: rows
                            .map(
                              (r) => {
                                ...r,
                                'party': r['party_name'],
                                'actor': r['actor_name'],
                                'outstanding_minor': r['outstanding'],
                              },
                            )
                            .toList(),
                        columns: const [
                          'number',
                          'party',
                          'at',
                          'total_minor',
                          'outstanding_minor',
                          'paid_minor',
                          'status',
                          'methods',
                          'actor',
                        ],
                        onOpen: _document,
                        actions: (r) => [
                          _icon(
                            'storeDetails',
                            Icons.visibility_outlined,
                            () => _document(r),
                          ),
                        ],
                      ),
                    };
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if ([
                    StoreSection.sales,
                    StoreSection.purchases,
                    StoreSection.products,
                    StoreSection.inventory,
                  ].contains(widget.section))
                    WorkspaceListToolbar(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if ([
                            StoreSection.sales,
                            StoreSection.purchases,
                          ].contains(widget.section))
                            _filters(
                              invoiceParty,
                              {
                                'all': t('storeAll'),
                                for (final r in original)
                                  if (r['party_id'] != null)
                                    r['party_id'] as String:
                                        r['party_name'] as String,
                              },
                              (v) => invoiceParty = v,
                              label: t('storePartyFilter'),
                            ),
                          if (widget.section == StoreSection.products) ...[
                            _filters(
                              productKind,
                              {
                                'all': t('storeAll'),
                                'simple': t('storeSimple'),
                                'variants': t('storeVariants'),
                              },
                              (v) => productKind = v,
                              label: t('storeKind'),
                            ),
                            _filters(
                              categoryFilter,
                              {
                                'all': t('storeAll'),
                                for (final r in original)
                                  if (r['category_id'] != null)
                                    r['category_id'] as String:
                                        r['category_name'] as String,
                              },
                              (v) => categoryFilter = v,
                              label: t('storeCategories'),
                            ),
                          ],
                          if (widget.section == StoreSection.inventory) ...[
                            _filters(
                              stockLocation,
                              {
                                'all': t('storeAll'),
                                'main': t('storeMain'),
                                'retail': t('storeRetail'),
                              },
                              (v) => stockLocation = v,
                              label: t('storeLocation'),
                            ),
                            _filters(
                              stockLevel,
                              {
                                'all': t('storeAll'),
                                'low': t('storeLowStock'),
                                'empty': t('storeOutOfStock'),
                              },
                              (v) => stockLevel = v,
                              label: t('storeStock'),
                            ),
                          ],
                          if ([
                            StoreSection.sales,
                            StoreSection.purchases,
                          ].contains(widget.section))
                            _filters(
                              invoiceStatus,
                              {
                                for (final v in [
                                  'all',
                                  'paid',
                                  'partial',
                                  'credit',
                                  'returned',
                                  'partial_return',
                                ])
                                  v: v == 'all'
                                      ? t('storeAll')
                                      : storeCell(
                                          L10n.of(context),
                                          'status',
                                          v,
                                        ),
                              },
                              (v) => invoiceStatus = v,
                              label: t('statusd63704'),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  result,
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Text(t('storeOffline'), style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _filters(
    String selected,
    Map<String, String> choices,
    ValueChanged<String> update, {
    String? label,
  }) {
    if (choices.length < 2 && selected == 'all') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: StoreFilterRow(
        label: label ?? choices.values.first,
        child: CompactFilterTabs<String>(
          options: choices.entries
              .map((e) => FilterTabOption(value: e.key, label: e.value))
              .toList(),
          selectedValue: selected,
          onChanged: (v) => setState(() => update(v)),
        ),
      ),
    );
  }

  Widget _productCard(StoreRow row) {
    final c = Theme.of(context).colorScheme, l = L10n.of(context);
    final name = l.isEnglish && '${row['name_en'] ?? ''}'.trim().isNotEmpty
        ? row['name_en'] as String
        : row['name_ar'] as String;
    return StorePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: c.primary.withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(TopGymRadius.medium),
                ),
                child: row['image_id'] == null
                    ? Icon(
                        Icons.inventory_2_outlined,
                        color: c.primary,
                        size: 24,
                      )
                    : FutureBuilder(
                        future: repo!.attachment(row['image_id'] as String),
                        builder: (context, snapshot) => snapshot.hasData
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  TopGymRadius.medium,
                                ),
                                child: Image.file(
                                  snapshot.data!,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : const Icon(Icons.image_outlined),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      [row['brand'], row['category_name']]
                          .where((v) => v != null && '$v'.trim().isNotEmpty)
                          .join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: c.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StoreBadge(
                label: t(row['active'] == 1 ? 'storeActive' : 'storeInactive'),
                positive: row['active'] == 1,
              ),
            ],
          ),
          const SizedBox(height: 16),
          if ('${row['description']}'.trim().isNotEmpty) ...[
            Text(
              row['description'] as String,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: c.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
          ],
          StorePanel(
            tonal: true,
            padding: 12,
            child: Row(
              children: [
                Expanded(
                  child: StoreValue(
                    label: t('storePrice'),
                    value: storeCell(l, 'price_minor', row['price_minor']),
                    emphasize: true,
                  ),
                ),
                Expanded(
                  child: StoreValue(
                    label: t('storeSku'),
                    value:
                        row['code']?.toString() ??
                        TopGymDisplayFormat.number(row['sku_count'] as num?),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StoreValue(
                  label: t('storeMain'),
                  value: TopGymDisplayFormat.number(
                    row['main_quantity'] as num?,
                    locale: l.isEnglish ? 'en' : 'ar',
                  ),
                ),
              ),
              Expanded(
                child: StoreValue(
                  label: t('storeRetail'),
                  value: TopGymDisplayFormat.number(
                    row['retail_quantity'] as num?,
                    locale: l.isEnglish ? 'en' : 'ar',
                  ),
                ),
              ),
            ],
          ),
          if (row['barcode'] != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.qr_code_2, size: 18, color: c.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${row['barcode']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1),
          ),
          Wrap(
            spacing: 8,
            children: [
              _icon(
                'storeDetails',
                Icons.visibility_outlined,
                () => _product(row),
              ),
              if (manage) ...[
                _icon(
                  'storeEdit',
                  Icons.edit_outlined,
                  () =>
                      _action(() => editStoreProduct(context, repo!, row: row)),
                ),
                _icon(
                  row['active'] == 1 ? 'storeArchive' : 'storeActivate',
                  row['active'] == 1
                      ? Icons.archive_outlined
                      : Icons.play_arrow,
                  () => _action(() async {
                    if (!await storeConfirm(
                      context,
                      key: 'storeArchiveConfirm',
                    )) {
                      return null;
                    }
                    return repo!.saveProduct(
                      operationId: StoreRepository.uuid.v4(),
                      id: row['id'] as String,
                      nameAr: row['name_ar'] as String,
                      nameEn: row['name_en'] as String,
                      brand: row['brand'] as String,
                      description: row['description'] as String,
                      categoryId: row['category_id'] as String?,
                      kind: row['kind'] as String,
                      active: row['active'] != 1,
                    );
                  }),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _partyCard(StoreRow row) => StorePanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StoreSectionHeading(
          title: row['name'] as String,
          icon: row['kind'] == 'supplier'
              ? Icons.local_shipping_outlined
              : Icons.person_outline,
          trailing: StoreBadge(
            label: t(row['active'] == 1 ? 'storeActive' : 'storeInactive'),
            positive: row['active'] == 1,
          ),
        ),
        Row(
          children: [
            Icon(
              Icons.phone_outlined,
              size: 16,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text('${row['phone']}'.isEmpty ? '—' : '${row['phone']}'),
            ),
          ],
        ),
        if ('${row['address']}'.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            '${row['address']}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: 16),
        StorePanel(
          tonal: true,
          padding: 12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StoreValue(
                label: t('storeOutstanding'),
                value: storeCell(
                  L10n.of(context),
                  'outstanding_minor',
                  row['outstanding_minor'],
                ),
                emphasize: true,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final key in ['total_minor', 'paid_minor'])
                    Expanded(
                      child: StoreValue(
                        label: storeLabel(L10n.of(context), key),
                        value: storeCell(L10n.of(context), key, row[key]),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Divider(height: 1),
        ),
        Wrap(
          spacing: 8,
          children: [
            _icon(
              'storeDetails',
              Icons.receipt_long_outlined,
              () => _party(row),
            ),
            _icon(
              'storeEdit',
              Icons.edit_outlined,
              () => _action(
                () => editStoreParty(
                  context,
                  repo!,
                  row['kind'] as String,
                  row: row,
                ),
              ),
            ),
            _icon(
              row['active'] == 1 ? 'storeArchive' : 'storeActivate',
              row['active'] == 1 ? Icons.archive_outlined : Icons.play_arrow,
              () => _action(() async {
                if (!await storeConfirm(context, key: 'storeArchiveConfirm')) {
                  return null;
                }
                return repo!.saveParty(
                  operationId: StoreRepository.uuid.v4(),
                  id: row['id'] as String,
                  kind: row['kind'] as String,
                  name: row['name'] as String,
                  phone: row['phone'] as String,
                  email: row['email'] as String,
                  address: row['address'] as String,
                  memberId: row['member_id'] as String?,
                  active: row['active'] != 1,
                );
              }),
            ),
          ],
        ),
      ],
    ),
  );
  Widget _metrics(Map<String, int> metrics) => StoreMetricGrid(
    children: [
      for (final e in metrics.entries)
        StorePanel(
          padding: 14,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 76),
            child: StoreValue(
              label: storeLabel(L10n.of(context), e.key),
              value: storeCell(L10n.of(context), e.key, e.value),
              emphasize: true,
            ),
          ),
        ),
    ],
  );
  Widget _dashboard(StoreRow data) {
    final today = data['today_sales'] as StoreReport,
        todayMoney = data['today_money'] as StoreReport,
        sales = data['sales'] as StoreReport,
        money = data['money'] as StoreReport,
        stock = data['stock'] as StoreReport,
        due = data['due'] as StoreReport,
        payable = data['payable'] as StoreReport,
        returns = data['returns'] as StoreReport,
        products = data['products'] as StoreReport;
    Widget metric(
      String label,
      int amount,
      StoreReportKind kind, {
      bool currency = true,
    }) => InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _inspect(
        t(label),
        () => repo!.report(
          kind,
          start:
              [
                'storeNet',
                'storeNetCollections',
                'storeRecords',
              ].contains(label)
              ? today.start
              : null,
          end:
              [
                'storeNet',
                'storeNetCollections',
                'storeRecords',
              ].contains(label)
              ? today.end
              : null,
        ),
        (d, _) => _report(d as StoreReport),
      ),
      child: StorePanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t(label), style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Text(
              currency
                  ? storeMoney(amount, L10n.of(context))
                  : TopGymDisplayFormat.number(amount),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ],
        ),
      ),
    );
    Widget bars(
      String title,
      List<(String, int)> values, {
      bool currency = true,
    }) {
      final max = values.fold<int>(
            1,
            (a, b) => b.$2.abs() > a ? b.$2.abs() : a,
          ),
          c = Theme.of(context).colorScheme;
      return StorePanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StoreSectionHeading(title: title, icon: Icons.bar_chart_rounded),
            if (values.isEmpty)
              Text(t('storeEmpty'))
            else
              SizedBox(
                height: 210,
                child: ListView(
                  children: [
                    for (final v in values)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Tooltip(
                          message:
                              '${v.$1}: ${currency ? storeMoney(v.$2, L10n.of(context)) : TopGymDisplayFormat.number(v.$2)}',
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      v.$1,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    currency
                                        ? storeMoney(v.$2, L10n.of(context))
                                        : TopGymDisplayFormat.number(v.$2),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelSmall,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              LinearProgressIndicator(
                                value: v.$2.abs() / max,
                                minHeight: 7,
                                borderRadius: BorderRadius.circular(4),
                                color: v.$2 < 0 ? c.error : c.primary,
                                backgroundColor: c.primaryContainer.withValues(
                                  alpha: .3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    final daily = data['daily'] as List<StoreRow>;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StoreSectionHeading(title: t('storeToday'), icon: Icons.today_outlined),
        StoreMetricGrid(
          children: [
            metric(
              'storeNet',
              today.metrics['net_sales_minor'] ?? 0,
              StoreReportKind.sales,
            ),
            metric(
              'storeNetCollections',
              todayMoney.metrics['net_collections_minor'] ?? 0,
              StoreReportKind.collections,
            ),
            metric(
              'storeRecords',
              today.metrics['records'] ?? 0,
              StoreReportKind.sales,
              currency: false,
            ),
            metric(
              'storeReceivables',
              due.metrics['outstanding_minor'] ?? 0,
              StoreReportKind.receivables,
            ),
            metric(
              'storePayables',
              payable.metrics['outstanding_minor'] ?? 0,
              StoreReportKind.payables,
            ),
          ],
        ),
        const SizedBox(height: 12),
        _metrics({
          'low_stock': stock.metrics['low_stock'] ?? 0,
          'quantity': stock.metrics['quantity'] ?? 0,
          'out_of_stock': stock.rows
              .where((r) => r['condition'] == 'saleable' && r['quantity'] == 0)
              .length,
          'skus': stock.rows.map((r) => r['sku_id']).toSet().length,
        }),
        const SizedBox(height: 20),
        StoreSectionHeading(
          title: t('storePeriod'),
          icon: Icons.analytics_outlined,
        ),
        _metrics({
          'net_sales_minor': sales.metrics['net_sales_minor'] ?? 0,
          'net_collections_minor': money.metrics['net_collections_minor'] ?? 0,
          'supplier_outflow_minor':
              money.metrics['supplier_outflow_minor'] ?? 0,
          'discount_minor': sales.metrics['discount_minor'] ?? 0,
        }),
        const SizedBox(height: 16),
        StoreGrid(
          maxColumns: 2,
          children: [
            bars(
              t('storeSales'),
              daily
                  .map((r) => ('${r['day']}', r['sales_minor'] as int))
                  .toList(),
            ),
            bars(
              t('storeCollections'),
              (data['methods'] as List<StoreRow>)
                  .map(
                    (r) => (
                      storeCell(L10n.of(context), 'method', r['method']),
                      r['amount_minor'] as int,
                    ),
                  )
                  .toList(),
            ),
            bars(
              t('storePerformance'),
              products.rows
                  .take(10)
                  .map(
                    (r) => (
                      '${r['name_ar']} · ${r['code']}',
                      r['quantity'] as int,
                    ),
                  )
                  .toList(),
              currency: false,
            ),
            bars(
              t('storePurchases'),
              daily
                  .map((r) => ('${r['day']}', r['purchase_minor'] as int))
                  .toList(),
            ),
          ],
        ),
        const SizedBox(height: 16),
        StoreSectionHeading(title: t('storeReceivables')),
        StoreTable(
          rows: due.rows,
          columns: const ['number', 'party', 'outstanding_minor', 'due_date'],
          onOpen: _document,
        ),
        const SizedBox(height: 16),
        StoreSectionHeading(title: t('storeLowStock')),
        StoreTable(
          rows: stock.rows
              .where(
                (r) =>
                    r['condition'] == 'saleable' &&
                    (r['quantity'] as int) <= (r['reorder_point'] as int),
              )
              .toList(),
          columns: const ['name_ar', 'code', 'location', 'quantity'],
          onOpen: (r) =>
              _action(() => storeStockAction(context, repo!, r, count: false)),
        ),
        const SizedBox(height: 16),
        StoreSectionHeading(title: t('storeReturns')),
        StoreTable(
          rows: returns.rows.take(10).toList(),
          columns: const ['number', 'party', 'kind', 'at', 'total_minor'],
          onOpen: _document,
        ),
      ],
    );
  }

  Widget _report(StoreReport report) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      StorePanel(
        tonal: true,
        padding: 12,
        child: LayoutBuilder(
          builder: (context, box) {
            final title = StoreSectionHeading(
              title: storeReportTitle(L10n.of(context), report.kind),
              subtitle: [
                report.branchName,
                report.scopeText,
              ].where((v) => v.isNotEmpty).join(' · '),
              icon: Icons.analytics_outlined,
            );
            final print = OutlinedButton.icon(
              onPressed: () => _action(() async {
                await printStoreReport(
                  context,
                  report,
                  ref.read(systemSettingsProvider),
                );
                return null;
              }),
              icon: const Icon(Icons.print_outlined),
              label: Text(t('storePrint')),
            );
            return box.maxWidth < 600
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      title,
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: print,
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: title),
                      const SizedBox(width: 16),
                      print,
                    ],
                  );
          },
        ),
      ),
      const SizedBox(height: 12),
      _metrics(report.metrics),
      const SizedBox(height: 12),
      if (report.kind == StoreReportKind.products)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(t('storeEstimate')),
        ),
      StoreTable(
        rows: report.rows,
        columns: report.columns,
        onOpen: (r) {
          if (r['id'] != null && report.kind != StoreReportKind.collections) {
            _document(r);
          } else if (r['document_id'] != null) {
            _document({'id': r['document_id']});
          }
        },
      ),
    ],
  );
  Future<void> _categories() async {
    await _inspect(
      t('storeCategories'),
      () => repo!.categories(),
      (data, reload) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.icon(
              onPressed: () => _action(() async {
                final result = await editStoreCategory(context, repo!);
                reload();
                return result;
              }),
              icon: const Icon(Icons.add),
              label: Text(t('storeAdd')),
            ),
          ),
          for (final row in data as List<StoreRow>)
            ListTile(
              title: Text(row['name'] as String),
              trailing: Wrap(
                children: [
                  _icon(
                    'storeEdit',
                    Icons.edit_outlined,
                    () => _action(() async {
                      final result = await editStoreCategory(
                        context,
                        repo!,
                        row: row,
                      );
                      reload();
                      return result;
                    }),
                  ),
                  _icon(
                    row['active'] == 1 ? 'storeArchive' : 'storeActivate',
                    Icons.archive_outlined,
                    () => _action(() async {
                      if (!await storeConfirm(
                        context,
                        key: 'storeArchiveConfirm',
                      )) {
                        return null;
                      }
                      final result = await repo!.saveCategory(
                        operationId: StoreRepository.uuid.v4(),
                        id: row['id'] as String,
                        name: row['name'] as String,
                        active: row['active'] != 1,
                      );
                      reload();
                      return result;
                    }),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _product(StoreRow row) async => _inspect(
    row['name_ar'] as String,
    () => repo!.skus(productId: row['id'] as String),
    (data, reload) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (manage)
          Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => _action(() async {
                  final result = await editStoreSku(
                    context,
                    repo!,
                    row['id'] as String,
                  );
                  reload();
                  return result;
                }),
                icon: const Icon(Icons.add),
                label: Text(t('storeAddSku')),
              ),
              OutlinedButton.icon(
                onPressed: () => _inspect(
                  t('storeMovements'),
                  () => repo!.productMovements(row['id'] as String),
                  (d, _) => StoreTable(
                    rows: (d as List<StoreRow>)
                        .map((r) => {...r, 'quantity': r['delta']})
                        .toList(),
                    columns: const [
                      'at',
                      'code',
                      'location',
                      'kind',
                      'quantity',
                      'actor',
                    ],
                    onOpen: (r) => _document({'id': r['document_id']}),
                  ),
                ),
                icon: const Icon(Icons.history),
                label: Text(t('storeMovements')),
              ),
              OutlinedButton.icon(
                onPressed: () => _action(() async {
                  await attachStoreFile(
                    context,
                    repo!,
                    productId: row['id'] as String,
                  );
                  return row['id'];
                }),
                icon: const Icon(Icons.attach_file),
                label: Text(t('storeAttach')),
              ),
            ],
          ),
        const SizedBox(height: 16),
        StoreTable(
          rows: data as List<StoreRow>,
          columns: [
            'code',
            'price_minor',
            if (manage) 'reference_cost_minor',
            'main_quantity',
            'retail_quantity',
          ],
          actions: (sku) => [
            if (manage) ...[
              _icon(
                'storeEdit',
                Icons.edit_outlined,
                () => _action(() async {
                  final result = await editStoreSku(
                    context,
                    repo!,
                    row['id'] as String,
                    row: sku,
                  );
                  reload();
                  return result;
                }),
              ),
              _icon(
                'storePriceHistory',
                Icons.history,
                () => _inspect(
                  t('storePriceHistory'),
                  () => repo!.priceHistory(sku['id'] as String),
                  (d, _) => StoreTable(
                    rows: (d as List<StoreRow>)
                        .map((r) => {...r, 'actor': r['actor_name']})
                        .toList(),
                    columns: const ['at', 'old_minor', 'new_minor', 'actor'],
                  ),
                ),
              ),
              _icon(
                sku['active'] == 1 ? 'storeArchive' : 'storeActivate',
                Icons.archive_outlined,
                () => _action(() async {
                  if (!await storeConfirm(
                    context,
                    key: 'storeArchiveConfirm',
                  )) {
                    return null;
                  }
                  final result = await repo!.saveSku(
                    operationId: StoreRepository.uuid.v4(),
                    id: sku['id'] as String,
                    productId: row['id'] as String,
                    code: sku['code'] as String,
                    barcode: sku['barcode'] as String?,
                    attributes: Map<String, String>.from(
                      await _attributes(sku),
                    ),
                    priceMinor: sku['price_minor'] as int,
                    reorderPoint: sku['reorder_point'] as int,
                    unit: sku['unit'] as String,
                    active: sku['active'] != 1,
                  );
                  reload();
                  return result;
                }),
              ),
            ],
          ],
        ),
      ],
    ),
  );
  Future<Map<String, dynamic>> _attributes(StoreRow sku) async =>
      Map<String, dynamic>.from(
        jsonDecode(sku['attributes_json'] as String) as Map,
      );
  Future<void> _party(StoreRow row) async => _inspect(
    row['name'] as String,
    () async => {
      'documents': await repo!.partyDocuments(row['id'] as String),
      'credit': await repo!.availableCredit(row['id'] as String),
      'statement': await repo!.partyStatement(row['id'] as String),
    },
    (data, _) {
      final d = data as Map;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${t('storeAvailableCredit')}: ${storeMoney(d['credit'] as int, L10n.of(context))}',
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.print_outlined),
              label: Text(t('storePrint')),
              onPressed: () => _action(() async {
                final settings = ref.read(systemSettingsProvider),
                    l = L10n(settings.locale);
                const columns = [
                  'number',
                  'at',
                  'kind',
                  'charge_minor',
                  'settlement_minor',
                  'credit_change_minor',
                  'cashflow_minor',
                  'outstanding_minor',
                ];
                await previewStorePdf(
                  context,
                  const LogicFitPrintService().buildTablePdf(
                    settings: settings,
                    title: '${t('storeCustomers')} · ${row['name']}',
                    scope: '${row['phone'] ?? ''}',
                    columns: columns.map((c) => storeLabel(l, c)).toList(),
                    rows: (d['statement'] as List<StoreRow>)
                        .map(
                          (r) => columns
                              .map((c) => storeCell(l, c, r[c]))
                              .toList(),
                        )
                        .toList(),
                  ),
                  row['name'] as String,
                );
                return null;
              }),
            ),
          ),
          const SizedBox(height: 16),
          StoreTable(
            rows: (d['documents'] as List<StoreRow>)
                .map((r) => {...r, 'outstanding_minor': r['outstanding']})
                .toList(),
            columns: const [
              'number',
              'kind',
              'at',
              'total_minor',
              'outstanding_minor',
              'due_date',
            ],
            onOpen: _document,
          ),
          const SizedBox(height: 16),
          Text(
            t('storeMovements'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          StoreTable(
            rows: d['statement'] as List<StoreRow>,
            columns: const [
              'number',
              'at',
              'kind',
              'charge_minor',
              'settlement_minor',
              'credit_change_minor',
              'cashflow_minor',
              'outstanding_minor',
            ],
            onOpen: (r) => _document({'id': r['document_id']}),
          ),
        ],
      );
    },
  );
  Future<void> _document(
    StoreRow row,
  ) async => _inspect(t('storeDetails'), () => repo!.details(row['id'] as String), (
    value,
    reload,
  ) {
    final data = value as StoreRow,
        doc = data['document'] as StoreRow,
        lines = data['lines'] as List<StoreRow>,
        id = doc['id'] as String;
    Future<void> change(Future<String?> Function() action) => _action(() async {
      final result = await action();
      reload();
      return result;
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StorePanel(
          tonal: true,
          child: StoreMetricGrid(
            minimumWidth: 220,
            children: [
              StoreValue(
                label: t('storeNumber'),
                value:
                    '${storeCell(L10n.of(context), 'kind', doc['kind'])} #${doc['number']}',
              ),
              StoreValue(
                label: t('storeDate'),
                value: storeCell(L10n.of(context), 'at', doc['at']),
              ),
              StoreValue(
                label: t('storePartyFilter'),
                value: '${data['party_name'] ?? t('storeWalkIn')}',
              ),
              StoreValue(
                label: t('storeActor'),
                value: '${data['actor_name']}',
              ),
              if (data['current_due'] != null)
                StoreValue(
                  label: t('storeDue'),
                  value: '${data['current_due']}',
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _metrics({
          'total_minor': doc['total_minor'] as int,
          'outstanding_minor': data['outstanding'] as int,
        }),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (['sale', 'purchase'].contains(doc['kind']) &&
                (data['outstanding'] as int) > 0)
              FilledButton.icon(
                onPressed: () =>
                    change(() => settleStoreInvoice(context, repo!, id)),
                icon: const Icon(Icons.payments_outlined),
                label: Text(t('storeReceipt')),
              ),
            if (manage && ['sale', 'purchase'].contains(doc['kind']))
              OutlinedButton.icon(
                onPressed: () =>
                    change(() => returnStoreInvoice(context, repo!, id)),
                icon: const Icon(Icons.assignment_return_outlined),
                label: Text(t('storeReturn')),
              ),
            OutlinedButton.icon(
              onPressed: () => _action(() async {
                await attachStoreFile(context, repo!, documentId: id);
                reload();
                return id;
              }),
              icon: const Icon(Icons.attach_file),
              label: Text(t('storeAttach')),
            ),
            OutlinedButton.icon(
              onPressed: () => _action(() async {
                final settings = ref.read(systemSettingsProvider),
                    l = L10n(settings.locale);
                await previewStorePdf(
                  context,
                  const LogicFitPrintService().buildTablePdf(
                    settings: settings,
                    title:
                        '${storeCell(l, 'kind', doc['kind'])} #${doc['number']}',
                    scope:
                        '${data['branch_name']} · ${data['party_name'] ?? t('storeWalkIn')} · ${storeCell(l, 'at', doc['at'])}',
                    columns: [
                      'storeName',
                      'storeSku',
                      'storeQuantity',
                      'storePrice',
                      'storeDiscounts',
                      'storeTotal',
                    ].map(l.message).toList(),
                    rows: lines
                        .map(
                          (r) => [
                            '${r['name_snapshot']}',
                            '${r['sku_snapshot']}',
                            '${r['quantity']}',
                            storeMoney(r['unit_minor'] as int, l),
                            storeMoney(
                              (r['line_discount_minor'] as int) +
                                  (r['invoice_discount_minor'] as int),
                              l,
                            ),
                            storeMoney(r['net_minor'] as int, l),
                          ],
                        )
                        .toList(),
                    summary: [
                      '${t('storeTotal')}: ${storeMoney(doc['total_minor'] as int, l)}',
                      '${t('storeOutstanding')}: ${storeMoney(data['outstanding'] as int, l)}',
                      '${t('storeShipping')}: ${storeMoney(doc['shipping_minor'] as int, l)}',
                      if (data['current_due'] != null)
                        '${t('storeDue')}: ${data['current_due']}',
                      for (final m in (data['money'] as List<StoreRow>).where(
                        (r) => r['reversal_reason'] == null,
                      ))
                        '${storeCell(l, 'method', m['method'])}: ${storeMoney(m['amount_minor'] as int, l)} · ${storeCell(l, 'at', m['at'])}',
                    ],
                  ),
                  '${t('storeDetails')} #${doc['number']}',
                );
                return null;
              }),
              icon: const Icon(Icons.print_outlined),
              label: Text(t('storePrint')),
            ),
          ],
        ),
        const SizedBox(height: 16),
        StoreSectionHeading(
          title: t('storeItemsSection'),
          icon: Icons.shopping_bag_outlined,
        ),
        StoreTable(
          rows: lines
              .map(
                (r) => {
                  ...r,
                  'name_ar': r['name_snapshot'],
                  'code': r['sku_snapshot'],
                },
              )
              .toList(),
          columns: const [
            'name_ar',
            'code',
            'quantity',
            'unit_minor',
            'net_minor',
          ],
        ),
        const SizedBox(height: 16),
        StoreSectionHeading(title: t('storeCollections')),
        StoreTable(
          rows: data['money'] as List<StoreRow>,
          columns: const [
            'at',
            'kind',
            'method',
            'amount_minor',
            'reversal_reason',
          ],
          actions: manage
              ? (r) => [
                  if (doc['party_id'] != null &&
                      r['reversal_reason'] == null &&
                      [
                        'sale_collection',
                        'purchase_payment',
                      ].contains(r['kind']) &&
                      (data['returns'] as List).isEmpty)
                    _icon(
                      'storePaymentReversal',
                      Icons.undo,
                      () => change(
                        () => reverseStorePayment(
                          context,
                          repo!,
                          r['id'] as String,
                        ),
                      ),
                    ),
                ]
              : null,
        ),
        if (manage)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: () => _inspect(
                t('storeAudit'),
                () => repo!.audit(id),
                (d, _) => StoreTable(
                  rows: d as List<StoreRow>,
                  columns: const ['at', 'action', 'actor'],
                ),
              ),
              icon: const Icon(Icons.history),
              label: Text(t('storeAudit')),
            ),
          ),
        const SizedBox(height: 16),
        StoreSectionHeading(title: t('storeReturns')),
        StoreTable(
          rows: data['returns'] as List<StoreRow>,
          columns: const [
            'number',
            'at',
            'total_minor',
            'cash_settlement_minor',
            'debt_settlement_minor',
            'credit_settlement_minor',
          ],
          onOpen: _document,
        ),
        const SizedBox(height: 16),
        StoreSectionHeading(title: t('storeAttachments')),
        for (final a in data['attachments'] as List<StoreRow>)
          ListTile(
            leading: const Icon(Icons.attach_file),
            title: Text(a['name'] as String),
            onTap: () => _action(() async {
              final file = await repo!.attachment(a['id'] as String);
              if (!mounted) return null;
              if (a['mime'] == 'application/pdf') {
                await previewStorePdf(
                  context,
                  file.readAsBytes(),
                  a['name'] as String,
                );
              } else {
                await showDialog<void>(
                  context: context,
                  builder: (c) => Dialog(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: IconButton(
                            tooltip: t('storeClose'),
                            onPressed: () => Navigator.pop(c),
                            icon: const Icon(Icons.close),
                          ),
                        ),
                        Flexible(child: Image.file(file, fit: BoxFit.contain)),
                      ],
                    ),
                  ),
                );
              }
              return null;
            }),
          ),
      ],
    );
  });
  Future<void> _inspect(
    String title,
    Future<Object> Function() load,
    Widget Function(Object, VoidCallback) content,
  ) async {
    var data = load();
    await showDialog<void>(
      context: context,
      animationStyle: TopGymMotion.dialogStyle(context),
      builder: (dialogContext) => StatefulBuilder(
        builder: (c, setDialog) {
          void reload() {
            if (!c.mounted) return;
            final next = load();
            setDialog(() {
              data = next;
            });
          }

          return Dialog(
            insetPadding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 1100,
                maxHeight: MediaQuery.sizeOf(c).height - 48,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Theme.of(c).colorScheme.surfaceContainerLow,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(TopGymRadius.modal),
                      ),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          Icons.article_outlined,
                          color: Theme.of(c).colorScheme.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            title,
                            style: Theme.of(c).textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          tooltip: t('storeClose'),
                          onPressed: () => Navigator.pop(c),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: FutureBuilder<Object>(
                        future: data,
                        builder: (c, s) {
                          if (s.hasError) {
                            return Column(
                              children: [
                                Text(storeError(c, s.error!)),
                                TextButton(
                                  onPressed: reload,
                                  child: Text(t('storeRetry')),
                                ),
                              ],
                            );
                          }
                          if (!s.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          return content(s.data!, reload);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (mounted) setState(_reload);
  }
}

class StoreTable extends StatefulWidget {
  const StoreTable({
    super.key,
    required this.rows,
    required this.columns,
    this.onOpen,
    this.actions,
  });
  final List<StoreRow> rows;
  final List<String> columns;
  final ValueChanged<StoreRow>? onOpen;
  final List<Widget> Function(StoreRow)? actions;
  @override
  State<StoreTable> createState() => _StoreTableState();
}

class _StoreTableState extends State<StoreTable> {
  int page = 0;
  static const size = 10;
  @override
  void didUpdateWidget(covariant StoreTable old) {
    super.didUpdateWidget(old);
    if (page * size >= widget.rows.length) page = 0;
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context),
        c = Theme.of(context).colorScheme,
        total = widget.rows.length;
    if (total == 0) {
      return const StorePanel(child: StoreEmptyState());
    }
    final visibleRows = widget.rows.skip(page * size).take(size).toList();
    final actionWidgets = {
      for (final row in visibleRows)
        row: widget.actions?.call(row) ?? <Widget>[],
    };
    final actionCount = actionWidgets.values.fold<int>(
      1,
      (count, actions) => actions.length > count ? actions.length : count,
    );
    final actionWidth = 32.0 + actionCount * 48 + (actionCount - 1) * 4;
    return StorePanel(
      padding: 0,
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, b) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints.tightFor(
                  width: b.maxWidth.clamp(
                    widget.columns.length * 112.0 +
                        (widget.actions == null ? 0 : actionWidth),
                    double.infinity,
                  ),
                ),
                child: DataTable(
                  showCheckboxColumn: false,
                  columnSpacing: 20,
                  horizontalMargin: 16,
                  headingRowHeight: 48,
                  headingTextStyle: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: c.onSurface,
                      ),
                  dividerThickness: .6,
                  dataRowMinHeight: 48,
                  dataRowMaxHeight: 64,
                  headingRowColor: WidgetStatePropertyAll(
                    c.primaryContainer.withValues(alpha: .3),
                  ),
                  columns: [
                    for (final key in widget.columns)
                      DataColumn(
                        columnWidth: FlexColumnWidth(
                          ['name_ar', 'party', 'notes'].contains(key) ? 1.5 : 1,
                        ),
                        label: Expanded(
                          child: Text(
                            storeLabel(l, key),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    if (widget.actions != null)
                      DataColumn(
                        columnWidth: FixedColumnWidth(actionWidth),
                        label: Expanded(
                          child: Text(
                            l.message('storeActions'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                  rows: [
                    for (final row in visibleRows)
                      DataRow(
                        onSelectChanged: widget.onOpen == null
                            ? null
                            : (_) => widget.onOpen!(row),
                        color: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.hovered)
                              ? c.primary.withValues(alpha: .05)
                              : null,
                        ),
                        cells: [
                          for (final col in widget.columns)
                            DataCell(
                              Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 240,
                                  ),
                                  child: Tooltip(
                                    message: storeCell(l, col, row[col]),
                                    child: col == 'status'
                                        ? StoreBadge(
                                            label: storeCell(l, col, row[col]),
                                            positive: row[col] == 'paid',
                                            warning: [
                                              'partial',
                                              'credit',
                                            ].contains(row[col]),
                                          )
                                        : Text(
                                            storeCell(l, col, row[col]),
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  fontWeight:
                                                      col.endsWith('_minor')
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          if (widget.actions != null)
                            DataCell(
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                spacing: 4,
                                children: actionWidgets[row]!,
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    '${l.message('storeRecords')}: ${TopGymDisplayFormat.number(total, locale: l.isEnglish ? 'en' : 'ar')}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Text(
                  '${TopGymDisplayFormat.number(page * size + 1, locale: l.isEnglish ? 'en' : 'ar')}–${TopGymDisplayFormat.number(((page + 1) * size).clamp(0, total), locale: l.isEnglish ? 'en' : 'ar')} / ${TopGymDisplayFormat.number(total, locale: l.isEnglish ? 'en' : 'ar')}',
                ),
                IconButton(
                  tooltip: MaterialLocalizations.of(
                    context,
                  ).previousPageTooltip,
                  onPressed: page == 0 ? null : () => setState(() => page--),
                  icon: Icon(
                    l.isEnglish ? Icons.chevron_left : Icons.chevron_right,
                  ),
                ),
                IconButton(
                  tooltip: MaterialLocalizations.of(context).nextPageTooltip,
                  onPressed: (page + 1) * size >= total
                      ? null
                      : () => setState(() => page++),
                  icon: Icon(
                    l.isEnglish ? Icons.chevron_right : Icons.chevron_left,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
