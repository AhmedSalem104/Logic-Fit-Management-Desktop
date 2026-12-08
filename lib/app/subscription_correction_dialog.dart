import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:flutter/material.dart';
import '../data/local/app_database.dart';
import '../data/repositories/gym_repository.dart';
import '../domain/calendar_rules.dart';
import '../domain/money_rules.dart';
import 'widgets/member_form_components.dart';
import 'widgets/member_management_components.dart';
import 'widgets/top_gym_text_form_field.dart';
import '../design_system/formatters/top_gym_display_format.dart';

class SubscriptionCorrectionDialog extends StatefulWidget {
  const SubscriptionCorrectionDialog({
    required this.repository,
    required this.actorId,
    required this.subscription,
    super.key,
  });
  final GymRepository repository;
  final String actorId;
  final Subscription subscription;
  @override
  State<SubscriptionCorrectionDialog> createState() =>
      _SubscriptionCorrectionDialogState();
}

class _SubscriptionCorrectionDialogState
    extends State<SubscriptionCorrectionDialog> {
  final form = GlobalKey<FormState>();
  late final base = TextEditingController(
    text: TopGymDisplayFormat.editableMoneyMinor(
      widget.subscription.originalPriceMinor,
    ),
  );
  late final discount = TextEditingController(
    text: widget.subscription.discountType == 'percent'
        ? '${widget.subscription.discountValue}'
        : TopGymDisplayFormat.editableMoneyMinor(
            widget.subscription.discountValue,
          ),
  );
  final reason = TextEditingController();
  late String planId = widget.subscription.planId;
  late String? typeId = widget.subscription.membershipTypeId;
  late DateTime start = widget.subscription.startDate;
  late DiscountType? discountType = switch (widget.subscription.discountType) {
    'amount' => DiscountType.amount,
    'percent' => DiscountType.percent,
    _ => null,
  };
  late final load = _load();
  List<MembershipPlan> plans = [];
  List<MembershipType> types = [];
  bool busy = false;
  String? error;
  Future<void> _load() async {
    plans = await widget.repository.listPackages(
      includeArchived: true,
      includeInactive: true,
    );
    types = await widget.repository.listMembershipTypes(
      includeArchived: true,
      includeInactive: true,
    );
  }

  int? minor(String value) {
    final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(value.trim());
    return match == null
        ? null
        : int.parse(match[1]!) * 100 +
              int.parse((match[2] ?? '').padRight(2, '0'));
  }

  int? get finalPrice {
    try {
      return discountedPrice(
        listPriceMinor: minor(base.text) ?? -1,
        type: discountType,
        discountValue: discountType == null
            ? 0
            : discountType == DiscountType.percent
            ? int.tryParse(discount.text) ?? -1
            : minor(discount.text) ?? -1,
      );
    } on ArgumentError {
      return null;
    }
  }

  @override
  void dispose() {
    base.dispose();
    discount.dispose();
    reason.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.repository.correctSubscription(
        subscriptionId: widget.subscription.id,
        actor: widget.actorId,
        expectedVersion: widget.subscription.rowVersion,
        planId: planId,
        membershipTypeId: typeId!,
        startDate: start,
        originalPriceMinor: minor(base.text)!,
        discountType: discountType,
        discountValue: discountType == null
            ? 0
            : discountType == DiscountType.percent
            ? int.parse(discount.text)
            : minor(discount.text)!,
        reason: reason.text,
      );
      if (mounted) {
        setState(() => busy = false);
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.toString().replaceFirst(
            RegExp(r'^(Bad state: |Invalid argument\(s\): )'),
            '',
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => MemberActionDialog(
    title: L10n.tr(context, 'correctMembershipDetails84208e'),
    subtitle: L10n.tr(
      context,
      'auditedCorrectionToThisMembershipPayments08f8c3',
    ),
    width: 760,
    busy: busy,
    icon: Icons.edit_calendar_outlined,
    content: FutureBuilder<void>(
      future: load,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text(
            L10n.tr(context, 'couldNotLoadPackagesAndDurationscb9b28'),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final type = types.where((t) => t.id == typeId).firstOrNull;
        final end = membershipEndDateInclusive(
          start,
          typeId == widget.subscription.membershipTypeId
              ? widget.subscription.durationUnitSnapshot
              : type?.durationUnit ?? 'months',
          typeId == widget.subscription.membershipTypeId
              ? widget.subscription.durationValueSnapshot
              : type?.durationValue ?? 1,
        );
        return Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (error != null) ...[
                Text(
                  error!,
                  key: const Key('subscription-correction-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(height: 20),
              ],
              memberFormResponsiveRow(context, [
                DropdownButtonFormField<String>(
                  key: const Key('correction-plan'),
                  initialValue: planId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: L10n.tr(context, 'packagebcbc89'),
                  ),
                  items: [
                    for (final p in plans.where(
                      (p) =>
                          p.id == planId ||
                          (p.isActive && p.archivedAt == null),
                    ))
                      DropdownMenuItem(
                        value: p.id,
                        child: Text(
                          p.id == widget.subscription.planId
                              ? widget.subscription.planNameSnapshot
                              : p.nameAr,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: busy ? null : (v) => setState(() => planId = v!),
                ),
                DropdownButtonFormField<String>(
                  key: const Key('correction-type'),
                  initialValue: typeId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: L10n.tr(context, 'membershipTypeba6625'),
                  ),
                  items: [
                    for (final t in types.where(
                      (t) =>
                          t.id == typeId ||
                          (t.isActive && t.archivedAt == null),
                    ))
                      DropdownMenuItem(
                        value: t.id,
                        child: Text(
                          t.id == widget.subscription.membershipTypeId
                              ? widget.subscription.membershipTypeNameSnapshot
                              : t.nameAr,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: busy ? null : (v) => setState(() => typeId = v),
                  validator: (v) => v == null
                      ? L10n.tr(context, 'selectMembershipType4f1abd')
                      : null,
                ),
              ]),
              const SizedBox(height: 24),
              memberFormResponsiveRow(context, [
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          final value = await showDatePicker(
                            context: context,
                            initialDate: start,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                          );
                          if (value != null && mounted) {
                            setState(() => start = value);
                          }
                        },
                  icon: const Icon(Icons.calendar_month),
                  label: Text(
                    L10n.tr(context, 'startsb1159f', [
                      start.toIso8601String().substring(0, 10),
                    ]),
                  ),
                ),
                MemberFormValueField(
                  label: L10n.tr(
                    context,
                    'inclusiveEndDateCalculatedFromDurationd5bbbb',
                  ),
                  value: end.toIso8601String().substring(0, 10),
                  icon: Icons.event_available,
                ),
              ]),
              const SizedBox(height: 24),
              TopGymTextFormField(
                fieldKey: const Key('correction-base'),
                label: L10n.tr(context, 'savedOriginalPriceEgpdbbe54'),
                controller: base,
                currencyAmount: true,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                validator: (v) => minor(v ?? '') == null
                    ? L10n.tr(context, 'enterANonNegativeAmountWithb7d087')
                    : null,
              ),
              const SizedBox(height: 24),
              memberFormResponsiveRow(context, [
                DropdownButtonFormField<DiscountType>(
                  initialValue: discountType,
                  decoration: InputDecoration(
                    labelText: L10n.tr(context, 'discountType4941cb'),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(L10n.tr(context, 'noDiscount575b30')),
                    ),
                    DropdownMenuItem(
                      value: DiscountType.amount,
                      child: Text(L10n.tr(context, 'fixedAmount98046a')),
                    ),
                    DropdownMenuItem(
                      value: DiscountType.percent,
                      child: Text(L10n.tr(context, 'percentage90227f')),
                    ),
                  ],
                  onChanged: busy
                      ? null
                      : (v) => setState(() {
                          discountType = v;
                          discount.text = '0';
                        }),
                ),
                TopGymTextFormField(
                  fieldKey: const Key('correction-discount'),
                  label: discountType == DiscountType.percent
                      ? L10n.tr(context, 'discount59356c')
                      : L10n.tr(context, 'discountEgp069bb9'),
                  controller: discount,
                  currencyAmount: discountType == DiscountType.amount,
                  enabled: !busy && discountType != null,
                  onChanged: (_) => setState(() {}),
                  validator: (_) => finalPrice == null
                      ? L10n.tr(
                          context,
                          'invalidDiscountOrDiscountExceedsTheef202e',
                        )
                      : null,
                ),
              ]),
              const SizedBox(height: 24),
              MemberFormValueField(
                label: L10n.tr(context, 'calculatedFinalPrice3c0900'),
                value: finalPrice == null
                    ? '—'
                    : TopGymDisplayFormat.moneyMinor(finalPrice),
                icon: Icons.payments_outlined,
              ),
              const SizedBox(height: 24),
              TopGymTextFormField(
                fieldKey: const Key('correction-reason'),
                label: L10n.tr(context, 'correctionReason630b4c'),
                controller: reason,
                minLines: 2,
                maxLines: 3,
                validator: (v) => v == null || v.trim().isEmpty
                    ? L10n.tr(context, 'correctionReasonIsRequiredd23f87')
                    : null,
              ),
            ],
          ),
        );
      },
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: Text(L10n.tr(context, 'cancele776b0')),
      ),
      FilledButton.icon(
        key: const Key('correction-save'),
        onPressed: busy ? null : save,
        icon: const Icon(Icons.check),
        label: Text(
          busy
              ? L10n.tr(context, 'saving78179f')
              : L10n.tr(context, 'saveCorrection0a6889'),
        ),
      ),
    ],
  );
}
