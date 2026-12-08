import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/navigation/app_route_registry.dart';
import '../../../app/navigation/navigation_service.dart';
import '../../../app/navigation/guided_workflow_engine.dart';
import '../../../app/widgets/compact_filter_tabs.dart';
import '../../../app/widgets/top_gym_notification.dart';
import '../../../app/widgets/workspace_list_toolbar.dart';
import '../../../app/widgets/workspace_page_heading.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../data/expenses_repository.dart';

class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({
    super.key,
    required this.canCreate,
    required this.canEdit,
    required this.canVoid,
    this.assistantRecordSelection,
  });

  final bool canCreate, canEdit, canVoid;
  final AssistantRecordSelection? assistantRecordSelection;

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  Future<ExpensePage>? _future;
  ExpensesRepository? _repository;
  int? _handledAssistantRecordRequest;
  String _status = 'active', _method = '';
  int _page = 0;
  static const _pageSize = 5;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _load({bool resetPage = false}) {
    if (_repository == null) return;
    if (resetPage) _page = 0;
    setState(() {
      _future = _repository!.list(
        search: _search.text,
        status: _status,
        method: _method,
        page: _page,
        pageSize: _pageSize,
      );
    });
  }

  Future<void> _add() async {
    final repo = _repository!;
    AssistantWorkflowRuntime.session.completeEvent('expense.registration.open');
    final saved = await showExpenseFormDialog(context, repository: repo);
    if (!mounted || saved != true) return;
    AssistantWorkflowRuntime.session.completeEvent(
      'expense.registration.saved',
    );
    _load(resetPage: true);
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(dashboardAnalyticsProvider);
    TopGymNotification.show(
      context,
      L10n.tr(context, 'expenseSaved'),
      type: TopGymNotificationType.success,
    );
  }

  Future<void> _edit(ExpenseRecord record) async {
    AssistantWorkflowRuntime.session.completeEvent('expense.update.open');
    final saved = await showExpenseFormDialog(
      context,
      repository: _repository!,
      initial: record,
    );
    if (!mounted || saved != true) return;
    AssistantWorkflowRuntime.session.completeEvent('expense.update.saved');
    _load();
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(dashboardAnalyticsProvider);
    TopGymNotification.show(
      context,
      L10n.tr(context, 'expenseUpdated'),
      type: TopGymNotificationType.success,
    );
  }

  Future<void> _void(ExpenseRecord record) async {
    AssistantWorkflowRuntime.session.completeEvent('expense.void.open');
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => _VoidExpenseDialog(description: record.description),
    );
    if (!mounted || reason == null) return;
    try {
      await _repository!.voidExpense(id: record.id, reason: reason);
      if (!mounted) return;
      AssistantWorkflowRuntime.session.completeEvent('expense.void.saved');
      _load();
      ref.invalidate(dashboardSummaryProvider);
      ref.invalidate(dashboardAnalyticsProvider);
      TopGymNotification.show(
        context,
        L10n.tr(context, 'expenseVoided'),
        type: TopGymNotificationType.success,
      );
    } on Object catch (error) {
      if (mounted) _showError(error);
    }
  }

  void _showError(Object error) => TopGymNotification.show(
    context,
    _expenseError(context, error),
    type: TopGymNotificationType.error,
  );

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(expensesRepositoryProvider);
    if (_repository != repository) {
      _repository = repository;
      _future = repository.list(
        search: _search.text,
        status: _status,
        method: _method,
        page: _page,
        pageSize: _pageSize,
      );
    }
    final selection = widget.assistantRecordSelection;
    if (selection?.entityType == 'expense' &&
        selection?.requestId != _handledAssistantRecordRequest) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openAssistantRecordIfRequested(repository);
      });
    }
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(24, 18, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WorkspacePageHeading(
              title: L10n.tr(context, 'expensesTitle'),
              subtitle: L10n.tr(context, 'expensesSubtitle'),
              titleKey: const ValueKey('expenses-title'),
              actions: [
                if (widget.canCreate)
                  GuideTarget(
                    id: 'expenses.add',
                    route: AppRouteId.expenses,
                    explanationAr:
                        'يفتح نموذج المصروف الحالي. يتطلب حفظ المصروف مراجعة الوصف والمبلغ والتحقق الموجودين.',
                    explanationEn:
                        'Opens the current expense form. Saving requires reviewing its description, amount, and existing validation.',
                    child: WorkspaceAddButton(
                      key: const ValueKey('expenses-add-button'),
                      label: L10n.tr(context, 'expenseAdd'),
                      icon: Icons.add_rounded,
                      onPressed: _add,
                    ),
                  ),
                IconButton.filledTonal(
                  tooltip: L10n.tr(context, 'refreshExpenses'),
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            WorkspaceListToolbar(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 320,
                        child: TextField(
                          controller: _search,
                          onChanged: (_) {
                            _debounce?.cancel();
                            _debounce = Timer(
                              const Duration(milliseconds: 250),
                              () => _load(resetPage: true),
                            );
                          },
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search_rounded),
                            hintText: L10n.tr(context, 'searchExpenses'),
                            isDense: true,
                            suffixIcon: IconButton(
                              tooltip: L10n.tr(context, 'clearSearch2d8ed6'),
                              onPressed: () {
                                _search.clear();
                                _load(resetPage: true);
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ),
                        ),
                      ),
                      CompactFilterTabs<String>(
                        options: [
                          FilterTabOption(
                            value: '',
                            label: L10n.tr(context, 'allExpenseMethods'),
                          ),
                          FilterTabOption(
                            value: 'cash',
                            label: L10n.tr(context, 'cashbaaa80'),
                          ),
                          FilterTabOption(
                            value: 'transfer',
                            label: L10n.tr(context, 'transfer0326e4'),
                          ),
                        ],
                        selectedValue: _method,
                        onChanged: (value) {
                          _method = value;
                          _load(resetPage: true);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  CompactFilterTabs<String>(
                    options: [
                      FilterTabOption(
                        value: 'active',
                        label: L10n.tr(context, 'active41b054'),
                      ),
                      FilterTabOption(
                        value: '',
                        label: L10n.tr(context, 'allStatuses8029f6'),
                      ),
                      FilterTabOption(
                        value: 'voided',
                        label: L10n.tr(context, 'expenseVoidedStatus'),
                      ),
                    ],
                    selectedValue: _status,
                    onChanged: (value) {
                      _status = value;
                      _load(resetPage: true);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: FutureBuilder<ExpensePage>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return _MessagePanel(
                      icon: Icons.error_outline_rounded,
                      message: _expenseError(context, snapshot.error!),
                      action: TextButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(L10n.tr(context, 'retry2e47b5')),
                      ),
                    );
                  }
                  final page = snapshot.data!;
                  if (page.count == 0) {
                    return _MessagePanel(
                      icon: Icons.receipt_long_outlined,
                      message: L10n.tr(context, 'expensesEmpty'),
                    );
                  }
                  return Column(
                    children: [
                      _ExpenseTotals(page: page),
                      const SizedBox(height: 10),
                      Expanded(
                        child: Card(
                          clipBehavior: Clip.antiAlias,
                          child: LayoutBuilder(
                            builder: (context, constraints) => SingleChildScrollView(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minWidth: constraints.maxWidth,
                                  ),
                                  child: GuideTarget(
                                    id: 'expenses.list',
                                    route: AppRouteId.expenses,
                                    explanationAr:
                                        'يعرض سجل المصروفات حسب البحث وطريقة الدفع والحالة، مع إجماليات وصفحات. الإجراءات المتاحة تعتمد على الصلاحية وحالة المصروف.',
                                    explanationEn:
                                        'Shows expenses filtered by search, payment method, and status, with totals and pagination. Available actions depend on permissions and expense state.',
                                    child: DataTable(
                                      headingRowHeight: 48,
                                      dataRowMinHeight: 54,
                                      dataRowMaxHeight: 62,
                                      horizontalMargin: 18,
                                      columnSpacing: 24,
                                      headingTextStyle: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                      columns: [
                                        DataColumn(
                                          headingRowAlignment:
                                              MainAxisAlignment.center,
                                          label: Text(
                                            L10n.tr(
                                              context,
                                              'expenseDescription',
                                            ),
                                          ),
                                        ),
                                        DataColumn(
                                          headingRowAlignment:
                                              MainAxisAlignment.center,
                                          label: Text(
                                            L10n.tr(context, 'amount070521'),
                                          ),
                                        ),
                                        DataColumn(
                                          headingRowAlignment:
                                              MainAxisAlignment.center,
                                          label: Text(
                                            L10n.tr(context, 'method30bc75'),
                                          ),
                                        ),
                                        DataColumn(
                                          headingRowAlignment:
                                              MainAxisAlignment.center,
                                          label: Text(
                                            L10n.tr(context, 'expenseDate'),
                                          ),
                                        ),
                                        DataColumn(
                                          headingRowAlignment:
                                              MainAxisAlignment.center,
                                          label: Text(
                                            L10n.tr(
                                              context,
                                              'staffMember130fe1',
                                            ),
                                          ),
                                        ),
                                        DataColumn(
                                          headingRowAlignment:
                                              MainAxisAlignment.center,
                                          label: Text(
                                            L10n.tr(context, 'statusd63704'),
                                          ),
                                        ),
                                        DataColumn(
                                          headingRowAlignment:
                                              MainAxisAlignment.center,
                                          label: Text(
                                            L10n.tr(context, 'actions'),
                                          ),
                                        ),
                                      ],
                                      rows: [
                                        for (final row in page.rows)
                                          DataRow(
                                            onSelectChanged: (_) =>
                                                _showDetails(context, row),
                                            cells: [
                                              DataCell(
                                                Center(
                                                  child: SizedBox(
                                                    width: 220,
                                                    child: Text(
                                                      row.description,
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      textAlign:
                                                          TextAlign.center,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              DataCell(
                                                Center(
                                                  child: Text(
                                                    _money(row.amountMinor),
                                                    textAlign: TextAlign.center,
                                                  ),
                                                ),
                                              ),
                                              DataCell(
                                                Center(
                                                  child: Text(
                                                    row.method == 'cash'
                                                        ? L10n.tr(
                                                            context,
                                                            'cashbaaa80',
                                                          )
                                                        : L10n.tr(
                                                            context,
                                                            'transfer0326e4',
                                                          ),
                                                    textAlign: TextAlign.center,
                                                  ),
                                                ),
                                              ),
                                              DataCell(
                                                Center(
                                                  child: Text(
                                                    _dateTime(row.expenseAt),
                                                    textAlign: TextAlign.center,
                                                  ),
                                                ),
                                              ),
                                              DataCell(
                                                Center(
                                                  child: Text(
                                                    row.staffName ?? '-',
                                                    textAlign: TextAlign.center,
                                                  ),
                                                ),
                                              ),
                                              DataCell(
                                                Center(
                                                  child: _ExpenseStatus(
                                                    voided: row.isVoided,
                                                  ),
                                                ),
                                              ),
                                              DataCell(
                                                Center(
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      GuideTarget(
                                                        id: 'expense.row.details:${row.id}',
                                                        route:
                                                            AppRouteId.expenses,
                                                        explanationAr:
                                                            'يعرض تفاصيل هذا المصروف وسجل الإلغاء إن وُجد.',
                                                        explanationEn:
                                                            'Opens the details for this exact expense, including its void reason when present.',
                                                        child: IconButton(
                                                          key: ValueKey(
                                                            'expense-details-${row.id}',
                                                          ),
                                                          tooltip: L10n.tr(
                                                            context,
                                                            'permissionDetails',
                                                          ),
                                                          onPressed: () =>
                                                              _showDetails(
                                                                context,
                                                                row,
                                                              ),
                                                          icon: const Icon(
                                                            Icons
                                                                .visibility_outlined,
                                                          ),
                                                        ),
                                                      ),
                                                      if (widget.canEdit &&
                                                          !row.isVoided)
                                                        GuideTarget(
                                                          id: 'expense.row.edit:${row.id}',
                                                          route: AppRouteId
                                                              .expenses,
                                                          explanationAr:
                                                              'يفتح تعديل المصروف المحدد. يجب أن يكون السجل نشطًا وتتوفر صلاحية التعديل.',
                                                          explanationEn:
                                                              'Opens the selected expense for editing. The record must be active and the edit permission available.',
                                                          child: IconButton(
                                                            key: ValueKey(
                                                              'expense-edit-${row.id}',
                                                            ),
                                                            tooltip: L10n.tr(
                                                              context,
                                                              'permissionEdit',
                                                            ),
                                                            onPressed: () =>
                                                                _edit(row),
                                                            icon: const Icon(
                                                              Icons
                                                                  .edit_outlined,
                                                            ),
                                                          ),
                                                        ),
                                                      if (widget.canVoid &&
                                                          !row.isVoided)
                                                        GuideTarget(
                                                          id: 'expense.row.void:${row.id}',
                                                          route: AppRouteId
                                                              .expenses,
                                                          explanationAr:
                                                              'يفتح إلغاء المصروف مع طلب سبب. يظل السجل محفوظًا للتدقيق ويُستبعد من الإجماليات.',
                                                          explanationEn:
                                                              'Opens the expense-void confirmation and requires a reason. The record remains in audit history and is excluded from totals.',
                                                          child: IconButton(
                                                            key: ValueKey(
                                                              'expense-void-${row.id}',
                                                            ),
                                                            tooltip: L10n.tr(
                                                              context,
                                                              'expenseVoidAction',
                                                            ),
                                                            onPressed: () =>
                                                                _void(row),
                                                            icon: Icon(
                                                              Icons
                                                                  .delete_outline_rounded,
                                                              color:
                                                                  colors.error,
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      _Pagination(
                        page: _page,
                        pageSize: _pageSize,
                        count: page.count,
                        onPage: (value) {
                          _page = value;
                          _load();
                        },
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDetails(BuildContext context, ExpenseRecord record) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(L10n.tr(context, 'expenseDetails')),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _DetailLine(
                L10n.tr(context, 'expenseDescription'),
                record.description,
              ),
              _DetailLine(
                L10n.tr(context, 'amount070521'),
                _money(record.amountMinor),
              ),
              _DetailLine(
                L10n.tr(context, 'method30bc75'),
                record.method == 'cash'
                    ? L10n.tr(context, 'cashbaaa80')
                    : L10n.tr(context, 'transfer0326e4'),
              ),
              _DetailLine(
                L10n.tr(context, 'expenseDate'),
                _dateTime(record.expenseAt),
              ),
              _DetailLine(
                L10n.tr(context, 'staffMember130fe1'),
                record.staffName ?? '—',
              ),
              if ((record.notes ?? '').isNotEmpty)
                _DetailLine(L10n.tr(context, 'notes480656'), record.notes!),
              if (record.isVoided) ...[
                _DetailLine(
                  L10n.tr(context, 'expenseVoidedStatus'),
                  record.voidReason ?? '',
                ),
                _DetailLine(
                  L10n.tr(context, 'expenseVoidedBy'),
                  record.voidedByName ?? '—',
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(L10n.tr(context, 'close5bf826')),
          ),
        ],
      ),
    );
  }

  Future<void> _openAssistantRecordIfRequested(
    ExpensesRepository repository,
  ) async {
    final selection = widget.assistantRecordSelection;
    if (!mounted ||
        selection == null ||
        selection.entityType != 'expense' ||
        selection.requestId == _handledAssistantRecordRequest) {
      return;
    }
    _handledAssistantRecordRequest = selection.requestId;
    try {
      final record = await repository.details(selection.id);
      if (!mounted) return;
      await _showDetails(context, record);
    } on Object catch (error) {
      if (mounted) _showError(error);
    }
  }

  String _money(int minor) => TopGymDisplayFormat.moneyMinor(minor);

  String _dateTime(DateTime value) =>
      '${TopGymDisplayFormat.date(value.toLocal())} ${TopGymDisplayFormat.time(value.toLocal())}';
}

Future<bool?> showExpenseFormDialog(
  BuildContext context, {
  required ExpensesRepository repository,
  ExpenseRecord? initial,
}) => showDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (context) =>
      _ExpenseFormDialog(repository: repository, initial: initial),
);

class _ExpenseFormDialog extends StatefulWidget {
  const _ExpenseFormDialog({required this.repository, this.initial});
  final ExpensesRepository repository;
  final ExpenseRecord? initial;
  @override
  State<_ExpenseFormDialog> createState() => _ExpenseFormDialogState();
}

class _ExpenseFormDialogState extends State<_ExpenseFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _description;
  late final TextEditingController _amount;
  late final TextEditingController _notes;
  late DateTime _expenseAt;
  late String _method;
  bool _saving = false;
  final _id = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    final record = widget.initial;
    _description = TextEditingController(text: record?.description ?? '');
    _amount = TextEditingController(
      text: record == null
          ? ''
          : TopGymDisplayFormat.editableMoneyMinor(record.amountMinor),
    );
    _notes = TextEditingController(text: record?.notes ?? '');
    _expenseAt = record?.expenseAt.toLocal() ?? DateTime.now();
    _method = record?.method ?? 'cash';
  }

  @override
  void dispose() {
    _description.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: today,
      initialDate: _expenseAt.isAfter(today) ? today : _expenseAt,
    );
    if (date != null && mounted) {
      setState(
        () => _expenseAt = DateTime(
          date.year,
          date.month,
          date.day,
          _expenseAt.hour,
          _expenseAt.minute,
        ),
      );
    }
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final minor = _parseMoney(_amount.text);
    if (minor == null) return;
    setState(() => _saving = true);
    try {
      if (widget.initial == null) {
        await widget.repository.create(
          idempotencyKey: _id,
          description: _description.text,
          amountMinor: minor,
          method: _method,
          expenseAt: _expenseAt,
          notes: _notes.text,
        );
      } else {
        await widget.repository.update(
          id: widget.initial!.id,
          expectedVersion: widget.initial!.rowVersion,
          description: _description.text,
          amountMinor: minor,
          method: _method,
          expenseAt: _expenseAt,
          notes: _notes.text,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on Object catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        TopGymNotification.show(
          context,
          _expenseError(context, error),
          type: TopGymNotificationType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    child: Stack(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 700),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(24, 20, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        L10n.tr(
                          context,
                          widget.initial == null ? 'expenseAdd' : 'expenseEdit',
                        ),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: L10n.tr(context, 'close5bf826'),
                      onPressed: _saving
                          ? null
                          : () => Navigator.pop(context, false),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(24),
                    children: [
                      GuideTarget(
                        id: 'expense.form.description',
                        route: AppRouteId.expenses,
                        explanationAr:
                            'وصف المصروف مطلوب ويُتحقق من طوله وفق القاعدة الحالية للنموذج.',
                        explanationEn:
                            'The expense description is required and its length is checked by the form’s current rule.',
                        child: TextFormField(
                          key: const ValueKey('expense-form-description'),
                          controller: _description,
                          maxLength: 180,
                          autofocus: true,
                          onChanged: (value) {
                            final description = value.trim();
                            if (description.isNotEmpty &&
                                description.length <= 180) {
                              final operation = widget.initial == null
                                  ? 'expense.registration'
                                  : 'expense.update';
                              AssistantWorkflowRuntime.session.completeEvent(
                                '$operation.description.valid',
                              );
                            }
                          },
                          decoration: InputDecoration(
                            labelText: L10n.tr(context, 'expenseDescription'),
                            prefixIcon: const Icon(Icons.edit_note_rounded),
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? L10n.tr(context, 'expenseRequired')
                              : value.trim().length > 180
                              ? L10n.tr(context, 'expenseDescriptionTooLong')
                              : null,
                        ),
                      ),
                      const SizedBox(height: 12),
                      GuideTarget(
                        id: 'expense.form.amount',
                        route: AppRouteId.expenses,
                        explanationAr:
                            'أدخل مبلغًا صالحًا؛ يستخدم النموذج تنسيق العملة والتحقق الحاليين.',
                        explanationEn:
                            'Enter a valid amount; the form applies its current currency formatting and validation.',
                        child: TextFormField(
                          key: const ValueKey('expense-form-amount'),
                          controller: _amount,
                          inputFormatters: const [CurrencyInputFormatter()],
                          onChanged: (value) {
                            if (_parseMoney(value) != null) {
                              final operation = widget.initial == null
                                  ? 'expense.registration'
                                  : 'expense.update';
                              AssistantWorkflowRuntime.session.completeEvent(
                                '$operation.amount.valid',
                              );
                            }
                          },
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: L10n.tr(context, 'amount070521'),
                            prefixIcon: const Icon(Icons.payments_outlined),
                            suffixText: TopGymDisplayFormat.currencyLabel(
                              locale: L10n.of(context).isEnglish ? 'en' : 'ar',
                            ),
                          ),
                          validator: (value) => _parseMoney(value ?? '') == null
                              ? L10n.tr(context, 'expenseInvalidAmount')
                              : null,
                        ),
                      ),
                      const SizedBox(height: 16),
                      GuideTarget(
                        id: 'expense.form.method',
                        route: AppRouteId.expenses,
                        explanationAr:
                            'حدد طريقة تسجيل المصروف: نقدي أو تحويل.',
                        explanationEn:
                            'Select how this expense was paid: cash or transfer.',
                        child: DropdownButtonFormField<String>(
                          key: const ValueKey('expense-form-method'),
                          initialValue: _method,
                          decoration: InputDecoration(
                            labelText: L10n.tr(context, 'method30bc75'),
                            prefixIcon: const Icon(
                              Icons.account_balance_wallet_outlined,
                            ),
                          ),
                          items: [
                            DropdownMenuItem(
                              value: 'cash',
                              child: Text(L10n.tr(context, 'cashbaaa80')),
                            ),
                            DropdownMenuItem(
                              value: 'transfer',
                              child: Text(L10n.tr(context, 'transfer0326e4')),
                            ),
                          ],
                          onChanged: _saving
                              ? null
                              : (value) {
                                  if (value != null) {
                                    setState(() => _method = value);
                                  }
                                },
                        ),
                      ),
                      const SizedBox(height: 12),
                      GuideTarget(
                        id: 'expense.form.date',
                        route: AppRouteId.expenses,
                        explanationAr:
                            'حدد تاريخ المصروف؛ منتقي التاريخ الحالي لا يسمح بتاريخ لاحق لليوم.',
                        explanationEn:
                            'Select the expense date; the existing picker does not allow a future date.',
                        child: OutlinedButton.icon(
                          key: const ValueKey('expense-form-date'),
                          onPressed: _saving ? null : _pickDate,
                          icon: const Icon(Icons.calendar_month_outlined),
                          label: Text(
                            '${L10n.tr(context, 'expenseDate')}: ${TopGymDisplayFormat.date(_expenseAt)}',
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      GuideTarget(
                        id: 'expense.form.notes',
                        route: AppRouteId.expenses,
                        explanationAr:
                            'ملاحظات اختيارية للمصروف ضمن حد النموذج الحالي.',
                        explanationEn:
                            'Optional expense notes within the current form limit.',
                        child: TextFormField(
                          key: const ValueKey('expense-form-notes'),
                          controller: _notes,
                          maxLines: 3,
                          maxLength: 1000,
                          decoration: InputDecoration(
                            labelText: L10n.tr(context, 'notes480656'),
                            alignLabelWithHint: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.pop(context, false),
                      child: Text(L10n.tr(context, 'cancel')),
                    ),
                    const SizedBox(width: 8),
                    GuideTarget(
                      id: 'expense.form.save',
                      route: AppRouteId.expenses,
                      explanationAr:
                          'يتحقق من الحقول ثم يحفظ باستخدام خدمة المصروفات الحالية؛ لا يكتمل الإرشاد إلا بعد عودة نجاح الحفظ.',
                      explanationEn:
                          'Validates and saves through the existing expense service; the guide completes only after that save succeeds.',
                      child: FilledButton.icon(
                        key: const ValueKey('expense-form-save'),
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(L10n.tr(context, 'save56ee6e')),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        GuidedCoachmarkOverlay(
          session: AssistantWorkflowRuntime.session,
          currentRoute: AppRouteId.expenses,
          onNavigate: (_) {},
        ),
      ],
    ),
  );
}

class _VoidExpenseDialog extends StatefulWidget {
  const _VoidExpenseDialog({required this.description});
  final String description;
  @override
  State<_VoidExpenseDialog> createState() => _VoidExpenseDialogState();
}

class _VoidExpenseDialogState extends State<_VoidExpenseDialog> {
  final _reason = TextEditingController();
  bool _invalid = false;
  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(L10n.tr(context, 'expenseVoidAction')),
    content: SizedBox(
      width: 440,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${L10n.tr(context, 'expenseVoidConfirm')}\n${widget.description}',
          ),
          const SizedBox(height: 12),
          GuideTarget(
            id: 'expense.void.reason',
            route: AppRouteId.expenses,
            explanationAr:
                'اكتب سببًا مطلوبًا لا يتجاوز 240 حرفًا لتوثيق إلغاء المصروف.',
            explanationEn:
                'Enter a required reason of at most 240 characters for the void audit record.',
            child: TextField(
              key: const ValueKey('expense-void-reason'),
              controller: _reason,
              maxLength: 240,
              maxLines: 2,
              onChanged: (value) {
                final reason = value.trim();
                if (reason.isNotEmpty && reason.length <= 240) {
                  AssistantWorkflowRuntime.session.completeEvent(
                    'expense.void.reason.valid',
                  );
                }
                if (_invalid && _reason.text.trim().isNotEmpty) {
                  setState(() => _invalid = false);
                }
              },
              decoration: InputDecoration(
                labelText: L10n.tr(context, 'expenseVoidReason'),
                hintText: L10n.tr(context, 'expenseVoidReasonHint'),
                errorText: _invalid
                    ? L10n.tr(context, 'expenseInvalidVoidReason')
                    : null,
              ),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(L10n.tr(context, 'cancel')),
      ),
      GuideTarget(
        id: 'expense.void.confirm',
        route: AppRouteId.expenses,
        explanationAr:
            'يتحقق من السبب ثم يطلب من خدمة المصروفات إلغاء السجل مع الاحتفاظ بأثر التدقيق.',
        explanationEn:
            'Validates the reason and asks the expense service to void the entry while retaining its audit trail.',
        child: FilledButton(
          key: const ValueKey('expense-void-confirm'),
          onPressed: () {
            if (_reason.text.trim().isEmpty) {
              setState(() => _invalid = true);
              return;
            }
            Navigator.pop(context, _reason.text.trim());
          },
          child: Text(L10n.tr(context, 'expenseVoidAction')),
        ),
      ),
    ],
  );
}

class _ExpenseTotals extends StatelessWidget {
  const _ExpenseTotals({required this.page});
  final ExpensePage page;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 8,
    children: [
      _TotalChip(
        label: L10n.tr(context, 'expenseCount'),
        value: TopGymDisplayFormat.number(page.count),
        icon: Icons.receipt_long_outlined,
      ),
      _TotalChip(
        label: L10n.tr(context, 'expensesTotal'),
        value: _formatMoney(page.totalMinor),
        icon: Icons.payments_outlined,
      ),
      _TotalChip(
        label: L10n.tr(context, 'cashbaaa80'),
        value: _formatMoney(page.cashMinor),
        icon: Icons.money,
      ),
      _TotalChip(
        label: L10n.tr(context, 'transfer0326e4'),
        value: _formatMoney(page.transferMinor),
        icon: Icons.account_balance_outlined,
      ),
    ],
  );
}

class _TotalChip extends StatelessWidget {
  const _TotalChip({
    required this.label,
    required this.value,
    required this.icon,
  });
  final String label, value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Text('$label: ', style: Theme.of(context).textTheme.labelMedium),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    ),
  );
}

class _ExpenseStatus extends StatelessWidget {
  const _ExpenseStatus({required this.voided});
  final bool voided;
  @override
  Widget build(BuildContext context) {
    final color = voided
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.tertiary;
    return Chip(
      visualDensity: VisualDensity.compact,
      label: Text(
        L10n.tr(context, voided ? 'expenseVoidedStatus' : 'active41b054'),
      ),
      side: BorderSide(color: color.withValues(alpha: .25)),
      backgroundColor: color.withValues(alpha: .1),
      labelStyle: TextStyle(color: color),
    );
  }
}

class _MessagePanel extends StatelessWidget {
  const _MessagePanel({required this.icon, required this.message, this.action});
  final IconData icon;
  final String message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 42,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(height: 10),
        Text(message),
        ?action,
      ],
    ),
  );
}

class _Pagination extends StatelessWidget {
  const _Pagination({
    required this.page,
    required this.pageSize,
    required this.count,
    required this.onPage,
  });
  final int page, pageSize, count;
  final ValueChanged<int> onPage;
  @override
  Widget build(BuildContext context) {
    final pages = (count / pageSize).ceil();
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: L10n.tr(context, 'previousPage'),
          onPressed: page > 0 ? () => onPage(page - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Text(
          '${TopGymDisplayFormat.number(page + 1)} / ${TopGymDisplayFormat.number(pages == 0 ? 1 : pages)}  ·  ${TopGymDisplayFormat.number(count)}',
        ),
        IconButton(
          tooltip: L10n.tr(context, 'nextPage'),
          onPressed: page + 1 < pages ? () => onPage(page + 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 135,
          child: Text(label, style: Theme.of(context).textTheme.labelMedium),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );
}

String _formatMoney(int minor) => TopGymDisplayFormat.moneyMinor(minor);

String _expenseError(BuildContext context, Object error) =>
    error is ExpenseFailure
    ? L10n.tr(context, error.key)
    : L10n.of(context).error(error);

int? _parseMoney(String input) {
  final parsed = TopGymDisplayFormat.parseMoneyMinor(input);
  if (parsed == null || parsed <= 0 || parsed > 9000000000000000) {
    return null;
  }
  return parsed;
}
