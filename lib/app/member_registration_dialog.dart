import 'dart:typed_data';

import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:flutter/material.dart';
import 'navigation/app_route_registry.dart';
import 'navigation/guided_workflow_engine.dart';

import '../data/local/app_database.dart';
import '../data/repositories/gym_repository.dart';
import '../domain/calendar_rules.dart';
import '../domain/money_rules.dart';
import '../domain/phone_validation_service.dart';
import '../domain/business_clock.dart';
import '../security/app_permission_catalog.dart';
import 'theme/top_gym_theme.dart';
import 'theme/top_gym_motion.dart';
import 'widgets/member_form_components.dart';
import 'services/member_photo_storage.dart';
import 'widgets/member_photo_picker.dart';
import 'widgets/user_avatar.dart';
import 'widgets/top_gym_text_form_field.dart';
import 'widgets/phone_input_formatter.dart';
import '../design_system/formatters/top_gym_display_format.dart';

Widget _memberRegistrationGuideTarget({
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

void _memberRegistrationFieldEvent(String field, bool valid) {
  if (!valid) return;
  AssistantWorkflowRuntime.session.completeEvent(
    GuidedWorkflowRegistry.fieldEvent('member.registration', field),
  );
}

Future<({String memberId, String subscriptionId, String memberCode})?>
showMemberRegistrationDialog(
  BuildContext context, {
  required GymRepository repository,
  required String actorId,
  required bool canManageFinance,
  Set<String>? permissions,
  required BusinessClock clock,
}) => showTopGymDialog(
  context: context,
  barrierDismissible: false,
  builder: (_) => _MemberRegistrationDialog(
    repository: repository,
    actorId: actorId,
    canManageFinance: canManageFinance,
    permissions: permissions,
    clock: clock,
  ),
);

class _MemberRegistrationDialog extends StatefulWidget {
  const _MemberRegistrationDialog({
    required this.repository,
    required this.actorId,
    required this.canManageFinance,
    this.permissions,
    required this.clock,
  });

  final GymRepository repository;
  final String actorId;
  final bool canManageFinance;
  final Set<String>? permissions;
  final BusinessClock clock;

  @override
  State<_MemberRegistrationDialog> createState() =>
      _MemberRegistrationDialogState();
}

class _MemberRegistrationDialogState extends State<_MemberRegistrationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _phoneWidgetKey = GlobalKey();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _notes = TextEditingController();
  final _code = TextEditingController(text: L10n.t('generatingCodec97e11'));
  final _discount = TextEditingController(text: '0');
  final _initialPayment = TextEditingController(text: '0');

  late final DateTime _today = dateOnly(
    widget.clock.cairoDate(widget.clock.nowUtc()),
  );
  late DateTime _registrationDate = _today;
  late DateTime _startDate = _today;
  late DateTime _collectedDate = _today;
  late Future<_CatalogData> _catalogFuture;
  Future<String>? _codeFuture;
  String? _planId;
  String? _typeId;
  String? _sectionId;
  DiscountType? _discountType;
  PaymentMethod? _paymentMethod;
  bool _saving = false;
  String? _error;
  String? _phoneError;
  Uint8List? _photoBytes;

  @override
  void initState() {
    super.initState();
    _catalogFuture = _loadCatalog();
    _codeFuture = widget.repository.nextMemberCode();
    _codeFuture!.then((value) {
      if (mounted) setState(() => _code.text = value);
    });
    for (final controller in [_discount, _initialPayment]) {
      controller.addListener(_rebuild);
    }
  }

  Future<_CatalogData> _loadCatalog() async => _CatalogData(
    packages: await widget.repository.listPackages(),
    types: await widget.repository.listMembershipTypes(),
    prices: await widget.repository.listPackagePrices(includeInactive: false),
    sections: await widget.repository.listAssignableMemberSections(),
  );

  bool _can(String permission) =>
      widget.permissions?.contains(permission) ?? false;

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    _code.dispose();
    _discount.removeListener(_rebuild);
    _initialPayment.removeListener(_rebuild);
    _discount.dispose();
    _initialPayment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.modal),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 920,
          maxHeight: size.height * .92,
          minWidth: size.width < 600 ? size.width - 40 : 560,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                _header(context),
                Expanded(
                  child: FutureBuilder<_CatalogData>(
                    future: _catalogFuture,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  color: Colors.redAccent,
                                  size: 32,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  L10n.tr(
                                    context,
                                    'couldNotLoadPackagesAndPrices20fc85',
                                    [L10n.of(context).error(snapshot.error)],
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                TextButton(
                                  onPressed: () => setState(() {
                                    _catalogFuture = _loadCatalog();
                                  }),
                                  child: Text(L10n.tr(context, 'retry2e47b5')),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return _form(context, snapshot.data!);
                    },
                  ),
                ),
                _footer(context),
              ],
            ),
            GuidedCoachmarkOverlay(
              session: AssistantWorkflowRuntime.session,
              currentRoute: AppRouteId.members,
              onNavigate: (_) {},
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 18, 18, 16),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: .14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            Icons.person_add_alt_1_rounded,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                L10n.tr(context, 'registerNewMember6299fb'),
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 3),
              Text(
                L10n.tr(context, 'memberMembershipAndInitialPaymentIn715f96'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: L10n.tr(context, 'close5bf826'),
          onPressed: _saving ? null : () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    ),
  );

  Widget _form(BuildContext context, _CatalogData data) {
    _planId ??= data.packages.isEmpty ? null : data.packages.first.id;
    final availableTypes = data.prices
        .where(
          (p) =>
              p.plan.id == _planId &&
              p.plan.isActive &&
              p.type.isActive &&
              p.price.isActive,
        )
        .map((p) => p.type)
        .toList();
    if (_typeId == null || !availableTypes.any((t) => t.id == _typeId)) {
      _typeId = availableTypes.isEmpty ? null : availableTypes.first.id;
    }
    final priceEntry = data.prices
        .where(
          (p) =>
              p.plan.id == _planId && p.type.id == _typeId && p.price.isActive,
        )
        .firstOrNull;
    final originalMinor = priceEntry?.price.priceMinor;
    final discountMinor = _parseMoney(_discount.text);
    final paymentMinor = _parseMoney(_initialPayment.text);
    int? finalMinor;
    String? priceError;
    if (originalMinor != null && discountMinor != null) {
      try {
        finalMinor = discountedPrice(
          listPriceMinor: originalMinor,
          type: _discountType,
          discountValue: _discountType == DiscountType.percent
              ? int.tryParse(_discount.text.trim()) ?? -1
              : discountMinor,
        );
      } on ArgumentError catch (error) {
        priceError = error.message.toString();
      }
    }
    final remaining = finalMinor == null || paymentMinor == null
        ? null
        : finalMinor - paymentMinor;
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 18),
        children: [
          if (_error != null) ...[
            _ErrorBanner(message: _error!),
            const SizedBox(height: 14),
          ],
          MemberFormSection(
            icon: Icons.badge_outlined,
            title: L10n.tr(context, 'memberDetails8df84a'),
            subtitle: L10n.tr(
              context,
              'nameContactNumberAndRegistrationInformation40521e',
            ),
            child: Column(
              children: [
                _memberRegistrationGuideTarget(
                  id: 'member.registration.photo',
                  explanationAr:
                      'الصورة اختيارية وتحفظ مع سجل العضو المحلي عبر مخزن الصور الحالي.',
                  explanationEn:
                      'The photo is optional and is saved with the member through the current local photo store.',
                  child: _photoControl(context),
                ),
                const SizedBox(height: 14),
                _responsiveRow(context, [
                  GuideTarget(
                    id: 'member.registration.name',
                    route: AppRouteId.members,
                    explanationAr:
                        'الاسم مطلوب لحفظ ملف العضو، ويطبّق النموذج التحقق الحالي قبل الحفظ.',
                    explanationEn:
                        'A name is required to save the member profile; the form applies its existing validation before saving.',
                    child: TopGymTextFormField(
                      fieldKey: const Key('member-registration-name'),
                      controller: _name,
                      label: L10n.tr(context, 'fullName27694d'),
                      autofocus: true,
                      textInputAction: TextInputAction.next,
                      icon: Icons.person_outline,
                      onChanged: (value) => _memberRegistrationFieldEvent(
                        'name',
                        value.trim().isNotEmpty,
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? L10n.tr(context, 'memberNameIsRequirede59194')
                          : null,
                    ),
                  ),
                  _memberRegistrationGuideTarget(
                    id: 'member.registration.code',
                    explanationAr:
                        'ينشئ النظام كود العضوية الفريد تلقائيًا؛ هذا الحقل للعرض فقط.',
                    explanationEn:
                        'The system generates a unique membership code; this field is read-only.',
                    child: TopGymTextFormField(
                      controller: _code,
                      label: L10n.tr(context, 'membershipCodee04b7d'),
                      readOnly: true,
                      helperText: L10n.tr(
                        context,
                        'permanentCodeSetAtRegistration10927c',
                      ),
                      icon: Icons.qr_code_2_rounded,
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                _responsiveRow(context, [
                  GuideTarget(
                    id: 'member.registration.phone',
                    route: AppRouteId.members,
                    explanationAr:
                        'رقم الهاتف يخضع للتحقق وتنسيق رقم الهاتف المصري الموجودين في النموذج.',
                    explanationEn:
                        'The phone field uses the form’s current validation and Egyptian-phone formatting.',
                    child: TopGymTextFormField(
                      key: _phoneWidgetKey,
                      fieldKey: const Key('member-registration-phone'),
                      controller: _phone,
                      label: L10n.tr(context, 'phoneNumber0a630f'),
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      icon: Icons.phone_outlined,
                      helperText: L10n.tr(
                        context,
                        'digitEgyptianMobileNumber60b6aa',
                      ),
                      inputFormatters: [PhoneInputFormatter()],
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      forceErrorText: _phoneError,
                      onChanged: (_) {
                        if (_phoneError != null) {
                          setState(() => _phoneError = null);
                        }
                        _memberRegistrationFieldEvent(
                          'phone',
                          PhoneValidationService.validate(_phone.text) == null,
                        );
                      },
                      validator: PhoneValidationService.validate,
                    ),
                  ),
                  _memberRegistrationGuideTarget(
                    id: 'member.registration.registrationDate',
                    explanationAr:
                        'تاريخ تسجيل الملف الافتراضي من ساعة العمل الحالية، ويمكن تعديله من منتقي التاريخ.',
                    explanationEn:
                        'The profile registration date defaults to the business date and can be changed with the date picker.',
                    child: _DateField(
                      label: L10n.tr(context, 'registrationDate53187a'),
                      date: _registrationDate,
                      onTap: () => _chooseDate(
                        context,
                        _registrationDate,
                        (v) => setState(() => _registrationDate = v),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                _memberRegistrationGuideTarget(
                  id: 'member.registration.notes',
                  explanationAr: 'ملاحظات الملف اختيارية.',
                  explanationEn: 'Member profile notes are optional.',
                  child: TopGymTextFormField(
                    controller: _notes,
                    label: L10n.tr(context, 'notesOptional46e5ed'),
                    icon: Icons.notes_rounded,
                    alignLabelWithHint: true,
                    maxLines: 2,
                  ),
                ),
                if (data.sections.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _memberRegistrationGuideTarget(
                    id: 'member.registration.section',
                    explanationAr:
                        'اختيار القسم اختياري ويقتصر على الأقسام المتاحة في الفرع الحالي.',
                    explanationEn:
                        'Section assignment is optional and limited to sections available in the current branch.',
                    child: DropdownButtonFormField<String>(
                      key: const ValueKey('member-registration-section'),
                      initialValue: _sectionId ?? '__none__',
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: L10n.tr(context, 'sectionOptional93a9e8'),
                        prefixIcon: Icon(Icons.people_alt_outlined),
                        helperText: L10n.tr(
                          context,
                          'sectionsAreOptionalAndDoNot6be97d',
                        ),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: '__none__',
                          child: Text(L10n.tr(context, 'noSection2aa369')),
                        ),
                        for (final section in data.sections)
                          DropdownMenuItem(
                            value: section.id,
                            child: Text(switch (section.code) {
                              'men' => L10n.tr(context, 'menfa2c36'),
                              'women' => L10n.tr(context, 'women73bf44'),
                              'mixed' => L10n.tr(context, 'mixed16bce1'),
                              _ => section.code,
                            }),
                          ),
                      ],
                      onChanged: (value) => setState(
                        () => _sectionId = value == '__none__' ? null : value,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          MemberFormSection(
            icon: Icons.card_membership_outlined,
            title: L10n.tr(context, 'membership289feb'),
            subtitle: L10n.tr(context, 'selectAPackageDurationAndStart583883'),
            child: Column(
              children: [
                _responsiveRow(context, [
                  _memberRegistrationGuideTarget(
                    id: 'member.registration.package',
                    explanationAr:
                        'اختر باقة نشطة. يلزم وجود سعر نشط لها مع نوع العضوية المختار.',
                    explanationEn:
                        'Choose an active package. It needs an active price for the selected membership type.',
                    child: DropdownButtonFormField<String>(
                      key: const ValueKey('member-registration-package'),
                      isExpanded: true,
                      initialValue: data.packages.any((p) => p.id == _planId)
                          ? _planId
                          : null,
                      decoration: InputDecoration(
                        labelText: L10n.tr(context, 'package1052fa'),
                        prefixIcon: Icon(Icons.fitness_center_rounded),
                      ),
                      items: [
                        for (final p in data.packages.where((p) => p.isActive))
                          DropdownMenuItem(value: p.id, child: Text(p.nameAr)),
                      ],
                      onChanged: (value) => setState(() {
                        _planId = value;
                        _typeId = null;
                        if (value != null) {
                          AssistantWorkflowRuntime.session.completeEvent(
                            GuidedWorkflowRegistry.fieldEvent(
                              'member.registration',
                              'package',
                            ),
                          );
                        }
                      }),
                      validator: (value) => value == null
                          ? L10n.tr(context, 'selectAnActivePackage0e994d')
                          : null,
                    ),
                  ),
                  _memberRegistrationGuideTarget(
                    id: 'member.registration.type',
                    explanationAr:
                        'اختر نوع عضوية متاحًا للباقة؛ يحدد النوع المدة وقاعدة تاريخ الانتهاء والسعر المرتبط.',
                    explanationEn:
                        'Choose a type available for the package; it determines duration, expiry calculation and the associated price.',
                    child: DropdownButtonFormField<String>(
                      key: const ValueKey('member-registration-type'),
                      isExpanded: true,
                      initialValue: availableTypes.any((t) => t.id == _typeId)
                          ? _typeId
                          : null,
                      decoration: InputDecoration(
                        labelText: L10n.tr(context, 'membershipType8a3489'),
                        prefixIcon: Icon(Icons.schedule_rounded),
                      ),
                      items: [
                        for (final t in availableTypes)
                          DropdownMenuItem(
                            value: t.id,
                            child: Text('${t.nameAr} - ${_duration(t)}'),
                          ),
                      ],
                      onChanged: (value) => setState(() {
                        _typeId = value;
                        if (value != null) {
                          AssistantWorkflowRuntime.session.completeEvent(
                            GuidedWorkflowRegistry.fieldEvent(
                              'member.registration',
                              'type',
                            ),
                          );
                        }
                      }),
                      validator: (value) => value == null
                          ? L10n.tr(
                              context,
                              'noMembershipTypeHasAnActive4f30a3',
                            )
                          : null,
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                _responsiveRow(context, [
                  _memberRegistrationGuideTarget(
                    id: 'member.registration.startDate',
                    explanationAr:
                        'تاريخ بدء الاشتراك الأول. يحسب النظام تاريخ الانتهاء وفق مدة نوع العضوية وقواعد التاريخ الحالية.',
                    explanationEn:
                        'Start date for the initial subscription. The end date is calculated using the selected membership type and current date rules.',
                    child: _DateField(
                      label: L10n.tr(context, 'startDate0173a7'),
                      date: _startDate,
                      onTap: () => _chooseDate(
                        context,
                        _startDate,
                        (v) => setState(() => _startDate = v),
                      ),
                    ),
                  ),
                  _memberRegistrationGuideTarget(
                    id: 'member.registration.endDate',
                    explanationAr:
                        'تاريخ الانتهاء محسوب من تاريخ البداية ومدة نوع العضوية وفق قاعدة التاريخ الشاملة الحالية؛ لا يُحرر من هذا الحقل.',
                    explanationEn:
                        'The inclusive end date is derived from the start date and membership duration using the current date rule; it is not edited here.',
                    child: MemberFormValueField(
                      label: L10n.tr(context, 'inclusiveEndDate0d2bc7'),
                      value: priceEntry == null
                          ? '—'
                          : _date(
                              membershipEndDateInclusive(
                                _startDate,
                                priceEntry.type.durationUnit,
                                priceEntry.type.durationValue,
                              ),
                            ),
                      icon: Icons.event_available_outlined,
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                _memberRegistrationGuideTarget(
                  id: 'member.registration.status',
                  explanationAr:
                      'حالة الاشتراك الأول المعروضة تُشتق من تاريخ البداية مقارنة بتاريخ العمل الحالي.',
                  explanationEn:
                      'The displayed initial subscription status is derived from the start date and the current business date.',
                  child: MemberFormValueField(
                    key: const Key('member-registration-status'),
                    label: L10n.tr(
                      context,
                      'membershipStatusAfterRegistrationc03630',
                    ),
                    value: _startDate.isAfter(_today)
                        ? L10n.tr(context, 'future43c389')
                        : L10n.tr(context, 'active41b054'),
                    icon: Icons.verified_outlined,
                    helperText: L10n.tr(
                      context,
                      'statusIsDeterminedByTheActual1a2033',
                    ),
                  ),
                ),
                if (priceEntry != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        L10n.tr(
                          context,
                          'durationCalculatedUsingMembershipTypeRules68dce0',
                          [_duration(priceEntry.type)],
                        ),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          MemberFormSection(
            icon: Icons.payments_outlined,
            title: L10n.tr(context, 'financialDetails95599d'),
            subtitle: L10n.tr(
              context,
              'priceDiscountInitialPaymentAndRemaining059567',
            ),
            child: Column(
              children: [
                _responsiveRow(context, [
                  _memberRegistrationGuideTarget(
                    id: 'member.registration.basePrice',
                    explanationAr:
                        'السعر الأساسي النشط المرتبط بالباقة ونوع العضوية في الفرع الحالي.',
                    explanationEn:
                        'The active base price linked to this package and membership type in the current branch.',
                    child: MemberFormValueField(
                      label: L10n.tr(context, 'basePrice3b1bd6'),
                      value: originalMinor == null
                          ? '—'
                          : _money(originalMinor),
                      icon: Icons.sell_outlined,
                    ),
                  ),
                  _memberRegistrationGuideTarget(
                    id: 'member.registration.discountType',
                    explanationAr:
                        'اختيار نوع الخصم اختياري ويتطلب صلاحية الخصم؛ خياراته مبلغ ثابت أو نسبة مئوية.',
                    explanationEn:
                        'Discount type is optional and permission-gated; the form supports a fixed amount or percentage.',
                    child: DropdownButtonFormField<DiscountType?>(
                      isExpanded: true,
                      initialValue: _discountType,
                      decoration: InputDecoration(
                        labelText: L10n.tr(context, 'discountType4941cb'),
                      ),
                      items: [
                        DropdownMenuItem<DiscountType?>(
                          value: null,
                          child: Text(L10n.tr(context, 'noDiscount575b30')),
                        ),
                        DropdownMenuItem<DiscountType?>(
                          value: DiscountType.amount,
                          child: Text(
                            L10n.tr(context, 'fixedAmountInEgp231a37'),
                          ),
                        ),
                        DropdownMenuItem<DiscountType?>(
                          value: DiscountType.percent,
                          child: Text(L10n.tr(context, 'percentage90227f')),
                        ),
                      ],
                      onChanged: _can(AppPermissionCatalog.membersDiscount)
                          ? (value) => setState(() {
                              _discountType = value;
                              _discount.text = '0';
                            })
                          : null,
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                _responsiveRow(context, [
                  _memberRegistrationGuideTarget(
                    id: 'member.registration.discountValue',
                    explanationAr:
                        'أدخل قيمة الخصم المختار. التحقق يمنع القيم السالبة والنسبة فوق 100 أو الخصم الأعلى من السعر.',
                    explanationEn:
                        'Enter the selected discount value. Validation rejects negatives, percentages over 100, and discounts above the base price.',
                    child: TextFormField(
                      controller: _discount,
                      enabled:
                          _discountType != null &&
                          _can(AppPermissionCatalog.membersDiscount),
                      textDirection: TextDirection.ltr,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: _discountType == DiscountType.amount
                          ? const [CurrencyInputFormatter()]
                          : const [],
                      decoration: InputDecoration(
                        labelText: _discountType == DiscountType.percent
                            ? L10n.tr(context, 'discountValuef8b823')
                            : L10n.tr(context, 'discountValueEgp2f7898'),
                        prefixIcon: const Icon(Icons.discount_outlined),
                      ),
                      validator: (value) {
                        if (_discountType == null) return null;
                        final number = _discountType == DiscountType.percent
                            ? int.tryParse(value ?? '')
                            : _parseMoney(value ?? '');
                        if (number == null || number < 0) {
                          return L10n.tr(
                            context,
                            'enterAValidNonNegativeDiscount54c4c8',
                          );
                        }
                        if (_discountType == DiscountType.percent &&
                            number > 100) {
                          return L10n.tr(
                            context,
                            'percentageCannotExceed242ee4',
                          );
                        }
                        if (_discountType == DiscountType.amount &&
                            originalMinor != null &&
                            number > originalMinor) {
                          return L10n.tr(
                            context,
                            'discountExceedsTheBasePriceb5a347',
                          );
                        }
                        return null;
                      },
                    ),
                  ),
                  _memberRegistrationGuideTarget(
                    id: 'member.registration.finalPrice',
                    explanationAr:
                        'السعر النهائي المحسوب بعد الخصم وفق قواعد التسعير الحالية؛ لا يُكتب يدويًا.',
                    explanationEn:
                        'The final amount is calculated from the configured price and valid discount; it is not entered manually.',
                    child: MemberFormValueField(
                      label: L10n.tr(context, 'finalPrice2a0b3e'),
                      value: finalMinor == null || priceError != null
                          ? L10n.tr(context, 'invalided30af')
                          : _money(finalMinor),
                      icon: Icons.calculate_outlined,
                      emphasize: true,
                    ),
                  ),
                ]),
                if (priceError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        L10n.tr(context, 'discountExceedsTheBasePriceb0dd0c'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                _responsiveRow(context, [
                  _memberRegistrationGuideTarget(
                    id: 'member.registration.initialPayment',
                    explanationAr:
                        'المبلغ الابتدائي اختياري. الصفر يتخطى تسجيل دفعة، وأي مبلغ موجب يتطلب صلاحية الدفع ولا يتجاوز السعر النهائي.',
                    explanationEn:
                        'Initial payment is optional. Zero skips receipt creation; a positive amount requires payment permission and cannot exceed the final price.',
                    child: TextFormField(
                      key: const ValueKey(
                        'member-registration-initial-payment',
                      ),
                      controller: _initialPayment,
                      enabled: _can(AppPermissionCatalog.membersPayment),
                      textDirection: TextDirection.ltr,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: const [CurrencyInputFormatter()],
                      decoration: InputDecoration(
                        labelText: L10n.tr(context, 'initialPaymentEgpc9e4f1'),
                        prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                        helperText: L10n.tr(
                          context,
                          'leaveAtZeroToSkipRecording68e8fb',
                        ),
                      ),
                      validator: (value) {
                        final amount = _parseMoney(value ?? '');
                        if (amount == null) {
                          return L10n.tr(context, 'enterAValidAmount2d9235');
                        }
                        if (amount < 0) {
                          return L10n.tr(
                            context,
                            'paymentCannotBeNegative4c7c24',
                          );
                        }
                        if (finalMinor != null && amount > finalMinor) {
                          return L10n.tr(
                            context,
                            'paymentExceedsTheFinalPrice8f83e8',
                          );
                        }
                        return null;
                      },
                    ),
                  ),
                  _memberRegistrationGuideTarget(
                    id: 'member.registration.balance',
                    explanationAr:
                        'الرصيد المتبقي هو السعر النهائي مطروحًا منه الدفعة الأولية، ويُحسب تلقائيًا.',
                    explanationEn:
                        'The remaining balance is calculated as final price minus initial payment.',
                    child: MemberFormValueField(
                      label: L10n.tr(context, 'remainingBalancec3ce01'),
                      value: remaining == null || remaining < 0
                          ? '—'
                          : _money(remaining),
                      icon: Icons.account_balance_outlined,
                    ),
                  ),
                ]),
                if ((paymentMinor ?? 0) > 0) ...[
                  const SizedBox(height: 14),
                  _responsiveRow(context, [
                    _memberRegistrationGuideTarget(
                      id: 'member.registration.paymentMethod',
                      explanationAr:
                          'طريقة التحصيل مطلوبة عند تسجيل دفعة ابتدائية موجبة، والخيارات المتاحة حاليًا نقدي أو تحويل.',
                      explanationEn:
                          'A payment method is required when recording a positive initial payment; the current choices are cash and transfer.',
                      child: DropdownButtonFormField<PaymentMethod>(
                        isExpanded: true,
                        initialValue: _paymentMethod,
                        decoration: InputDecoration(
                          labelText: L10n.tr(context, 'paymentMethod8f5474'),
                          prefixIcon: Icon(Icons.payments_rounded),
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
                        onChanged: _can(AppPermissionCatalog.membersPayment)
                            ? (value) => setState(() => _paymentMethod = value)
                            : null,
                        validator: (value) =>
                            (paymentMinor ?? 0) > 0 && value == null
                            ? L10n.tr(context, 'selectPaymentMethodc073b7')
                            : null,
                      ),
                    ),
                    _memberRegistrationGuideTarget(
                      id: 'member.registration.collectionDate',
                      explanationAr:
                          'تاريخ التحصيل يُطبق عند تسجيل دفعة ابتدائية، ويُختار من منتقي التاريخ الموجود.',
                      explanationEn:
                          'Collection date applies to the initial payment and is selected using the existing date picker.',
                      child: _DateField(
                        label: L10n.tr(context, 'collectionDateb9239c'),
                        date: _collectedDate,
                        onTap: () => _chooseDate(
                          context,
                          _collectedDate,
                          (v) => setState(() => _collectedDate = v),
                        ),
                      ),
                    ),
                  ]),
                ],
                if (!_can(AppPermissionCatalog.membersPayment) ||
                    !_can(AppPermissionCatalog.membersDiscount))
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        L10n.tr(
                          context,
                          'staffMayRegisterAMemberWithoutf06796',
                        ),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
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

  Widget _footer(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(24, 14, 24, 18),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
    ),
    child: Row(
      children: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(L10n.tr(context, 'cancele776b0')),
        ),
        const Spacer(),
        GuideTarget(
          id: 'member.registration.save',
          route: AppRouteId.members,
          explanationAr:
              'يتحقق من الحقول ويحفظ ملف العضو عبر مسار الحفظ الحالي. نجاح الإرشاد يعتمد على نتيجة الحفظ الفعلية.',
          explanationEn:
              'Validates and saves through the existing member workflow. Guidance completion depends on the actual save result.',
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.person_add_alt_1_rounded),
            label: Text(
              _saving
                  ? L10n.tr(context, 'saving97f917')
                  : L10n.tr(context, 'saveMemberMembershipccc0bd'),
            ),
          ),
        ),
      ],
    ),
  );

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    if ((!_can(AppPermissionCatalog.membersDiscount) &&
            _discountType != null &&
            (_parseMoney(_discount.text) ?? 0) > 0) ||
        (!_can(AppPermissionCatalog.membersPayment) &&
            (_parseMoney(_initialPayment.text) ?? 0) > 0)) {
      setState(
        () => _error = L10n.t(
          'discountsAndPaymentsRequireFinancialPermission1c91f8',
        ),
      );
      return;
    }
    final catalog = await _catalogFuture;
    final price = catalog.prices
        .where(
          (p) =>
              p.plan.id == _planId && p.type.id == _typeId && p.price.isActive,
        )
        .firstOrNull;
    if (price == null) {
      setState(() => _error = L10n.t('noActivePriceExistsForThis9b9db8'));
      return;
    }
    final payment = _parseMoney(_initialPayment.text)!;
    final discountValue = _discountType == DiscountType.percent
        ? int.parse(_discount.text.trim())
        : _discountType == DiscountType.amount
        ? _parseMoney(_discount.text)!
        : 0;
    setState(() => _saving = true);
    StoredMemberPhoto? storedPhoto;
    var registered = false;
    try {
      final now = widget.clock.nowUtc();
      if (_photoBytes != null) {
        storedPhoto = await MemberPhotoStorage.local().save(_photoBytes!);
      }
      final result = await widget.repository.registerMember(
        actor: widget.actorId,
        name: _name.text,
        phone: _phone.text,
        notes: _notes.text,
        sectionId: _sectionId,
        registrationDate: DateTime(
          _registrationDate.year,
          _registrationDate.month,
          _registrationDate.day,
          12,
        ),
        planCode: price.plan.code,
        membershipTypeCode: price.type.code,
        startDate: _startDate,
        now: now,
        discountType: _discountType,
        discountValue: discountValue,
        authorizedDiscount: _can(AppPermissionCatalog.membersDiscount),
        initialPaymentMinor: payment,
        paymentMethod: payment == 0 ? null : _paymentMethod,
        collectedAt: payment == 0
            ? null
            : DateTime(
                _collectedDate.year,
                _collectedDate.month,
                _collectedDate.day,
                12,
              ),
        photoPath: storedPhoto?.path,
        photoSizeBytes: storedPhoto?.sizeBytes,
      );
      registered = true;
      if (mounted) Navigator.pop(context, result);
    } catch (error) {
      if (!registered && storedPhoto != null) {
        try {
          await MemberPhotoStorage.local().delete(storedPhoto.path);
        } catch (_) {
          // Preserve the original transaction failure; this unreferenced
          // file is local and does not affect the member or its history.
        }
      }
      if (mounted) {
        setState(() {
          _saving = false;
          if (error is DuplicateMemberPhoneException) {
            _phoneError = PhoneValidationService.duplicateMessage;
          } else if (error is InvalidMemberPhoneException) {
            _phoneError = error.message;
          } else {
            _error = _arabicError(error);
          }
        });
        if ((error is DuplicateMemberPhoneException ||
                error is InvalidMemberPhoneException) &&
            _phoneWidgetKey.currentContext != null) {
          await Scrollable.ensureVisible(
            _phoneWidgetKey.currentContext!,
            duration: TopGymMotion.duration(context, TopGymMotion.micro),
            curve: TopGymMotion.moveCurve,
          );
        }
      }
    }
  }

  Widget _photoControl(BuildContext context) {
    final theme = Theme.of(context);
    final photo = _photoBytes;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Row(
            children: [
              UserAvatar(imageBytes: photo, size: 60),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      L10n.tr(context, 'memberPhoto'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      L10n.tr(context, 'memberPhotoOptionalHint'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('member-registration-photo'),
                  onPressed: _saving ? null : _selectPhoto,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(
                    photo == null
                        ? L10n.tr(context, 'choosePhotoFromDevice')
                        : L10n.tr(context, 'changeMemberPhoto'),
                  ),
                ),
                if (photo != null)
                  TextButton.icon(
                    onPressed: _saving
                        ? null
                        : () => setState(() => _photoBytes = null),
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: Text(L10n.tr(context, 'removeMemberPhoto')),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _selectPhoto() async {
    final selection = await showMemberPhotoPicker(
      context,
      currentPath: null,
      currentBytes: _photoBytes,
    );
    if (!mounted || selection == null || !selection.changed) return;
    setState(() => _photoBytes = selection.remove ? null : selection.bytes);
  }

  Widget _responsiveRow(BuildContext context, List<Widget> children) =>
      LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth < 620
            ? Column(
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) const SizedBox(height: 14),
                    children[i],
                  ],
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) const SizedBox(width: 14),
                    Expanded(child: children[i]),
                  ],
                ],
              ),
      );

  Future<void> _chooseDate(
    BuildContext context,
    DateTime initial,
    ValueChanged<DateTime> onPicked,
  ) async {
    final result = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) => Directionality(
        textDirection: Directionality.of(context),
        child: child!,
      ),
    );
    if (result != null) onPicked(dateOnly(result));
  }
}

class _CatalogData {
  const _CatalogData({
    required this.packages,
    required this.types,
    required this.prices,
    this.sections = const [],
  });
  final List<MembershipPlan> packages;
  final List<MembershipType> types;
  final List<PackagePriceEntry> prices;
  final List<BranchSection> sections;
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.onTap,
  });
  final String label;
  final DateTime date;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(TopGymRadius.medium),
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.calendar_month_outlined),
      ),
      child: Text(
        _date(date),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.start,
      ),
    ),
  );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(TopGymRadius.medium),
    ),
    child: Row(
      children: [
        Icon(
          Icons.error_outline_rounded,
          color: Theme.of(context).colorScheme.error,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            L10n.of(context).feedback(message),
            style: TextStyle(
              color: Theme.of(context).colorScheme.onErrorContainer,
            ),
          ),
        ),
      ],
    ),
  );
}

String _duration(MembershipType type) => type.durationUnit == 'months'
    ? '${type.durationValue} ${type.durationValue == 1 ? L10n.t('calendarMonth8cf648') : L10n.t('calendarMonthsdcbc28')}'
    : L10n.t('days931d38', [type.durationValue]);

String _date(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';

String _money(int minor) => TopGymDisplayFormat.moneyMinor(minor);

int? _parseMoney(String value) {
  return TopGymDisplayFormat.parseMoneyMinor(value);
}

String _arabicError(Object error) {
  final message = error.toString();
  if (message.contains('duplicate member phone')) {
    return L10n.t('thisPhoneNumberBelongsToAnother535f16');
  }
  if (message.contains('already in use')) {
    return L10n.t('thisMembershipCodeIsAlreadyIn7ac213');
  }
  if (message.contains('An authenticated local staff')) {
    return L10n.t('yourSessionHasExpiredSignIn8d12a1');
  }
  if (message.contains('not authorized')) {
    return L10n.t('youDoNotHavePermissionTod4be27');
  }
  if (message.contains('active price')) {
    return L10n.t('noActivePriceForThisSelection6e996e');
  }
  if (message.contains('overlap')) {
    return L10n.t('theseDatesOverlapAnExistingMembership90ec64');
  }
  // Database exceptions may contain SQL, table names, local paths, or personal
  // data. Keep those implementation details out of the staff-facing dialog.
  return L10n.t('couldNotCompleteTheOperationPlease724212');
}

Future<SubscriptionDraft?> showSubscriptionEntryDialog(
  BuildContext context, {
  required GymRepository repository,
  required String memberId,
  required String actorId,
  required bool canManageFinance,
  Set<String>? permissions,
  required BusinessClock clock,
  Future<void> Function(SubscriptionDraft draft)? onSave,
}) => showTopGymDialog(
  context: context,
  barrierDismissible: false,
  builder: (_) => _SubscriptionEntryDialog(
    repository: repository,
    memberId: memberId,
    actorId: actorId,
    canManageFinance: canManageFinance,
    permissions: permissions,
    clock: clock,
    onSave: onSave,
  ),
);

class SubscriptionDraft {
  const SubscriptionDraft({
    required this.planCode,
    required this.typeCode,
    required this.defaultStartDate,
    required this.startDate,
    required this.discountType,
    required this.discountValue,
    required this.initialPaymentMinor,
    required this.paymentMethod,
    required this.collectedAt,
  });

  final String planCode;
  final String typeCode;
  final DateTime defaultStartDate;
  final DateTime startDate;
  final DiscountType? discountType;
  final int discountValue;
  final int initialPaymentMinor;
  final PaymentMethod? paymentMethod;
  final DateTime? collectedAt;
}

class _SubscriptionEntryDialog extends StatefulWidget {
  const _SubscriptionEntryDialog({
    required this.repository,
    required this.memberId,
    required this.actorId,
    required this.canManageFinance,
    this.permissions,
    required this.clock,
    this.onSave,
  });
  final GymRepository repository;
  final String memberId;
  final String actorId;
  final bool canManageFinance;
  final Set<String>? permissions;
  final BusinessClock clock;
  final Future<void> Function(SubscriptionDraft draft)? onSave;
  @override
  State<_SubscriptionEntryDialog> createState() =>
      _SubscriptionEntryDialogState();
}

class _SubscriptionEntryDialogState extends State<_SubscriptionEntryDialog> {
  bool _can(String permission) =>
      widget.permissions?.contains(permission) ?? false;

  final _formKey = GlobalKey<FormState>();
  final _discount = TextEditingController(text: '0');
  final _payment = TextEditingController(text: '0');
  late final DateTime _today = dateOnly(
    widget.clock.cairoDate(widget.clock.nowUtc()),
  );
  late Future<({Member member, _CatalogData catalog, DateTime start})> _load;
  String? _planId;
  String? _typeId;
  DateTime? _startDate;
  DateTime? _collectionDate;
  DiscountType? _discountType;
  PaymentMethod? _method;
  bool _saving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _discount.addListener(_update);
    _payment.addListener(_update);
    _load = _loadCatalog();
  }

  Future<({Member member, _CatalogData catalog, DateTime start})>
  _loadCatalog() async {
    final memberDetails = await widget.repository.getMemberDetails(
      memberId: widget.memberId,
      actor: widget.actorId,
    );
    final packages = await widget.repository.listPackages();
    final types = await widget.repository.listMembershipTypes();
    final prices = await widget.repository.listPackagePrices(
      includeInactive: false,
    );
    final start = await widget.repository.suggestedRenewalStart(
      memberId: widget.memberId,
      renewalDate: _today,
    );
    return (
      member: memberDetails.member,
      catalog: _CatalogData(packages: packages, types: types, prices: prices),
      start: start,
    );
  }

  void _update() {
    if (mounted) setState(() {});
  }

  Future<void> _saveDraft(SubscriptionDraft draft) async {
    final save = widget.onSave;
    if (save == null) {
      Navigator.pop(context, draft);
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await save(draft);
      if (mounted) Navigator.pop(context, draft);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saveError = L10n.tr(context, 'couldNotRenewMembership672942', [
            L10n.of(context).error(error),
          ]);
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _discount.removeListener(_update);
    _payment.removeListener(_update);
    _discount.dispose();
    _payment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.all(20),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(TopGymRadius.modal),
    ),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 760,
        maxHeight: MediaQuery.sizeOf(context).height * .9,
      ),
      child:
          FutureBuilder<
            ({Member member, _CatalogData catalog, DateTime start})
          >(
            future: _load,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, color: Colors.redAccent),
                      Text(
                        L10n.tr(context, 'couldNotLoadPricesc2457c', [
                          L10n.of(context).error(snapshot.error),
                        ]),
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          _load = _loadCatalog();
                        }),
                        child: Text(L10n.tr(context, 'retry2e47b5')),
                      ),
                    ],
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const SizedBox(
                  width: 420,
                  height: 260,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              return _body(context, snapshot.data!);
            },
          ),
    ),
  );

  Widget _body(
    BuildContext context,
    ({Member member, _CatalogData catalog, DateTime start}) data,
  ) {
    final catalog = data.catalog;
    _startDate ??= data.start;
    _planId ??= catalog.packages.isEmpty ? null : catalog.packages.first.id;
    final typeOptions = catalog.prices
        .where(
          (p) =>
              p.plan.id == _planId &&
              p.plan.isActive &&
              p.type.isActive &&
              p.price.isActive,
        )
        .toList();
    if (!typeOptions.any((p) => p.type.id == _typeId)) {
      _typeId = typeOptions.isEmpty ? null : typeOptions.first.type.id;
    }
    final entry = typeOptions.where((p) => p.type.id == _typeId).firstOrNull;
    final base = entry?.price.priceMinor;
    final discountInput = _discountType == DiscountType.percent
        ? int.tryParse(_discount.text)
        : _parseMoney(_discount.text);
    int? finalPrice;
    if (base != null && discountInput != null) {
      try {
        finalPrice = discountedPrice(
          listPriceMinor: base,
          type: _discountType,
          discountValue: discountInput,
        );
      } on ArgumentError {
        finalPrice = null;
      }
    }
    final paid = _parseMoney(_payment.text);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 18, 16),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.autorenew_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      L10n.tr(context, 'renewMembershipe83340'),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${data.member.name} • ${data.member.memberCode}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      L10n.tr(context, 'selectAPackageAndDurationEarly188691'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: L10n.tr(context, 'close5bf826'),
                onPressed: _saving ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        if (_saveError case final message?)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(22, 12, 22, 0),
            child: _ErrorBanner(message: message),
          ),
        Expanded(
          child: AbsorbPointer(
            absorbing: _saving,
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(22),
                children: [
                  MemberFormSection(
                    icon: Icons.card_membership_outlined,
                    title: L10n.tr(context, 'membership289feb'),
                    subtitle: L10n.tr(
                      context,
                      'earlyRenewalDatesAreSuggestedAutomaticallydc55cf',
                    ),
                    child: Column(
                      children: [
                        _responsiveRow(context, [
                          _memberRegistrationGuideTarget(
                            id: 'member.renew.package',
                            explanationAr:
                                'اختر باقة نشطة؛ يعرض النموذج أنواع العضوية ذات السعر النشط فقط.',
                            explanationEn:
                                'Choose an active package; the form only presents membership types with an active price.',
                            child: DropdownButtonFormField<String>(
                              key: const ValueKey('member-renew-package'),
                              isExpanded: true,
                              initialValue:
                                  catalog.packages.any((p) => p.id == _planId)
                                  ? _planId
                                  : null,
                              decoration: InputDecoration(
                                labelText: L10n.tr(context, 'package1052fa'),
                              ),
                              items: [
                                for (final p in catalog.packages.where(
                                  (p) => p.isActive,
                                ))
                                  DropdownMenuItem(
                                    value: p.id,
                                    child: Text(p.nameAr),
                                  ),
                              ],
                              onChanged: (v) => setState(() {
                                _planId = v;
                                _typeId = null;
                                if (v != null) {
                                  AssistantWorkflowRuntime.session
                                      .completeEvent(
                                        GuidedWorkflowRegistry.fieldEvent(
                                          'member.subscription.renew',
                                          'package',
                                        ),
                                      );
                                }
                              }),
                              validator: (v) => v == null
                                  ? L10n.tr(
                                      context,
                                      'selectAnActivePackage0e994d',
                                    )
                                  : null,
                            ),
                          ),
                          _memberRegistrationGuideTarget(
                            id: 'member.renew.type',
                            explanationAr:
                                'اختر النوع المتاح للباقة. يحدد المدة والسعر وقاعدة تاريخ الانتهاء.',
                            explanationEn:
                                'Choose a type available for this package. It determines duration, price and expiry-date calculation.',
                            child: DropdownButtonFormField<String>(
                              key: const ValueKey('member-renew-type'),
                              isExpanded: true,
                              initialValue:
                                  typeOptions.any((p) => p.type.id == _typeId)
                                  ? _typeId
                                  : null,
                              decoration: InputDecoration(
                                labelText: L10n.tr(
                                  context,
                                  'membershipType8a3489',
                                ),
                              ),
                              items: [
                                for (final p in typeOptions)
                                  DropdownMenuItem(
                                    value: p.type.id,
                                    child: Text(
                                      '${p.type.nameAr} - ${_duration(p.type)}',
                                    ),
                                  ),
                              ],
                              onChanged: (v) => setState(() {
                                _typeId = v;
                                if (v != null) {
                                  AssistantWorkflowRuntime.session
                                      .completeEvent(
                                        GuidedWorkflowRegistry.fieldEvent(
                                          'member.subscription.renew',
                                          'type',
                                        ),
                                      );
                                }
                              }),
                              validator: (v) => v == null
                                  ? L10n.tr(
                                      context,
                                      'noActivePriceForThisSelection717df9',
                                    )
                                  : null,
                            ),
                          ),
                        ]),
                        const SizedBox(height: 14),
                        _responsiveRow(context, [
                          _memberRegistrationGuideTarget(
                            id: 'member.renew.startDate',
                            explanationAr:
                                'يقترح تاريخ البداية بناءً على العضوية الحالية. تعديله يتطلب صلاحية تغيير تواريخ الاشتراك.',
                            explanationEn:
                                'The suggested start date follows the existing membership. Changing it requires subscription-date permission.',
                            child: _DateField(
                              label: L10n.tr(
                                context,
                                'suggestedStartDatec42851',
                              ),
                              date: _startDate ?? data.start,
                              onTap:
                                  _can(
                                    AppPermissionCatalog
                                        .subscriptionChangeDates,
                                  )
                                  ? () => _chooseDate(
                                      context,
                                      _startDate ?? data.start,
                                      (v) => setState(() => _startDate = v),
                                    )
                                  : () {},
                            ),
                          ),
                          _memberRegistrationGuideTarget(
                            id: 'member.renew.endDate',
                            explanationAr:
                                'تاريخ انتهاء الاشتراك المجدد محسوب من البداية والمدة وفق قواعد التاريخ الحالية.',
                            explanationEn:
                                'The renewed membership end date is derived from its start date and duration under current date rules.',
                            child: MemberFormValueField(
                              label: L10n.tr(context, 'inclusiveEndDate0d2bc7'),
                              value: entry == null
                                  ? '—'
                                  : _date(
                                      membershipEndDateInclusive(
                                        _startDate ?? data.start,
                                        entry.type.durationUnit,
                                        entry.type.durationValue,
                                      ),
                                    ),
                              icon: Icons.event_available_outlined,
                            ),
                          ),
                        ]),
                        if (!_can(AppPermissionCatalog.subscriptionChangeDates))
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                L10n.tr(
                                  context,
                                  'changingARenewalDateRequiresManagerec0950',
                                ),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  MemberFormSection(
                    icon: Icons.payments_outlined,
                    title: L10n.tr(context, 'pricingPayment94d9d7'),
                    subtitle: L10n.tr(
                      context,
                      'pricesComeFromTheCurrentCatalog20dfbb',
                    ),
                    child: Column(
                      children: [
                        _responsiveRow(context, [
                          MemberFormValueField(
                            label: L10n.tr(context, 'basePrice3b1bd6'),
                            value: base == null ? '—' : _money(base),
                            icon: Icons.sell_outlined,
                          ),
                          DropdownButtonFormField<DiscountType?>(
                            isExpanded: true,
                            initialValue: _discountType,
                            decoration: InputDecoration(
                              labelText: L10n.tr(context, 'discountType4941cb'),
                            ),
                            items: [
                              DropdownMenuItem<DiscountType?>(
                                value: null,
                                child: Text(
                                  L10n.tr(context, 'noDiscount575b30'),
                                ),
                              ),
                              DropdownMenuItem<DiscountType?>(
                                value: DiscountType.amount,
                                child: Text(
                                  L10n.tr(context, 'fixedAmount98046a'),
                                ),
                              ),
                              DropdownMenuItem<DiscountType?>(
                                value: DiscountType.percent,
                                child: Text(
                                  L10n.tr(context, 'percentage90227f'),
                                ),
                              ),
                            ],
                            onChanged:
                                _can(AppPermissionCatalog.membersDiscount)
                                ? (v) => setState(() {
                                    _discountType = v;
                                    _discount.text = '0';
                                  })
                                : null,
                          ),
                        ]),
                        const SizedBox(height: 12),
                        _responsiveRow(context, [
                          TextFormField(
                            controller: _discount,
                            enabled:
                                _can(AppPermissionCatalog.membersDiscount) &&
                                _discountType != null,
                            keyboardType: TextInputType.number,
                            inputFormatters:
                                _discountType == DiscountType.amount
                                ? const [CurrencyInputFormatter()]
                                : const [],
                            decoration: InputDecoration(
                              labelText: _discountType == DiscountType.percent
                                  ? L10n.tr(context, 'discountd74dc3')
                                  : L10n.tr(context, 'discountEgp766ee7'),
                            ),
                            validator: (v) {
                              if (_discountType == null) return null;
                              final n = _discountType == DiscountType.percent
                                  ? int.tryParse(v ?? '')
                                  : _parseMoney(v ?? '');
                              if (n == null || n < 0) {
                                return L10n.tr(context, 'invalidValuecd079d');
                              }
                              if (_discountType == DiscountType.percent &&
                                  n > 100) {
                                return L10n.tr(
                                  context,
                                  'percentageCannotExceed242ee4',
                                );
                              }
                              if (_discountType == DiscountType.amount &&
                                  base != null &&
                                  n > base) {
                                return L10n.tr(
                                  context,
                                  'discountExceedsThePriceb9e575',
                                );
                              }
                              return null;
                            },
                          ),
                          MemberFormValueField(
                            label: L10n.tr(context, 'priceAfterDiscount5640e8'),
                            value: finalPrice == null
                                ? L10n.tr(context, 'invalided30af')
                                : _money(finalPrice),
                            icon: Icons.calculate_outlined,
                            emphasize: true,
                          ),
                        ]),
                        const SizedBox(height: 12),
                        _responsiveRow(context, [
                          TextFormField(
                            controller: _payment,
                            enabled: _can(AppPermissionCatalog.membersPayment),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: const [CurrencyInputFormatter()],
                            decoration: InputDecoration(
                              labelText: L10n.tr(
                                context,
                                'amountPaidEgp7bf7bc',
                              ),
                              helperText: L10n.tr(
                                context,
                                'zeroDoesNotCreateAPayment2062c7',
                              ),
                            ),
                            validator: (v) {
                              final n = _parseMoney(v ?? '');
                              if (n == null || n < 0) {
                                return L10n.tr(
                                  context,
                                  'enterAValidAmount2d9235',
                                );
                              }
                              if (finalPrice != null && n > finalPrice) {
                                return L10n.tr(
                                  context,
                                  'paymentExceedsTheFinalAmounta644ed',
                                );
                              }
                              return null;
                            },
                          ),
                          MemberFormValueField(
                            label: L10n.tr(context, 'balance557f73'),
                            value:
                                finalPrice == null ||
                                    paid == null ||
                                    paid > finalPrice
                                ? '—'
                                : _money(finalPrice - paid),
                            icon: Icons.account_balance_outlined,
                          ),
                        ]),
                        if ((paid ?? 0) > 0) ...[
                          const SizedBox(height: 12),
                          _responsiveRow(context, [
                            DropdownButtonFormField<PaymentMethod>(
                              isExpanded: true,
                              initialValue: _method,
                              decoration: InputDecoration(
                                labelText: L10n.tr(
                                  context,
                                  'paymentMethod8f5474',
                                ),
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: PaymentMethod.cash,
                                  child: Text(L10n.tr(context, 'cashbaaa80')),
                                ),
                                DropdownMenuItem(
                                  value: PaymentMethod.transfer,
                                  child: Text(
                                    L10n.tr(context, 'transfer0326e4'),
                                  ),
                                ),
                              ],
                              onChanged:
                                  _can(AppPermissionCatalog.membersPayment)
                                  ? (v) => setState(() => _method = v)
                                  : null,
                              validator: (v) => (paid ?? 0) > 0 && v == null
                                  ? L10n.tr(
                                      context,
                                      'selectPaymentMethodc073b7',
                                    )
                                  : null,
                            ),
                            _DateField(
                              label: L10n.tr(context, 'collectionDateb9239c'),
                              date: _collectionDate ?? _today,
                              onTap: () => _chooseDate(
                                context,
                                _collectionDate ?? _today,
                                (v) => setState(() => _collectionDate = v),
                              ),
                            ),
                          ]),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 18),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: Theme.of(context).dividerColor),
            ),
          ),
          child: Row(
            children: [
              TextButton(
                onPressed: _saving ? null : () => Navigator.pop(context),
                child: Text(L10n.tr(context, 'cancele776b0')),
              ),
              const Spacer(),
              _memberRegistrationGuideTarget(
                id: 'member.renew.save',
                explanationAr:
                    'يراجع الحقول ويعيد مسودة التجديد إلى العملية المستدعية؛ يُحفظ الاشتراك بعد ذلك عبر المستودع الحالي.',
                explanationEn:
                    'Validates the form and returns a renewal draft to the caller; the caller then saves the subscription through the existing repository.',
                child: FilledButton.icon(
                  key: const ValueKey('member-renew-save'),
                  onPressed: _saving
                      ? null
                      : () {
                          if (!_formKey.currentState!.validate() ||
                              entry == null ||
                              finalPrice == null ||
                              paid == null ||
                              paid > finalPrice) {
                            return;
                          }
                          final discountValue =
                              _discountType == DiscountType.percent
                              ? int.parse(_discount.text)
                              : _discountType == DiscountType.amount
                              ? _parseMoney(_discount.text)!
                              : 0;
                          _saveDraft(
                            SubscriptionDraft(
                              planCode: entry.plan.code,
                              typeCode: entry.type.code,
                              defaultStartDate: data.start,
                              startDate: _startDate ?? data.start,
                              discountType: _discountType,
                              discountValue: discountValue,
                              initialPaymentMinor: paid,
                              paymentMethod: paid == 0 ? null : _method,
                              collectedAt: paid == 0
                                  ? null
                                  : _collectionDate ?? _today,
                            ),
                          );
                        },
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(L10n.tr(context, 'saveRenewal1d3bb2')),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _chooseDate(
    BuildContext context,
    DateTime initial,
    ValueChanged<DateTime> picked,
  ) async {
    final value = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (value != null) picked(dateOnly(value));
  }

  Widget _responsiveRow(BuildContext context, List<Widget> children) =>
      LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth < 600
            ? Column(
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    children[i],
                  ],
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(child: children[i]),
                  ],
                ],
              ),
      );
}
