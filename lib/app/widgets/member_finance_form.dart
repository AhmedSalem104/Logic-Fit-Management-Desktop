import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:flutter/material.dart';
import '../../data/local/app_database.dart';
import '../../domain/business_clock.dart';
import '../../domain/money_rules.dart';
import '../../design_system/formatters/top_gym_display_format.dart';
import '../navigation/app_route_registry.dart';
import '../navigation/guided_workflow_engine.dart';
import 'member_management_components.dart';
import 'top_gym_text_form_field.dart';

Widget _refundGuideTarget({
  required String id,
  required String explanationAr,
  required String explanationEn,
  required Widget child,
}) => GuideTarget(
  id: id,
  route: AppRouteId.members,
  explanationAr: explanationAr,
  explanationEn: explanationEn,
  child: child,
);

enum MemberFinanceMode { payment, refund, adjustment }

class MemberFinanceForm extends StatefulWidget {
  const MemberFinanceForm({
    required this.mode,
    required this.onSubmit,
    this.maxMinor,
    this.subscriptions = const [],
    super.key,
  });
  final MemberFinanceMode mode;
  final int? maxMinor;
  final List<Subscription> subscriptions;
  final void Function(
    int amount,
    PaymentMethod method,
    DateTime date,
    String reason,
    String? subscriptionId,
    bool waiver,
  )
  onSubmit;
  @override
  State<MemberFinanceForm> createState() => _MemberFinanceFormState();
}

class _MemberFinanceFormState extends State<MemberFinanceForm> {
  final form = GlobalKey<FormState>();
  late final amount = TextEditingController(
    text: widget.mode == MemberFinanceMode.refund
        ? TopGymDisplayFormat.editableMoneyMinor(widget.maxMinor!)
        : '',
  );
  final reason = TextEditingController();
  PaymentMethod method = PaymentMethod.cash;
  DateTime date = BusinessClock().cairoDate(DateTime.now().toUtc());
  late String? subscriptionId = widget.subscriptions.firstOrNull?.id;
  bool waiver = true;
  bool submitted = false;
  int? parse(String value) {
    return TopGymDisplayFormat.parseMoneyMinor(value);
  }

