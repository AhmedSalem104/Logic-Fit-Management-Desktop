import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../app/navigation/app_route_registry.dart';
import '../../../app/navigation/guided_workflow_engine.dart';
import '../../../app/theme/top_gym_motion.dart';
import '../../../app/widgets/top_gym_text_form_field.dart';
import '../../../app/widgets/top_gym_notification.dart';
import '../../../app/widgets/member_form_components.dart';
import '../../../domain/phone_validation_service.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../../reports/domain/gym_report.dart';
import '../data/sessions_repository.dart';
import 'session_components.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';

String sessionError(BuildContext context, Object error) =>
    error is SessionFailure
    ? L10n.tr(context, error.key)
    : L10n.of(context).error(error);
int? sessionMinor(String input) => TopGymDisplayFormat.parseMoneyMinor(input);

Future<bool?> showQuickSession(
  BuildContext context,
  SessionsRepository repository,
) => showTopGymDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (_) => QuickSessionDialog(repository: repository),
);

class QuickSessionDialog extends StatefulWidget {
  const QuickSessionDialog({super.key, required this.repository});
  final SessionsRepository repository;
  @override
  State<QuickSessionDialog> createState() => _QuickSessionState();
}

class _QuickSessionState extends State<QuickSessionDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _phone = TextEditingController(),
      _amount = TextEditingController(),
      _notes = TextEditingController();
  final _operation = const Uuid().v4();
  late Future<List<Map<String, Object?>>> _future;
  List<Map<String, Object?>> _prices = [];
  String? _selected, _shortfall;
  String _method = 'cash';
  bool _whatsapp = false, _visit = true, _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = widget.repository.prices().then((rows) {
      _prices = rows
          .where(
            (p) =>
                p['price_id'] != null &&
                p['is_active'] == 1 &&
                p['plan_active'] == 1,
          )
          .toList();
      final defaults = _prices.where((p) => p['is_default'] == 1);
      if (defaults.isNotEmpty) _select(defaults.first['price_id'] as String);
      if (mounted) setState(() {});
      return _prices;
    });
  }

  Map<String, Object?>? get _price =>
      _prices.where((p) => p['price_id'] == _selected).firstOrNull;
  void _select(String id) {
    _selected = id;
    _amount.text = TopGymDisplayFormat.editableMoneyMinor(
      _price!['price_minor'] as int,
    );
    _shortfall = null;
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _amount, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate() || _price == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.register(
        operationId: _operation,
        priceId: _selected!,
        expectedPriceMinor: _price!['price_minor'] as int,
        collectedMinor: sessionMinor(_amount.text)!,
        method: _method,
        receiptConfirmed: true,
        name: _name.text,
        phone: _phone.text,
        whatsapp: _whatsapp,
        notes: _notes.text,
        shortfallReason: _shortfall,
        actualVisit: _visit,
      );
      AssistantWorkflowRuntime.session.completeEvent(
        'session.registration.saved',
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = sessionError(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String k) => L10n.tr(context, k);
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620, maxHeight: 740),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.confirmation_number_outlined,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        t('sessionQuick'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: t('closePreview03f658'),
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: FutureBuilder(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(sessionError(context, snapshot.error!)),
                            TextButton(
                              onPressed: () => setState(_load),
                              child: Text(t('retry2e47b5')),
                            ),
                          ],
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(32),
                        child: CircularProgressIndicator(),
                      );
                    }
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _form,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              t('sessionOptional'),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              t('sessionCollectionSection'),
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 12),
                            if (_prices.isEmpty)
                              Text(t('sessionNoPrice'))
                            else
                              GuideTarget(
                                id: 'session.form.price',
                                route: AppRouteId.sessions,
                                explanationEn:
                                    'Selects an active configured session price. The collected amount and any shortfall reason are validated separately.',
                                explanationAr:
                                    '\u064a\u062d\u062f\u062f \u0633\u0639\u0631\u064b\u0627 \u0641\u0639\u0651\u0627\u0644\u064b\u0627 \u0644\u0644\u062d\u0635\u0629. \u064a\u062a\u0645 \u0627\u0644\u062a\u062d\u0642\u0642 \u0645\u0646 \u0627\u0644\u0645\u0628\u0644\u063a \u0627\u0644\u0645\u062d\u0635\u0651\u0644 \u0648\u0633\u0628\u0628 \u0646\u0642\u0635 \u0627\u0644\u062a\u062d\u0635\u064a\u0644 \u0643\u0644\u0651 \u0645\u0646\u0647\u0645\u0627 \u0628\u0634\u0643\u0644 \u0645\u0646\u0641\u0635\u0644.',
                                child: DropdownButtonFormField<String>(
                                  key: const ValueKey('session-package'),
                                  initialValue: _selected,
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                    labelText: t('sessionPackage'),
                                  ),
                                  items: [
                                    for (final p in _prices)
                                      DropdownMenuItem(
                                        value: p['price_id'] as String,
                                        child: Text(
                                          '${p['plan_name']}',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: _busy
                                      ? null
                                      : (v) => setState(() => _select(v!)),
                                  validator: (v) =>
                                      v == null ? t('sessionNoPrice') : null,
                                ),
                              ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: colors.primaryContainer.withValues(
                                  alpha: .4,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Expanded(child: Text(t('sessionPrice'))),
                                  Text(
                                    _price == null
                                        ? '—'
                                        : GymReport.money(
                                            _price!['price_minor'] as int,
                                          ),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleLarge,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            GuideTarget(
                              id: 'session.form.amount',
                              route: AppRouteId.sessions,
                              explanationAr:
                                  'المبلغ المحصل يجب أن يكون من صفر حتى سعر الحصة النشط. إذا كان أقل، يلزم تحديد سبب النقص.',
                              explanationEn:
                                  'The collected amount must be between zero and the active session price. A lower amount requires a shortfall reason.',
                              child: TopGymTextFormField(
                                fieldKey: const ValueKey('session-amount'),
                                label: t('sessionCollected'),
                                controller: _amount,
                                currencyAmount: true,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                enabled: !_busy,
                                onChanged: (value) {
                                  setState(() {});
                                  final collected = sessionMinor(value);
                                  final price = _price?['price_minor'] as int?;
                                  if (collected != null &&
                                      price != null &&
                                      collected >= 0 &&
                                      collected <= price) {
                                    AssistantWorkflowRuntime.session
                                        .completeEvent(
                                          'session.registration.amount.valid',
                                        );
                                  }
                                },
                                validator: (v) {
                                  final n = sessionMinor(v ?? '');
                                  return n == null ||
                                          n < 0 ||
                                          n >
                                              ((_price?['price_minor']
                                                      as int?) ??
                                                  0)
                                      ? t('sessionInvalidCollection')
                                      : null;
                                },
                              ),
                            ),
                            const SizedBox(height: 12),
                            if ((sessionMinor(_amount.text) ?? 0) > 0)
                              GuideTarget(
                                id: 'session.form.method',
                                route: AppRouteId.sessions,
                                explanationAr:
                                    'اختر النقدي أو التحويل عند تسجيل مبلغ محصل أكبر من صفر.',
                                explanationEn:
                                    'Choose cash or transfer when recording a collected amount above zero.',
                                child: DropdownButtonFormField<String>(
                                  initialValue: _method,
                                  decoration: InputDecoration(
                                    labelText: t('method30bc75'),
                                  ),
                                  items: [
                                    DropdownMenuItem(
                                      value: 'cash',
                                      child: Text(t('cashbaaa80')),
                                    ),
                                    DropdownMenuItem(
                                      value: 'transfer',
                                      child: Text(t('transfer0326e4')),
                                    ),
                                  ],
                                  onChanged: _busy
                                      ? null
                                      : (v) => setState(() => _method = v!),
                                ),
                              ),
                            if (_price != null &&
                                (sessionMinor(_amount.text) ?? 0) <
                                    (_price!['price_minor'] as int)) ...[
                              const SizedBox(height: 12),
                              GuideTarget(
                                id: 'session.form.shortfall',
                                route: AppRouteId.sessions,
                                explanationAr:
                                    'إذا كان المحصل أقل من السعر، يلزم اختيار سبب النقص المتاح. لا يُنشأ دين تلقائيًا.',
                                explanationEn:
                                    'When collection is below the session price, select an available shortfall reason. No debt is created automatically.',
                                child: DropdownButtonFormField<String>(
                                  initialValue: _shortfall,
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                    labelText: t('sessionShortfall'),
                                  ),
                                  items: [
                                    DropdownMenuItem(
                                      value: 'complimentary',
                                      child: Text(t('sessionComplimentary')),
                                    ),
                                    DropdownMenuItem(
                                      value: 'uncollected',
                                      child: Text(t('sessionUncollected')),
                                    ),
                                  ],
                                  onChanged: _busy
                                      ? null
                                      : (v) => setState(() => _shortfall = v),
                                  validator: (v) => v == null
                                      ? t('sessionShortfallRequired')
                                      : null,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  t('sessionNoDebt'),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            const Divider(height: 1),
                            const SizedBox(height: 16),
                            Text(
                              t('sessionVisitorSection'),
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 12),
                            GuideTarget(
                              id: 'session.form.visitor',
                              route: AppRouteId.sessions,
                              explanationAr:
                                  'بيانات الاسم والهاتف اختيارية. إذا أُدخل الهاتف فيتحقق النموذج من صحته قبل الحفظ.',
                              explanationEn:
                                  'Visitor name and phone are optional. If a phone is entered, the form validates it before saving.',
                              child: memberFormResponsiveRow(context, [
                                TopGymTextFormField(
                                  fieldKey: const ValueKey('session-name'),
                                  label: t('sessionName'),
                                  controller: _name,
                                  enabled: !_busy,
                                ),
                                TopGymTextFormField(
                                  fieldKey: const ValueKey('session-phone'),
                                  label: t('sessionPhone'),
                                  controller: _phone,
                                  enabled: !_busy,
                                  keyboardType: TextInputType.phone,
                                  onChanged: (_) => setState(() {}),
                                  validator: (v) =>
                                      v == null || v.trim().isEmpty
                                      ? null
                                      : PhoneValidationService.validate(v),
                                ),
                              ], breakpoint: 480),
                            ),
                            if (_phone.text.trim().isNotEmpty)
                              GuideTarget(
                                id: 'session.form.whatsapp',
                                route: AppRouteId.sessions,
                                explanationAr:
                                    'يربط اختيار واتساب بالهاتف الذي أدخلته لهذا الزائر.',
                                explanationEn:
                                    'Marks whether the provided visitor phone number is available on WhatsApp.',
                                child: CheckboxListTile(
                                  key: const ValueKey('session-whatsapp'),
                                  contentPadding: EdgeInsets.zero,
                                  value: _whatsapp,
                                  onChanged: _busy
                                      ? null
                                      : (v) => setState(() => _whatsapp = v!),
                                  title: Text(t('sessionWhatsapp')),
                                ),
                              ),
                            const SizedBox(height: 12),
                            GuideTarget(
                              id: 'session.form.notes',
                              route: AppRouteId.sessions,
                              explanationAr:
                                  'ملاحظات اختيارية للحصة ضمن حد النموذج الحالي.',
                              explanationEn:
                                  'Optional notes for this session within the current form limits.',
                              child: TopGymTextFormField(
                                fieldKey: const ValueKey('session-notes'),
                                label: t('notes480656'),
                                controller: _notes,
                                enabled: !_busy,
                                maxLines: 2,
                              ),
                            ),
                            GuideTarget(
                              id: 'session.form.visit',
                              route: AppRouteId.sessions,
                              explanationAr:
                                  'يحدد صراحة ما إذا كان تسجيل الحصة يسجل معها زيارة فعلية للنادي.',
                              explanationEn:
                                  'Explicitly determines whether this session also records an actual gym visit.',
                              child: CheckboxListTile(
                                key: const ValueKey('session-actual-visit'),
                                contentPadding: EdgeInsets.zero,
                                value: _visit,
                                onChanged: _busy
                                    ? null
                                    : (v) => setState(() => _visit = v!),
                                title: Text(t('sessionActualVisit')),
                              ),
                            ),
                            if (_error != null)
                              Text(
                                _error!,
                                style: TextStyle(color: colors.error),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      child: Text(t('cancele776b0')),
                    ),
                    GuideTarget(
                      id: 'session.form.save',
                      route: AppRouteId.sessions,
                      explanationEn:
                          'Validates and records the session through the existing repository, including its receipt, collection and visit options. The guide completes only after that operation succeeds.',
                      explanationAr:
                          '\u064a\u062a\u062d\u0642\u0642 \u0645\u0646 \u0627\u0644\u0646\u0645\u0648\u0630\u062c \u062b\u0645 \u064a\u0633\u062c\u0651\u0644 \u0627\u0644\u062d\u0635\u0629 \u0628\u0627\u0644\u0645\u0633\u062a\u0648\u062f\u0639 \u0627\u0644\u0645\u0639\u062a\u0645\u062f\u060c \u0628\u0645\u0627 \u064a\u0634\u0645\u0644 \u0627\u0644\u0625\u064a\u0635\u0627\u0644 \u0648\u0627\u0644\u062a\u062d\u0635\u064a\u0644 \u0648\u062e\u064a\u0627\u0631\u0627\u062a \u0627\u0644\u0632\u064a\u0627\u0631\u0629. \u0644\u0627 \u064a\u0643\u062a\u0645\u0644 \u0627\u0644\u0625\u0631\u0634\u0627\u062f \u0625\u0644\u0627 \u0628\u0639\u062f \u0646\u062c\u0627\u062d \u0627\u0644\u062d\u0641\u0638.',
                      child: FilledButton.icon(
                        key: const ValueKey('session-submit'),
                        onPressed: _busy || _price == null ? null : _save,
                        icon: _busy
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.check_circle_outline),
                        label: Text(
                          t(
                            (sessionMinor(_amount.text) ?? 0) > 0
                                ? 'sessionConfirm'
                                : 'sessionConfirmZero',
                          ),
                        ),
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

Future<bool?> showSessionPriceDialog(
  BuildContext context,
  SessionsRepository repository,
  Map<String, Object?> row,
) => showTopGymDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _PriceDialog(repository: repository, row: row),
);

class _PriceDialog extends StatefulWidget {
  const _PriceDialog({required this.repository, required this.row});
  final SessionsRepository repository;
  final Map<String, Object?> row;
  @override
  State<_PriceDialog> createState() => _PriceState();
}

class _PriceState extends State<_PriceDialog> {
  late final _amount = TextEditingController(
    text: widget.row['price_minor'] == null
        ? ''
        : TopGymDisplayFormat.editableMoneyMinor(
            widget.row['price_minor'] as int,
          ),
  );
  late bool _active = widget.row['is_active'] != 0,
      _default = widget.row['is_default'] == 1;
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String k) => L10n.tr(context, k);
    return PopScope(
      canPop: !_busy,
      child: Stack(
        children: [
          AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.sell_outlined),
                const SizedBox(width: 12),
                Expanded(child: Text('${widget.row['plan_name']}')),
                GuideTarget(
                  id: 'sessions.price.close',
                  route: AppRouteId.sessions,
                  explanationAr: 'يغلق نافذة تعديل السعر دون حفظ التغييرات.',
                  explanationEn:
                      'Closes the price editor without saving changes.',
                  child: IconButton(
                    tooltip: t('closePreview03f658'),
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      t('sessionPriceNote'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    GuideTarget(
                      id: 'sessions.price.amount',
                      route: AppRouteId.sessions,
                      explanationAr:
                          'سعر الحصة بالجنيه. يجب أن يكون مبلغًا غير سالب وضمن الحد الذي تقبله خدمة الحصص.',
                      explanationEn:
                          'Session price in EGP. The repository accepts a non-negative amount up to its configured maximum.',
                      child: TopGymTextFormField(
                        fieldKey: const Key('sessions-price-amount'),
                        label: t('sessionPrice'),
                        controller: _amount,
                        currencyAmount: true,
                        autofocus: true,
                        enabled: !_busy,
                        onChanged: (value) {
                          final amount = sessionMinor(value);
                          if (amount != null &&
                              amount >= 0 &&
                              amount <= 100000000) {
                            final workflow =
                                AssistantWorkflowRuntime.session.workflow;
                            if (workflow != null) {
                              AssistantWorkflowRuntime.session.completeEvent(
                                GuidedWorkflowRegistry.fieldEvent(
                                  workflow.id,
                                  'amount',
                                ),
                              );
                            }
                          }
                        },
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    GuideTarget(
                      id: 'sessions.price.active',
                      route: AppRouteId.sessions,
                      explanationAr:
                          'يحدد ما إذا كان يمكن اختيار هذا السعر. يجب أن يظل السعر الافتراضي نشطًا.',
                      explanationEn:
                          'Controls whether this session price can be selected. A default price must remain active.',
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(t('active939bb4')),
                        value: _active,
                        onChanged: _busy
                            ? null
                            : (v) => setState(() {
                                _active = v;
                                if (!v) _default = false;
                              }),
                      ),
                    ),
                    GuideTarget(
                      id: 'sessions.price.default',
                      route: AppRouteId.sessions,
                      explanationAr:
                          'يجعل هذا السعر الافتراضي النشط للفرع؛ تحدّث الخدمة سجل الأسعار الافتراضية.',
                      explanationEn:
                          'Marks this as the default active session price for the branch; the repository updates default history consistently.',
                      child: CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(t('sessionDefault')),
                        value: _default,
                        onChanged: _busy || !_active
                            ? null
                            : (v) => setState(() => _default = v!),
                      ),
                    ),
                    if (_error != null)
                      GuideTarget(
                        id: 'sessions.price.error',
                        route: AppRouteId.sessions,
                        explanationAr:
                            'رسالة التحقق أو فشل الحفظ من خدمة الحصص. اقرأها وصحح الحقل أو الشرط الموضح قبل إعادة المحاولة.',
                        explanationEn:
                            'Validation or save failure returned by the sessions service. Follow its message before retrying.',
                        child: Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              GuideTarget(
                id: 'sessions.price.cancel',
                route: AppRouteId.sessions,
                explanationAr: 'يلغي تعديل السعر ويغلق النافذة دون حفظ.',
                explanationEn:
                    'Cancels price editing and closes without saving.',
                child: TextButton(
                  onPressed: _busy ? null : () => Navigator.pop(context),
                  child: Text(t('cancele776b0')),
                ),
              ),
              GuideTarget(
                id: 'sessions.price.save',
                route: AppRouteId.sessions,
                explanationAr:
                    'يحفظ السعر عبر خدمة الحصص بعد التحقق من المبلغ والحالة والسعر الافتراضي؛ لا يُعلن النجاح قبل تأكيد الحفظ.',
                explanationEn:
                    'Saves through SessionsRepository, which validates the price/default rules and records the price history.',
                child: FilledButton(
                  key: const ValueKey('sessions-price-save'),
                  onPressed: _busy
                      ? null
                      : () async {
                          setState(() {
                            _busy = true;
                            _error = null;
                          });
                          try {
                            final amount = sessionMinor(_amount.text);
                            if (amount == null) {
                              throw const SessionFailure('sessionInvalidPrice');
                            }
                            await widget.repository.savePrice(
                              planId: widget.row['plan_id'] as String,
                              priceMinor: amount,
                              active: _active,
                              makeDefault: _default,
                            );
                            if (context.mounted) Navigator.pop(context, true);
                          } catch (e) {
                            if (mounted) {
                              setState(() => _error = sessionError(context, e));
                            }
                          } finally {
                            if (mounted) setState(() => _busy = false);
                          }
                        },
                  child: Text(t('save56ee6e')),
                ),
              ),
            ],
          ),
          GuidedCoachmarkOverlay(
            session: AssistantWorkflowRuntime.session,
            currentRoute: AppRouteId.sessions,
            onNavigate: (_) {},
          ),
        ],
      ),
    );
  }
}

class _CancelSessionDialog extends StatefulWidget {
  const _CancelSessionDialog({required this.repository, required this.id});
  final SessionsRepository repository;
  final String id;
  @override
  State<_CancelSessionDialog> createState() => _CancelSessionState();
}

class _CancelSessionState extends State<_CancelSessionDialog> {
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.cancel(widget.id, _reason.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = sessionError(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.warning_amber_rounded),
          const SizedBox(width: 12),
          Expanded(child: Text(L10n.tr(context, 'sessionCancel'))),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SessionPanel(
                child: Text(L10n.tr(context, 'sessionCancelConfirm')),
              ),
              const SizedBox(height: 12),
              TopGymTextFormField(
                label: L10n.tr(context, 'reasona2e93d'),
                controller: _reason,
                enabled: !_busy,
                maxLines: 3,
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(L10n.tr(context, 'cancele776b0')),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(L10n.tr(context, 'sessionCancel')),
        ),
      ],
    ),
  );
}

Future<void> showSessionDetails(
  BuildContext context, {
  required SessionsRepository repository,
  required GymReport report,
  required GymReportRow row,
  required bool canManage,
  bool fromReports = false,
  required VoidCallback onChanged,
}) async {
  late final Map<String, Object?> details;
  try {
    details = fromReports
        ? await repository.reportDetails(row.id)
        : await repository.details(row.id);
  } catch (error) {
    if (context.mounted) {
      TopGymNotification.show(
        context,
        sessionError(context, error),
        type: TopGymNotificationType.error,
      );
    }
    return;
  }

  if (!context.mounted) return;
  await showTopGymDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Row(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(L10n.tr(context, 'sessionDetails'))),
          IconButton(
            tooltip: L10n.tr(context, 'closePreview03f658'),
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      content: SizedBox(
        width: 700,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 480 ? 2 : 1;
                  final values = report.localizedCells(row, L10n.of(context));
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (var i = 0; i < values.length; i++)
                        SizedBox(
                          width:
                              (constraints.maxWidth - 12 * (columns - 1)) /
                              columns,
                          child: SessionPanel(
                            highlight: i == 5,
                            child: SessionValue(
                              label: report.filter.kind.columns[i],
                              value: values[i],
                              emphasize: i >= 4 && i <= 7,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              SessionValue(
                label: L10n.tr(context, 'notes480656'),
                value: '${details['notes'] ?? '—'}',
              ),
              const SizedBox(height: 16),
              Text(
                L10n.tr(context, 'sessionNoDebt'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(L10n.tr(context, 'closePreview03f658')),
        ),
        if (canManage && details['cancelled_at'] == null)
          TextButton(
            onPressed: () async {
              final confirmed = await showTopGymDialog<bool>(
                context: context,
                barrierDismissible: false,
                builder: (_) =>
                    _CancelSessionDialog(repository: repository, id: row.id),
              );
              if (confirmed == true && context.mounted) {
                Navigator.pop(context);
                onChanged();
                TopGymNotification.show(
                  context,
                  L10n.tr(context, 'sessionCancelDone'),
                );
              }
            },
            child: Text(L10n.tr(context, 'sessionCancel')),
          ),
      ],
    ),
  );
}