  @override
  void dispose() {
    amount.dispose();
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final adjustment = widget.mode == MemberFinanceMode.adjustment;
    final refund = widget.mode == MemberFinanceMode.refund;
    final title = adjustment
        ? L10n.tr(context, 'documentedFinancialAdjustment41a187')
        : refund
        ? L10n.tr(context, 'refundPaymentae3d48')
        : L10n.tr(context, 'recordPayment6c3708');
    Widget operationTarget({
      String? refundId,
      String? paymentId,
      required String explanationAr,
      required String explanationEn,
      required Widget child,
    }) {
      final id = refund
          ? refundId
          : widget.mode == MemberFinanceMode.payment
          ? paymentId
          : null;
      if (id == null) return child;
      return _refundGuideTarget(
        id: id,
        explanationAr: explanationAr,
        explanationEn: explanationEn,
        child: child,
      );
    }

    return MemberActionDialog(
      title: title,
      icon: adjustment
          ? Icons.account_balance_outlined
          : refund
          ? Icons.currency_exchange
          : Icons.payments_outlined,
      subtitle: adjustment
          ? L10n.tr(context, 'separateWaiversOrChargesWithA98dd39')
          : refund
          ? L10n.tr(context, 'partialOrFullRefundFromThecddf3e')
          : L10n.tr(context, 'enterTheAmountPaymentMethodAnd635d0c'),
      content: Form(
        key: form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.maxMinor != null) ...[
              Text(
                L10n.tr(context, 'maximumAvailableEgp68861e', [
                  TopGymDisplayFormat.moneyMinor(widget.maxMinor!),
                ]),
              ),
              const SizedBox(height: 24),
            ],
            if (adjustment) ...[
              DropdownButtonFormField<String>(
                initialValue: subscriptionId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: L10n.tr(context, 'membership227e28'),
                  prefixIcon: Icon(Icons.card_membership),
                ),
                items: [
                  for (final s in widget.subscriptions)
                    DropdownMenuItem(
                      value: s.id,
                      child: Text(
                        '${s.planNameSnapshot} • ${s.startDate.toIso8601String().substring(0, 10)}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => subscriptionId = v),
                validator: (v) => v == null
                    ? L10n.tr(context, 'selectMembership350dc7')
                    : null,
              ),
              const SizedBox(height: 24),
              DropdownButtonFormField<bool>(
                initialValue: waiver,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: L10n.tr(context, 'adjustmentType82b170'),
                ),
                items: [
                  DropdownMenuItem(
                    value: true,
                    child: Text(
                      L10n.tr(context, 'waiveOutstandingBalance0e46d9'),
                    ),
                  ),
                  DropdownMenuItem(
                    value: false,
                    child: Text(L10n.tr(context, 'addCharge2c32c0')),
                  ),
                ],
                onChanged: (v) => setState(() => waiver = v!),
              ),
              const SizedBox(height: 24),
            ],
            operationTarget(
              refundId: 'member.finance.refund.amount',
              paymentId: 'member.finance.payment.amount',
              explanationAr: refund
                  ? 'مبلغ موجب حتى الحد المتبقي من الدفعة الأصلية؛ القيمة تُتحقق قبل الحفظ.'
                  : 'أدخل مبلغًا موجبًا للتحصيل الفعلي؛ يتحقق النموذج من القيمة قبل التسجيل.',
              explanationEn: refund
                  ? 'Enter a positive amount up to the remaining balance of the original payment; validation runs before saving.'
                  : 'Enter a positive amount actually collected; the form validates it before recording.',
              child: TopGymTextFormField(
                fieldKey: const Key('member-finance-amount'),
                controller: amount,
                currencyAmount: true,
                label: L10n.tr(context, 'amountInEgpdde17b'),
                helperText: L10n.tr(context, 'upToTwoDecimalPlacesea1e31'),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (value) {
                  final parsed = parse(value);
                  if (parsed != null &&
                      parsed > 0 &&
                      (!refund ||
                          widget.maxMinor == null ||
                          parsed <= widget.maxMinor!)) {
                    AssistantWorkflowRuntime.session.completeEvent(
                      GuidedWorkflowRegistry.fieldEvent(
                        refund
                            ? 'member.payment.refund'
                            : 'member.payment.record',
                        'amount',
                      ),
                    );
                  }
                },
                validator: (v) {
                  final n = parse(v ?? '');
                  return n == null || n <= 0
                      ? L10n.tr(context, 'enterAnAmountGreaterThanZero72e216')
                      : widget.maxMinor != null && n > widget.maxMinor!
                      ? L10n.tr(context, 'amountExceedsTheAvailableLimitf776ff')
                      : null;
                },
              ),
            ),
            const SizedBox(height: 24),
            if (!adjustment) ...[
              operationTarget(
                refundId: 'member.finance.refund.method',
                paymentId: 'member.finance.payment.method',
                explanationAr:
                    'اختر طريقة التحصيل الفعلية: نقدًا أو تحويلًا. القيمة المبدئية نقدًا.',
                explanationEn:
                    'Choose the actual collection method, cash or transfer. Cash is the initial default.',
                child: DropdownButtonFormField<PaymentMethod>(
                  key: const ValueKey('member-finance-method'),
                  initialValue: method,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: L10n.tr(context, 'paymentMethod8f5474'),
                    prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: PaymentMethod.cash,
                      child: Text(L10n.tr(context, 'cashbaaa80')),
                    ),
                    DropdownMenuItem(
                      value: PaymentMethod.transfer,
                      child: Text(L10n.tr(context, 'transfer0326e4')),
                    ),
                  ],
                  onChanged: (v) => setState(() => method = v!),
                ),
              ),
              const SizedBox(height: 24),
              operationTarget(
                refundId: 'member.finance.refund.date',
                paymentId: 'member.finance.payment.date',
                explanationAr: refund
                    ? 'تاريخ الاسترداد المستخدم في سجل العملية؛ اختر التاريخ الفعلي وفق سياسة النادي.'
                    : 'تاريخ التحصيل المحفوظ مع الدفعة؛ راجعه وعدله إذا كانت العملية بتاريخ آخر.',
                explanationEn: refund
                    ? 'The date stored with the refund; choose the actual date under the club’s policy.'
                    : 'The date stored with the payment; review and change it if the actual collection happened on another date.',
                child: OutlinedButton.icon(
                  key: const ValueKey('member-finance-date'),
                  icon: const Icon(Icons.calendar_month),
                  label: Text(
                    '${refund ? L10n.tr(context, 'refundDatebae64c') : L10n.tr(context, 'actualCollectionDateb31ffd')}: ${date.toIso8601String().substring(0, 10)}',
                  ),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null && mounted) {
                      setState(() => date = picked);
                    }
                  },
                ),
              ),
            ],
            if (refund || adjustment) ...[
              const SizedBox(height: 24),
              operationTarget(
                refundId: 'member.finance.refund.reason',
                explanationAr:
                    'سبب الاسترداد حقل إلزامي للتوثيق المالي ولا يكتمل الحفظ من دونه.',
                explanationEn:
                    'A refund reason is required for the financial record and must be present before saving.',
                child: TopGymTextFormField(
                  fieldKey: const Key('member-finance-reason'),
                  label: L10n.tr(context, 'reasonAndDocumentationa78693'),
                  controller: reason,
                  minLines: 2,
                  maxLines: 4,
                  onChanged: (value) {
                    if (refund && value.trim().isNotEmpty) {
                      AssistantWorkflowRuntime.session.completeEvent(
                        GuidedWorkflowRegistry.fieldEvent(
                          'member.payment.refund',
                          'reason',
                        ),
                      );
                    }
                  },
                  validator: (v) => v == null || v.trim().isEmpty
                      ? L10n.tr(context, 'enterAReasonc40f5d')
                      : null,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(L10n.tr(context, 'cancele776b0')),
        ),
        operationTarget(
          refundId: 'member.finance.refund.submit',
          paymentId: 'member.finance.payment.submit',
          explanationAr: refund
              ? 'يعتمد الاسترداد بعد التحقق من المبلغ والسبب. يُسجل الإرشاد النجاح فقط من نتيجة المستودع.'
              : 'يسجل الدفعة بعد التحقق من المبلغ والطريقة والتاريخ؛ يُعتمد النجاح من نتيجة المستودع.',
          explanationEn: refund
              ? 'Submits the refund after amount and reason validation. The guide reports success only from the repository result.'
              : 'Records the payment after amount, method and date validation; success comes only from the repository result.',
          child: FilledButton.icon(
            key: const Key('member-finance-submit'),
            icon: const Icon(Icons.check),
            label: Text(
              adjustment
                  ? L10n.tr(context, 'saveAdjustment51dc11')
                  : refund
                  ? L10n.tr(context, 'confirmRefund818346')
                  : L10n.tr(context, 'register52e5ae'),
            ),
            onPressed: submitted
                ? null
                : () {
                    if (!form.currentState!.validate()) return;
                    setState(() => submitted = true);
                    widget.onSubmit(
                      parse(amount.text)!,
                      method,
                      date,
                      reason.text.trim(),
                      subscriptionId,
                      waiver,
                    );
                  },
          ),
        ),
      ],
    );
  }
}
