import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/local/app_database.dart';
import '../data/repositories/gym_repository.dart';
import '../domain/business_clock.dart';
import '../features/settings/domain/system_settings.dart';
import '../features/branches/domain/branch_constants.dart';
import '../domain/calendar_rules.dart';
import '../domain/money_rules.dart';
import '../domain/phone_validation_service.dart';
import '../security/app_permission_catalog.dart';
import 'member_registration_dialog.dart';
import 'navigation/app_route_registry.dart';
import 'navigation/navigation_service.dart';
import 'navigation/guided_workflow_engine.dart';
import 'subscription_correction_dialog.dart';
import 'widgets/member_management_components.dart';
import 'widgets/member_finance_form.dart';
import 'providers.dart';
import 'theme/top_gym_motion.dart';
import 'services/logic_fit_print_service.dart';
import 'widgets/compact_filter_tabs.dart';
import 'widgets/member_form_components.dart';
import 'widgets/member_index_table.dart';
import 'widgets/member_photo_picker.dart';
import 'widgets/user_avatar.dart';
import 'services/member_photo_storage.dart';
import 'widgets/top_gym_text_form_field.dart';
import 'widgets/workspace_list_toolbar.dart';
import 'widgets/workspace_page_heading.dart';
import 'widgets/top_gym_notification.dart';
import 'widgets/phone_input_formatter.dart';
import 'theme/top_gym_theme.dart';
import '../design_system/formatters/top_gym_display_format.dart';
import 'localization/top_gym_text.dart';

Widget _memberGuideTarget({
  required String id,
  required String explanationAr,
  required String explanationEn,
  required Widget child,
  bool passThroughInExplainMode = false,
}) => GuideTarget(
  id: id,
  route: AppRouteId.members,
  explanationAr: explanationAr,
  explanationEn: explanationEn,
  passThroughInExplainMode: passThroughInExplainMode,
  child: child,
);

void _memberEditFieldEvent(String field, bool valid) {
  if (!valid) return;
  AssistantWorkflowRuntime.session.completeEvent(
    GuidedWorkflowRegistry.fieldEvent('member.profile.edit', field),
  );
}

void _cancelAbandonedMemberWorkflow(String workflowId) {
  final session = AssistantWorkflowRuntime.session;
  if (session.workflow?.id == workflowId && !session.completed) {
    // The target form/dialog has been dismissed. End the guide so its overlay
    // cannot continue pointing at controls that are no longer on screen.
    session.cancel();
  }
}

final memberSummariesProvider =
    FutureProvider.family<List<MemberSummary>, DateTime>(
      (ref, day) => ref
          .watch(gymRepositoryProvider)
          .listMemberSummaries(businessDate: day, includeArchived: true),
    );

class MembersScreen extends ConsumerStatefulWidget {
  const MembersScreen({
    super.key,
    required this.actorId,
    required this.canManageFinance,
    required this.permissions,
    required this.onRefresh,
    this.filterRequest = 0,
    this.requestedFilter = 'all',
    this.defaultPageSize = 5,
    this.assistantRecordSelection,
  });
  final String actorId;
  final bool canManageFinance;
  final Set<String> permissions;
  final VoidCallback onRefresh;
  final int filterRequest;
  final String requestedFilter;
  final int defaultPageSize;
  final AssistantRecordSelection? assistantRecordSelection;

  @override
  ConsumerState<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends ConsumerState<MembersScreen> {
  final _search = TextEditingController();
  String _status = 'all';
  String _sectionFilter = 'all';
  bool _showSectionFilters = false;
  String _sort = 'name';
  int _page = 0;
  int _pageSize = 5;
  int? _handledAssistantRecordRequest;

  bool _can(String code) => widget.permissions.contains(code);

  @override
  void initState() {
    super.initState();
    _pageSize = const {5, 10, 25, 50}.contains(widget.defaultPageSize)
        ? widget.defaultPageSize
        : 5;
  }

  @override
  void didUpdateWidget(covariant MembersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.defaultPageSize != widget.defaultPageSize &&
        const {5, 10, 25, 50}.contains(widget.defaultPageSize)) {
      _pageSize = widget.defaultPageSize;
      _page = 0;
    }
    if (oldWidget.filterRequest != widget.filterRequest) {
      _status = widget.requestedFilter;
      _page = 0;
    }
  }

  void _openAssistantMemberIfReady() {
    final selection = widget.assistantRecordSelection;
    if (selection == null ||
        !{'member', 'subscription'}.contains(selection.entityType) ||
        selection.requestId == _handledAssistantRecordRequest) {
      return;
    }
    _handledAssistantRecordRequest = selection.requestId;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (!_can(AppPermissionCatalog.membersDetails)) {
        TopGymNotification.show(
          context,
          Localizations.localeOf(context).languageCode == 'en'
              ? 'You do not have permission to view this member.'
              : L10n.t('youDoNotHavePermissionTo4b5487'),
          type: TopGymNotificationType.info,
        );
        return;
      }
      final clock = ref.read(businessClockProvider);
      MemberSummary? row;
      try {
        final repository = ref.read(gymRepositoryProvider);
        final isSubscription = selection.entityType == 'subscription';
        final memberId = isSubscription
            ? selection.parentId == null
                  ? null
                  : await repository.memberIdForAssistantSubscription(
                      subscriptionId: selection.id,
                      expectedMemberId: selection.parentId!,
                      actor: widget.actorId,
                    )
            : selection.id;
        if (memberId == null) {
          if (!mounted) return;
          TopGymNotification.show(
            context,
            Localizations.localeOf(context).languageCode == 'en'
                ? 'This subscription is unavailable in the current branch.'
                : 'الاشتراك غير متاح في الفرع الحالي.',
            type: TopGymNotificationType.info,
          );
          return;
        }
        row = await repository.getMemberSummaryById(
          memberId: memberId,
          actor: widget.actorId,
          businessDate: dateOnly(clock.cairoDate(clock.nowUtc())),
          nowUtc: clock.nowUtc(),
        );
      } catch (error) {
        debugPrint(
          'Unable to load assistant-selected member (${error.runtimeType}).',
        );
        if (!mounted) return;
        TopGymNotification.show(
          context,
          L10n.t('couldNotLoadMemberHistory1a705b'),
          type: TopGymNotificationType.error,
        );
        return;
      }
      if (!mounted) return;
      if (row == null) {
        TopGymNotification.show(
          context,
          Localizations.localeOf(context).languageCode == 'en'
              ? 'This member is unavailable in the current branch.'
              : 'العضو غير موجود أو غير متاح في الفرع الحالي.',
          type: TopGymNotificationType.info,
        );
        return;
      }
      final isSubscription = selection.entityType == 'subscription';
      _details(
        row,
        initialTabIndex: isSubscription ? 1 : 0,
        highlightSubscriptionId: isSubscription ? selection.id : null,
      );
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clock = ref.watch(businessClockProvider);
    ref.listen(branchSessionProvider, (previous, next) {
      if (previous?.activeBranchId != next.activeBranchId) {
        setState(() {
          _sectionFilter = 'all';
          _page = 0;
        });
      }
    });
    final branchId =
        ref.watch(branchSessionProvider).activeBranchId ??
        BranchBootstrap.mainId;
    final branchSections =
        ref.watch(branchSectionsProvider(branchId)).asData?.value ??
        const <BranchSection>[];
    final rows = ref.watch(
      memberSummariesProvider(dateOnly(clock.cairoDate(clock.nowUtc()))),
    );
    _openAssistantMemberIfReady();
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 900;
          final horizontalPadding = compact ? 14.0 : 24.0;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              compact ? 14 : 22,
              horizontalPadding,
              compact ? 12 : 18,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WorkspacePageHeading(
                  dense: true,
                  title: L10n.tr(context, 'members456389'),
                  titleKey: const ValueKey('page-title-members'),
                  subtitle: L10n.tr(
                    context,
                    'memberProfilesMembershipsAndFinancialHistorye154b2',
                  ),
                  actions: [
                    if (_can(AppPermissionCatalog.membersCreate) &&
                        _can(AppPermissionCatalog.subscriptionCreate))
                      GuideTarget(
                        id: 'members.add',
                        route: AppRouteId.members,
                        explanationAr:
                            'يفتح نموذج التسجيل الحالي الذي ينشئ ملف العضو واشتراكًا أوليًا مسعّرًا في العملية نفسها.',
                        explanationEn:
                            'Opens the current registration form, which creates the member profile and initial priced subscription together.',
                        child: WorkspaceAddButton(
                          key: const ValueKey('members-add-button'),
                          onPressed: () => _addMember(),
                          icon: Icons.person_add_alt_1,
                          label: L10n.tr(context, 'addMember37be3b'),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: compact ? 14 : 18),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight:
                        constraints.maxHeight *
                        (constraints.maxHeight < 600 ? .28 : .4),
                  ),
                  child: SingleChildScrollView(
                    child: WorkspaceListToolbar(
                      key: const ValueKey('members-list-toolbar'),
                      child: LayoutBuilder(
                        builder: (context, toolbarConstraints) {
                          final width = toolbarConstraints.maxWidth;
                          final searchWidth = width < 650
                              ? width
                              : (width - 460).clamp(240.0, 560.0);
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                spacing: 12,
                                runSpacing: 10,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  SizedBox(
                                    width: searchWidth,
                                    child: _memberGuideTarget(
                                      id: 'members.search',
                                      explanationAr:
                                          'ابحث بالاسم أو الهاتف أو كود العضوية. تتأثر النتائج بالفلاتر والفرع الحالي.',
                                      explanationEn:
                                          'Search by member name, phone or membership code. Results follow the current filters and branch.',
                                      child: TextField(
                                        key: const Key('members-search'),
                                        controller: _search,
                                        onChanged: (_) =>
                                            setState(() => _page = 0),
                                        decoration: InputDecoration(
                                          prefixIcon: Icon(Icons.search),
                                          hintText: topGymKnownText(
                                            context,
                                            L10n.tr(
                                              context,
                                              'namePhoneOrMemberCode89031f',
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  _memberGuideTarget(
                                    id: 'members.sort',
                                    explanationAr:
                                        'رتّب القائمة حسب الاسم أو الأحدث أو تاريخ الانتهاء أو الرصيد المستحق.',
                                    explanationEn:
                                        'Sort by name, newest registration, membership expiry or outstanding balance.',
                                    child: CompactFilterTabs<String>(
                                      key: const ValueKey('members-sort-tabs'),
                                      selectedValue: _sort,
                                      onChanged: (value) => setState(() {
                                        _sort = value;
                                        _page = 0;
                                      }),
                                      options: [
                                        FilterTabOption(
                                          value: 'name',
                                          label: L10n.tr(context, 'name0a9249'),
                                        ),
                                        FilterTabOption(
                                          value: 'newest',
                                          label: L10n.tr(
                                            context,
                                            'newest362995',
                                          ),
                                        ),
                                        FilterTabOption(
                                          value: 'expiry',
                                          label: L10n.tr(
                                            context,
                                            'expiry653f67',
                                          ),
                                        ),
                                        FilterTabOption(
                                          value: 'balance',
                                          label: L10n.tr(
                                            context,
                                            'balance557f73',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  _memberGuideTarget(
                                    id: 'members.pageSize',
                                    explanationAr:
                                        'حدّد عدد صفوف الأعضاء الظاهرة في الصفحة؛ لا يغيّر ذلك السجلات.',
                                    explanationEn:
                                        'Choose how many member rows appear per page; this does not change records.',
                                    child: SizedBox(
                                      width: 125,
                                      child: DropdownButtonFormField<int>(
                                        key: const ValueKey(
                                          'members-page-size-tabs',
                                        ),
                                        initialValue: _pageSize,
                                        isExpanded: true,
                                        decoration: InputDecoration(
                                          labelText: topGymKnownText(
                                            context,
                                            L10n.tr(
                                              context,
                                              'rowsPerPage702170',
                                            ),
                                          ),
                                          isDense: true,
                                        ),
                                        items: const [
                                          DropdownMenuItem(
                                            value: 5,
                                            child: Text('5'),
                                          ),
                                          DropdownMenuItem(
                                            value: 10,
                                            child: Text('10'),
                                          ),
                                          DropdownMenuItem(
                                            value: 25,
                                            child: Text('25'),
                                          ),
                                          DropdownMenuItem(
                                            value: 50,
                                            child: Text('50'),
                                          ),
                                        ],
                                        onChanged: (value) {
                                          if (value == null) return;
                                          setState(() {
                                            _pageSize = value;
                                            _page = 0;
                                          });
                                        },
                                      ),
                                    ),
                                  ),
                                  _memberGuideTarget(
                                    id: 'members.refresh',
                                    explanationAr:
                                        'أعد تحميل بيانات الأعضاء من مصدرها الحالي.',
                                    explanationEn:
                                        'Reload member data from the current source.',
                                    child: IconButton(
                                      tooltip: topGymKnownText(
                                        context,
                                        L10n.tr(context, 'refresh4309a7'),
                                      ),
                                      onPressed: widget.onRefresh,
                                      icon: const Icon(Icons.refresh),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: _memberGuideTarget(
                                      id: 'members.filter.status',
                                      explanationAr:
                                          'اعرض الأعضاء حسب حالة الملف أو الاشتراك كما تُحسبها القائمة الحالية.',
                                      explanationEn:
                                          'Filter members by the profile or subscription status used by this list.',
                                      child: CompactFilterTabs<String>(
                                        key: const Key('member-status-filters'),
                                        selectedValue: _status,
                                        onChanged: (value) => setState(() {
                                          _status = value;
                                          _page = 0;
                                        }),
                                        options: [
                                          FilterTabOption(
                                            value: 'all',
                                            label: L10n.tr(
                                              context,
                                              'all11fdef',
                                            ),
                                          ),
                                          FilterTabOption(
                                            value: 'active',
                                            label: L10n.tr(
                                              context,
                                              'activeb05e63',
                                            ),
                                          ),
                                          FilterTabOption(
                                            value: 'expired',
                                            label: L10n.tr(
                                              context,
                                              'expired11207a',
                                            ),
                                          ),
                                          FilterTabOption(
                                            value: 'expiring',
                                            label: L10n.tr(
                                              context,
                                              'expiringSoon0795b5',
                                            ),
                                          ),
                                          FilterTabOption(
                                            value: 'frozen',
                                            label: L10n.tr(
                                              context,
                                              'frozenb8f852',
                                            ),
                                          ),
                                          FilterTabOption(
                                            value: 'unsubscribed',
                                            label: L10n.tr(
                                              context,
                                              'noActiveMembership820349',
                                            ),
                                          ),
                                          FilterTabOption(
                                            value: 'archived',
                                            label: L10n.tr(
                                              context,
                                              'archivedMembersace474',
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (branchSections.isNotEmpty)
                                    _memberGuideTarget(
                                      id: 'members.filter.section.toggle',
                                      explanationAr:
                                          'أظهر أو أخفِ تصفية الأعضاء حسب القسم أو غير المصنفين.',
                                      explanationEn:
                                          'Show or hide filters for a section or unassigned members.',
                                      child: IconButton(
                                        key: const Key(
                                          'member-section-filter-toggle',
                                        ),
                                        tooltip: L10n.tr(
                                          context,
                                          'filterBySectioneebc53',
                                        ),
                                        isSelected:
                                            _showSectionFilters ||
                                            _sectionFilter != 'all',
                                        onPressed: () => setState(
                                          () => _showSectionFilters =
                                              !_showSectionFilters,
                                        ),
                                        icon: const Icon(
                                          Icons.filter_alt_outlined,
                                        ),
                                        selectedIcon: const Icon(
                                          Icons.filter_alt,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              if (branchSections.isNotEmpty &&
                                  _showSectionFilters) ...[
                                const SizedBox(height: 8),
                                _memberGuideTarget(
                                  id: 'members.filter.section',
                                  explanationAr:
                                      'قلّص النتائج إلى القسم المحدد أو الأعضاء غير المصنفين.',
                                  explanationEn:
                                      'Limit results to the selected section or members without a section.',
                                  child: CompactFilterTabs<String>(
                                    key: const Key('member-section-filters'),
                                    selectedValue: _sectionFilter,
                                    onChanged: (value) => setState(() {
                                      _sectionFilter = value;
                                      _page = 0;
                                    }),
                                    options: [
                                      FilterTabOption(
                                        value: 'all',
                                        label: L10n.tr(
                                          context,
                                          'allSectionsdec9dc',
                                        ),
                                      ),
                                      FilterTabOption(
                                        value: 'unassigned',
                                        label: L10n.tr(
                                          context,
                                          'unclassified3c6aa5',
                                        ),
                                      ),
                                      for (final section in branchSections)
                                        FilterTabOption(
                                          value: section.id,
                                          label: switch (section.code) {
                                            'men' => L10n.tr(
                                              context,
                                              'menfa2c36',
                                            ),
                                            'women' => L10n.tr(
                                              context,
                                              'women73bf44',
                                            ),
                                            'mixed' => L10n.tr(
                                              context,
                                              'mixed16bce1',
                                            ),
                                            _ => section.code,
                                          },
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
                SizedBox(height: compact ? 10 : 12),
                Expanded(
                  child: Card(
                    key: const ValueKey('members-table-surface'),
                    clipBehavior: Clip.antiAlias,
                    child: rows.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) => _EmptyPanel(
                        icon: Icons.error_outline,
                        title: L10n.tr(context, 'couldNotLoadMembers74a7cf'),
                        detail: '$e',
                        action: TextButton.icon(
                          onPressed: widget.onRefresh,
                          icon: const Icon(Icons.refresh),
                          label: Text(L10n.tr(context, 'retry2e47b5')),
                        ),
                      ),
                      data: (all) {
                        final query = _normalize(_search.text);
                        final filtered = all
                            .where(
                              (r) =>
                                  (_status == 'all'
                                      ? r.status != 'archived'
                                      : r.status == _status) &&
                                  _normalize(
                                    '${r.member.name} ${r.member.phone} ${r.member.memberCode}',
                                  ).contains(query) &&
                                  (_sectionFilter == 'all'
                                      ? true
                                      : _sectionFilter == 'unassigned'
                                      ? r.member.sectionId == null
                                      : r.member.sectionId == _sectionFilter),
                            )
                            .toList();
                        filtered.sort(
                          (a, b) => switch (_sort) {
                            'newest' => b.member.createdAt.compareTo(
                              a.member.createdAt,
                            ),
                            'expiry' =>
                              (a.latestSubscription?.endDateInclusive ??
                                      DateTime(9999))
                                  .compareTo(
                                    b.latestSubscription?.endDateInclusive ??
                                        DateTime(9999),
                                  ),
                            'balance' => b.outstandingMinor.compareTo(
                              a.outstandingMinor,
                            ),
                            _ => a.member.name.toLowerCase().compareTo(
                              b.member.name.toLowerCase(),
                            ),
                          },
                        );
                        if (filtered.isEmpty) {
                          return _EmptyPanel(
                            icon: Icons.groups_outlined,
                            title: query.isEmpty
                                ? L10n.tr(context, 'noMembersYet0302a9')
                                : L10n.tr(context, 'noResults02c3f5'),
                            detail: query.isEmpty
                                ? L10n.tr(
                                    context,
                                    'addTheFirstMemberToStart3f27f8',
                                  )
                                : L10n.tr(
                                    context,
                                    'adjustTheSearchOrFiltersceddcb',
                                  ),
                          );
                        }
                        final pageCount = (filtered.length / _pageSize).ceil();
                        final currentPage = _page.clamp(0, pageCount - 1);
                        final pageRows = filtered
                            .skip(currentPage * _pageSize)
                            .take(_pageSize)
                            .toList();
                        return Column(
                          children: [
                            Expanded(
                              child: _memberGuideTarget(
                                id: 'members.list',
                                passThroughInExplainMode: true,
                                explanationAr:
                                    'قائمة الأعضاء والبيانات المختصرة وإجراءات كل سجل؛ تظهر التفاصيل حسب صلاحيتك.',
                                explanationEn:
                                    'Member rows, summary data and per-record actions; details are available according to permission.',
                                child: MemberIndexTable(
                                  rows: pageRows,
                                  businessDate: dateOnly(
                                    clock.cairoDate(clock.nowUtc()),
                                  ),
                                  onOpen: _details,
                                  actions: _rowQuickActions,
                                  statusBadge: (status) =>
                                      _StatusTag(status: status),
                                ),
                              ),
                            ),
                            const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    L10n.tr(context, 'showingOfMembersbec703', [
                                      currentPage * _pageSize + 1,
                                      currentPage * _pageSize + pageRows.length,
                                      filtered.length,
                                    ]),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    tooltip: L10n.tr(context, 'previousf533eb'),
                                    onPressed: currentPage > 0
                                        ? () => setState(() => _page--)
                                        : null,
                                    icon: const Icon(Icons.chevron_right),
                                  ),
                                  Text(
                                    '${TopGymDisplayFormat.number(currentPage + 1)} / ${TopGymDisplayFormat.number(pageCount)}',
                                  ),
                                  IconButton(
                                    tooltip: L10n.tr(context, 'next2fa619'),
                                    onPressed: currentPage + 1 < pageCount
                                        ? () => setState(() => _page++)
                                        : null,
                                    icon: const Icon(Icons.chevron_left),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _addMember() async {
    if (!_can(AppPermissionCatalog.membersCreate) ||
        !_can(AppPermissionCatalog.subscriptionCreate)) {
      return;
    }
    AssistantWorkflowRuntime.session.completeEvent('member.registration.open');
    final clock = ref.read(businessClockProvider);
    final result = await showMemberRegistrationDialog(
      context,
      repository: ref.read(gymRepositoryProvider),
      actorId: widget.actorId,
      canManageFinance: widget.canManageFinance,
      permissions: widget.permissions,
      clock: clock,
    );
    if (result != null) {
      AssistantWorkflowRuntime.session.completeEvent(
        'member.registration.saved',
      );
      widget.onRefresh();
      _toast(L10n.t('memberRegistered936ee9', [result.memberCode]));
    }
  }

  Widget _rowQuickActions(MemberSummary row) {
    final profileAvailable = row.status != 'archived';
    final canRenew =
        _can(AppPermissionCatalog.membersRenew) && profileAvailable;
    final freezeReason = !_can(AppPermissionCatalog.membersFreeze)
        ? L10n.t('youDoNotHavePermissionTo4b5487')
        : !profileAvailable
        ? L10n.t('restoreTheMemberBeforeEditingTheir1bf9fe')
        : row.status == 'frozen'
        ? L10n.t('membershipIsAlreadyFrozen537658')
        : row.currentSubscription == null
        ? L10n.t('noActiveMembershipToFreezef9b9dc')
        : row.freezesUsed >= 3
        ? L10n.t('allThreeLifetimeFreezesHaveBeen1cc14e')
        : null;
    final renewReason = !_can(AppPermissionCatalog.membersRenew)
        ? L10n.t('youDoNotHavePermissionTo8d5ec0')
        : profileAvailable
        ? null
        : L10n.t('restoreTheMemberBeforeRenewing36d1b1');
    return SizedBox(
      width: 158,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_can(AppPermissionCatalog.membersRenew))
            _memberGuideTarget(
              id: 'members.row.action.renew:${row.member.id}',
              explanationAr:
                  'يفتح تجديد اشتراك العضو المحدد؛ يتطلب صلاحية التجديد ويُحفظ عبر خدمة الاشتراكات الحالية.',
              explanationEn:
                  'Opens renewal for this member; renewal permission is required and the existing subscription service performs the save.',
              child: _MemberRowIconButton(
                key: Key('member-renew-${row.member.id}'),
                icon: Icons.refresh_rounded,
                tooltip: L10n.t('renewMembershipe83340'),
                disabledReason: renewReason,
                onPressed: canRenew ? () => _renew(row) : null,
              ),
            ),
          if (_can(AppPermissionCatalog.membersFreeze))
            _memberGuideTarget(
              id: 'members.row.action.freeze:${row.member.id}',
              explanationAr:
                  'يفتح تجميد الاشتراك النشط عند الأهلية. تُراجع مدة التجميد والتأكيد قبل حفظه.',
              explanationEn:
                  'Opens the freeze flow when the member is eligible. Dates and confirmation are reviewed before saving.',
              child: _MemberRowIconButton(
                key: Key('member-freeze-${row.member.id}'),
                icon: Icons.ac_unit_rounded,
                tooltip: L10n.t('freezeMembershipc95008'),
                disabledReason: freezeReason,
                onPressed: freezeReason == null
                    ? () => _freezeFromIndex(row)
                    : null,
              ),
            ),
          if (_can(AppPermissionCatalog.membersDetails))
            _MemberRowIconButton(
              key: Key('member-details-${row.member.id}'),
              icon: Icons.visibility_outlined,
              tooltip: L10n.t('viewMemberDetails693118'),
              onPressed: () => _details(row),
            ),
          if (_moreActions(row).isNotEmpty)
            PopupMenuButton<String>(
              key: Key('member-more-${row.member.id}'),
              tooltip: L10n.t('moreActions937dc2'),
              onSelected: (action) => _action(action, row),
              itemBuilder: (_) => _moreActions(row),
              icon: const Icon(Icons.more_horiz),
              iconSize: 19,
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                minimumSize: const Size.square(36),
                maximumSize: const Size.square(36),
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<PopupMenuEntry<String>> _moreActions(MemberSummary row) => [
    if (_can(AppPermissionCatalog.membersDetails))
      PopupMenuItem(
        value: 'history',
        child: Text(L10n.t('viewMemberTransactionHistory2e1273')),
      ),
    if (_can(AppPermissionCatalog.membersQr))
      PopupMenuItem(value: 'qr', child: Text(L10n.t('viewQrCode2fc999'))),
    if (_can(AppPermissionCatalog.membersPrint) &&
        row.latestSubscription != null)
      PopupMenuItem(
        value: 'print',
        child: Text(L10n.t('printMembershipb89a96')),
      ),
    if (row.status != 'archived' &&
        (_can(AppPermissionCatalog.attendanceCheckIn) ||
            _can(AppPermissionCatalog.attendanceCheckOut)))
      PopupMenuItem(value: 'attendance', child: Text(L10n.t('checkIn766900'))),
    if (row.status != 'archived' &&
        [
          _can(AppPermissionCatalog.membersEdit),
          _can(AppPermissionCatalog.branchesClassify),
          _can(AppPermissionCatalog.membersPayment),
          _can(AppPermissionCatalog.membersRefund),
          _can(AppPermissionCatalog.membersSubscriptionCancel),
          _can(AppPermissionCatalog.membersSubscriptionRestore),
          _can(AppPermissionCatalog.membersFreeze),
          _can(AppPermissionCatalog.membersArchive),
        ].any((allowed) => allowed))
      const PopupMenuDivider(),
    if (_can(AppPermissionCatalog.membersEdit) && row.status != 'archived')
      PopupMenuItem(
        value: 'edit',
        child: _memberGuideTarget(
          id: 'members.row.action.edit:${row.member.id}',
          explanationAr:
              'يفتح نموذج تعديل ملف هذا العضو؛ وتبقى بيانات الاشتراك والحساب المالي خاضعة لقواعدها وصلاحياتها.',
          explanationEn:
              'Opens this member’s profile editor; subscription and financial records keep their own rules and permissions.',
          child: Text(L10n.t('editMemberDetails08651b')),
        ),
      ),
    if (_can(AppPermissionCatalog.branchesClassify) && row.status != 'archived')
      PopupMenuItem(
        value: 'member_section',
        child: Text(L10n.t('assignMemberSectionf6ee7b')),
      ),
    if (_can(AppPermissionCatalog.membersPayment) &&
        row.status != 'archived' &&
        row.outstandingMinor > 0)
      PopupMenuItem(
        value: 'payment',
        child: _memberGuideTarget(
          id: 'members.row.action.payment:${row.member.id}',
          explanationAr:
              'يفتح اختيار اشتراك العضو ثم تسجيل مبلغ التحصيل وطريقته وتاريخه.',
          explanationEn:
              'Opens subscription selection followed by payment amount, method and collection date entry.',
          child: Text(L10n.t('recordPayment6c3708')),
        ),
      ),
    if (_can(AppPermissionCatalog.membersRefund) &&
        row.status != 'archived' &&
        row.paidMinor > 0)
      PopupMenuItem(
        value: 'refund',
        child: Text(L10n.t('reviewPaymentsRefundf12530')),
      ),
    if (_can(AppPermissionCatalog.membersSubscriptionCancel) &&
        row.currentSubscription != null &&
        row.status != 'archived')
      PopupMenuItem(
        value: 'cancel_subscription',
        child: _memberGuideTarget(
          id: 'members.row.action.cancelSubscription:${row.member.id}',
          explanationAr:
              'يفتح إلغاء الاشتراك الحالي مع طلب سبب. يحتفظ النظام بسجل الدفعات.',
          explanationEn:
              'Opens cancellation for the current subscription and requires a reason. Payment history is retained.',
          child: Text(L10n.t('cancelCurrentMembershipc7efa7')),
        ),
      ),
    if (_can(AppPermissionCatalog.membersSubscriptionRestore) &&
        row.latestSubscription?.status == 'cancelled' &&
        row.status != 'archived')
      PopupMenuItem(
        value: 'restore_subscription',
        child: _memberGuideTarget(
          id: 'members.row.action.restoreSubscription:${row.member.id}',
          explanationAr:
              'يعيد الاشتراك الملغى وفق التأكيد والصلاحيات الحالية، من دون إنشاء دفعات جديدة.',
          explanationEn:
              'Restores the cancelled subscription under current confirmation and permission rules without creating new payments.',
          child: Text(L10n.t('restoreCancelledMembershipd51b6a')),
        ),
      ),
    if (_can(AppPermissionCatalog.membersFreeze) && row.status == 'frozen')
      PopupMenuItem(
        value: 'resume_freeze',
        child: Text(L10n.t('reviewResumeFreezef2457c')),
      ),
    if (_can(AppPermissionCatalog.membersArchive) && row.status != 'archived')
      PopupMenuItem(
        value: 'archive',
        child: Text(L10n.t('deleteMemberRecoverable25de57')),
      ),
    if (_can(AppPermissionCatalog.membersRestore) && row.status == 'archived')
      PopupMenuItem(
        value: 'restore',
        child: Text(L10n.t('restoreMember49af83')),
      ),
  ];

  Future<void> _freezeFromIndex(MemberSummary row) async {
    if (!_can(AppPermissionCatalog.membersFreeze)) return;
    try {
      final repository = ref.read(gymRepositoryProvider);
      final details = await repository.getMemberDetails(
        memberId: row.member.id,
        actor: widget.actorId,
      );
      if (!mounted) return;
      final saved = await _showFreezeWorkflow(
        context,
        repository: repository,
        details: details,
        subscription: row.currentSubscription,
        actorId: widget.actorId,
        clock: ref.read(businessClockProvider),
      );
      if (saved && mounted) {
        widget.onRefresh();
        _toast(L10n.t('membershipFreezeRecorded0d4c0a'));
      } else {
        _cancelAbandonedMemberWorkflow('member.subscription.freeze');
      }
    } catch (error, stackTrace) {
      _cancelAbandonedMemberWorkflow('member.subscription.freeze');
      debugPrint(
        'Unable to freeze member from index (${error.runtimeType})\n$stackTrace',
      );
      _toast(
        L10n.t('couldNotFreezeMembership944673', [L10n.current.error(error)]),
        type: TopGymNotificationType.error,
      );
    }
  }

  Future<void> _cancelSubscriptionFromIndex(MemberSummary row) async {
    final subscription = row.currentSubscription;
    if (!_can(AppPermissionCatalog.membersSubscriptionCancel) ||
        subscription == null) {
      return;
    }
    AssistantWorkflowRuntime.session.completeEvent(
      'member.subscription.cancel.open',
    );
    final reason = await showTopGymDialog<String>(
      context: context,
      builder: (_) => const _SubscriptionCancellationDialog(),
    );
    if (reason == null) {
      _cancelAbandonedMemberWorkflow('member.subscription.cancel');
      return;
    }
    final saved = await _run(
      () => ref
          .read(gymRepositoryProvider)
          .cancelSubscription(
            subscriptionId: subscription.id,
            actor: widget.actorId,
            effectiveAt: ref.read(businessClockProvider).nowUtc(),
            reason: reason,
          ),
    );
    if (saved) {
      AssistantWorkflowRuntime.session.completeEvent(
        'member.subscription.cancel.saved',
      );
    } else {
      _cancelAbandonedMemberWorkflow('member.subscription.cancel');
    }
  }

  Future<void> _restoreSubscriptionFromIndex(MemberSummary row) async {
    final subscription = row.latestSubscription;
    if (!_can(AppPermissionCatalog.membersSubscriptionRestore) ||
        subscription?.status != 'cancelled') {
      return;
    }
    AssistantWorkflowRuntime.session.completeEvent(
      'member.subscription.restore.open',
    );
    if (!await _confirm(
      L10n.t('restoreThisMembership53b17e'),
      L10n.t('theMembershipWillBeRestoredWithoutb2d55d'),
      guideTargetId: 'member.subscription.restore.confirm',
    )) {
      _cancelAbandonedMemberWorkflow('member.subscription.restore');
      return;
    }
    final saved = await _run(
      () => ref
          .read(gymRepositoryProvider)
          .restoreSubscription(
            subscriptionId: subscription!.id,
            actor: widget.actorId,
            now: ref.read(businessClockProvider).nowUtc(),
            authorized: true,
          ),
    );
    if (saved) {
      AssistantWorkflowRuntime.session.completeEvent(
        'member.subscription.restore.saved',
      );
    } else {
      _cancelAbandonedMemberWorkflow('member.subscription.restore');
    }
  }

  Future<void> _action(String action, MemberSummary row) async {
    switch (action) {
      case 'details':
        await _details(row);
        break;
      case 'history':
        await _details(row);
        break;
      case 'refund':
        AssistantWorkflowRuntime.session.completeEvent(
          'member.payment.refund.member.open',
        );
        await _details(row, initialTabIndex: 2);
        break;
      case 'cancel_subscription':
        await _cancelSubscriptionFromIndex(row);
        break;
      case 'restore_subscription':
        await _restoreSubscriptionFromIndex(row);
        break;
      case 'resume_freeze':
        AssistantWorkflowRuntime.session.completeEvent(
          'member.subscription.unfreeze.open',
        );
        await _details(row, initialTabIndex: 3);
        break;
      case 'qr':
        await showTopGymDialog<void>(
          context: context,
          builder: (_) => _MemberQrDialog(member: row.member),
        );
        break;
      case 'print':
        final subscription = row.latestSubscription;
        if (subscription != null) {
          _showSubscriptionPrintDialog(context, row.member, subscription);
        }
        break;
      case 'edit':
        await _edit(row);
        break;
      case 'member_section':
        await _assignMemberSection(row);
        break;
      case 'renew':
        await _renew(row);
        break;
      case 'payment':
        AssistantWorkflowRuntime.session.completeEvent(
          'member.payment.record.open',
        );
        await _payment(row);
        break;
      case 'attendance':
        await _checkIn(row);
        break;
      case 'archive':
        if (await _confirm(
          L10n.t('deleteThisMemberb58f7f'),
          L10n.t('theMemberWillBeHiddenFrom219d5a'),
        )) {
          await _run(
            () => ref
                .read(gymRepositoryProvider)
                .archiveMember(
                  memberId: row.member.id,
                  actor: widget.actorId,
                  at: ref.read(businessClockProvider).nowUtc(),
                ),
          );
        }
        break;
      case 'restore':
        if (await _confirm(
          L10n.t('restoreThisMember5ed6fc'),
          L10n.t('theMemberWillReturnToThe40ed7c'),
        )) {
          await _run(
            () => ref
                .read(gymRepositoryProvider)
                .restoreMember(
                  memberId: row.member.id,
                  actor: widget.actorId,
                  at: ref.read(businessClockProvider).nowUtc(),
                ),
          );
        }
        break;
    }
  }

  Future<void> _assignMemberSection(MemberSummary row) async {
    final branchId =
        ref.read(branchSessionProvider).activeBranchId ??
        BranchBootstrap.mainId;
    final repository = ref.read(branchRepositoryProvider);
    final sections = (await repository.listSections(
      branchId,
    )).where((section) => section.isEnabled).toList(growable: false);
    if (!mounted) return;
    final value = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(L10n.t('section732bf8')),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, '__none__'),
            child: Text(L10n.t('noSection2aa369')),
          ),
          for (final section in sections)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, section.id),
              child: Text(switch (section.code) {
                'men' => L10n.t('menfa2c36'),
                'women' => L10n.t('women73bf44'),
                'mixed' => L10n.t('mixed16bce1'),
                _ => section.code,
              }),
            ),
        ],
      ),
    );
    if (value == null || !mounted) return;
    await _run(() async {
      await repository.assignMemberSection(
        actorId: widget.actorId,
        branchId: branchId,
        memberId: row.member.id,
        sectionId: value == '__none__' ? null : value,
      );
      widget.onRefresh();
    });
  }

  Future<void> _edit(MemberSummary row) async {
    try {
      AssistantWorkflowRuntime.session.completeEvent(
        'member.profile.edit.open',
      );
      final result = await _showMemberEditDialog(
        context,
        repository: ref.read(gymRepositoryProvider),
        actorId: widget.actorId,
        memberId: row.member.id,
        clock: ref.read(businessClockProvider),
      );
      if (result == true && mounted) {
        ref.invalidate(memberSummariesProvider);
        widget.onRefresh();
        _toast(L10n.t('memberDetailsUpdated7e3cee'));
      }
    } catch (error, stackTrace) {
      debugPrint(
        'Unable to load member for editing (${error.runtimeType})\n$stackTrace',
      );
      _toast(_memberEditError(error), type: TopGymNotificationType.error);
    }
  }

  Future<void> _details(
    MemberSummary row, {
    int initialTabIndex = 0,
    String? highlightSubscriptionId,
  }) => showTopGymDialog<void>(
    context: context,
    builder: (_) => _MemberDetailsDialog(
      row: row,
      actorId: widget.actorId,
      canManageFinance: widget.canManageFinance,
      permissions: widget.permissions,
      onChanged: widget.onRefresh,
      initialTabIndex: initialTabIndex,
      highlightSubscriptionId: highlightSubscriptionId,
    ),
  );

  Future<void> _renew(MemberSummary row) async {
    if (!_can(AppPermissionCatalog.membersRenew)) return;
    AssistantWorkflowRuntime.session.completeEvent(
      'member.subscription.renew.open',
    );
    final clock = ref.read(businessClockProvider);
    final now = clock.nowUtc();
    final repository = ref.read(gymRepositoryProvider);
    final draft = await showSubscriptionEntryDialog(
      context,
      repository: repository,
      memberId: row.member.id,
      actorId: widget.actorId,
      canManageFinance: widget.canManageFinance,
      permissions: widget.permissions,
      clock: clock,
      onSave: (draft) async {
        await repository.renew(
          memberId: row.member.id,
          planCode: draft.planCode,
          membershipTypeCode: draft.typeCode,
          actor: widget.actorId,
          renewalDate: dateOnly(clock.cairoDate(now)),
          now: now,
          authorizedStartDate: draft.startDate != draft.defaultStartDate
              ? draft.startDate
              : null,
          authorizedDateChange:
              draft.startDate != draft.defaultStartDate &&
              _can(AppPermissionCatalog.subscriptionChangeDates),
          advancePaymentMinor: draft.initialPaymentMinor,
          paymentMethod: draft.paymentMethod,
          collectedAt: draft.collectedAt,
          discountType: draft.discountType,
          discountValue: draft.discountValue,
          authorizedDiscount: _can(AppPermissionCatalog.membersDiscount),
        );
      },
    );
    if (draft == null) {
      _cancelAbandonedMemberWorkflow('member.subscription.renew');
      return;
    }
    AssistantWorkflowRuntime.session.completeEvent(
      'member.subscription.renew.saved',
    );
  }

  Future<void> _payment(MemberSummary row) async {
    final repo = ref.read(gymRepositoryProvider);
    final details = await repo.getMemberDetails(
      memberId: row.member.id,
      actor: widget.actorId,
    );
    if (!mounted) return;
    if (details.subscriptions.isEmpty) {
      _toast(
        L10n.t('noMembershipIsAvailableForA12f63c'),
        type: TopGymNotificationType.warning,
      );
      return;
    }
    final selected = await showTopGymDialog<Subscription>(
      context: context,
      builder: (_) => _SubscriptionPicker(subscriptions: details.subscriptions),
    );
    if (selected == null || !mounted) return;
    final values = await showTopGymDialog<_PaymentInput>(
      context: context,
      builder: (_) => const _PaymentEntryDialog(),
    );
    if (values == null) return;
    final saved = await _run(
      () => repo.recordPayment(
        subscriptionId: selected.id,
        actor: widget.actorId,
        amountMinor: values.amountMinor,
        method: values.method,
        paidAt: values.paidAt,
      ),
    );
    if (saved) {
      AssistantWorkflowRuntime.session.completeEvent(
        'member.payment.record.saved',
      );
    }
  }

  Future<void> _checkIn(MemberSummary row) async {
    final clock = ref.read(businessClockProvider);
    final now = clock.nowUtc();
    await _run(
      () => ref
          .read(gymRepositoryProvider)
          .checkIn(
            memberId: row.member.id,
            instant: now,
            businessDate: clock.cairoDate(now),
            actor: widget.actorId,
            authorizedOverride: false,
          ),
    );
  }

  Future<bool> _confirm(
    String title,
    String message, {
    String? guideTargetId,
  }) async {
    if (!ref.read(systemSettingsProvider).confirmSensitiveOperations) {
      return true;
    }
    return await showTopGymDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: Text(L10n.of(context).feedback(title)),
            content: Text(L10n.of(context).feedback(message)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(L10n.t('cancele776b0')),
              ),
              if (guideTargetId == null)
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(L10n.t('confirm911aaf')),
                )
              else
                _memberGuideTarget(
                  id: guideTargetId,
                  explanationAr:
                      'يؤكد الإجراء بعد مراجعة التفاصيل؛ تُعاد الصلاحية والتحقق داخل المستودع عند التنفيذ.',
                  explanationEn:
                      'Confirms after reviewing the details; permission and validation are rechecked by the repository at execution.',
                  child: FilledButton(
                    key: const ValueKey('member-confirm-guided-action'),
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(L10n.t('confirm911aaf')),
                  ),
                ),
            ],
          ),
        ) ??
        false;
  }

  Future<bool> _run(Future<void> Function() operation) async {
    try {
      await operation();
      if (mounted) {
        ref.invalidate(memberSummariesProvider);
        widget.onRefresh();
        _toast(L10n.t('changeSaved7615f2'));
      }
      return true;
    } catch (e) {
      _toast(
        L10n.t('couldNotSaveChange09a3f3', [L10n.current.error(e)]),
        type: TopGymNotificationType.error,
      );
      return false;
    }
  }

  void _toast(
    String message, {
    TopGymNotificationType type = TopGymNotificationType.success,
  }) {
    if (mounted) {
      TopGymNotification.show(context, message, type: type);
    }
  }
}

Future<bool?> _showMemberEditDialog(
  BuildContext context, {
  required GymRepository repository,
  required String actorId,
  required String memberId,
  required BusinessClock clock,
}) async {
  return showTopGymDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _EditMemberDialog(
      repository: repository,
      actorId: actorId,
      memberId: memberId,
      clock: clock,
    ),
  );
}

class _EditMemberDialog extends StatefulWidget {
  const _EditMemberDialog({
    required this.repository,
    required this.actorId,
    required this.memberId,
    required this.clock,
  });

  final GymRepository repository;
  final String actorId;
  final String memberId;
  final BusinessClock clock;

  @override
  State<_EditMemberDialog> createState() => _EditMemberDialogState();
}

class _EditMemberDialogState extends State<_EditMemberDialog> {
  final _form = GlobalKey<FormState>();
  final _phoneWidgetKey = GlobalKey();
  late final _name = TextEditingController();
  late final _phone = TextEditingController();
  late final _notes = TextEditingController();
  final _code = TextEditingController();
  final _correctionReason = TextEditingController();
  String _originalCode = '';
  DateTime? _registrationDate;
  DateTime? _originalRegistrationDate;
  bool _committedCorrection = false;
  late Future<_EditMemberData> _load;
  String _originalName = '';
  String _originalPhone = '';
  String _originalNotes = '';
  String? _photoPath;
  String? _originalPhotoPath;
  Uint8List? _photoBytes;
  bool _photoChanged = false;
  bool _removePhoto = false;
  bool _profileLoaded = false;
  bool _saving = false;
  bool _allowPop = false;
  bool _confirmingDiscard = false;
  String? _saveError;
  String? _phoneError;

  @override
  void initState() {
    super.initState();
    _load = _loadMember();
  }

  Future<_EditMemberData> _loadMember({bool preserveDraft = false}) async {
    final details = await widget.repository.getMemberDetails(
      memberId: widget.memberId,
      actor: widget.actorId,
    );
    final now = widget.clock.nowUtc();
    final today = widget.clock.cairoDate(now);
    final summary = await widget.repository.getMemberSummaryById(
      memberId: widget.memberId,
      actor: widget.actorId,
      businessDate: today,
      nowUtc: now,
    );
    final balances = <String, int>{};
    for (final subscription in details.subscriptions) {
      balances[subscription.id] = await widget.repository.outstandingMinor(
        subscription.id,
      );
    }
    if (mounted && !preserveDraft) {
      setState(() {
        _code.text = _originalCode = details.member.memberCode;
        _registrationDate = _originalRegistrationDate =
            details.member.createdAt;
        _name.text = details.member.name;
        _phone.text = details.member.phone;
        _notes.text = details.member.notes ?? '';
        _originalName = details.member.name;
        _originalPhone = details.member.phone;
        _originalNotes = details.member.notes ?? '';
        _photoPath = _originalPhotoPath = details.photoPath;
        _photoBytes = null;
        _photoChanged = false;
        _removePhoto = false;
        _profileLoaded = true;
      });
    }
    return _EditMemberData(
      details: details,
      summary: summary,
      outstandingBySubscription: balances,
      businessDate: today,
    );
  }

  bool get _profileDirty =>
      _name.text != _originalName ||
      _phone.text != _originalPhone ||
      _notes.text != _originalNotes ||
      _code.text != _originalCode ||
      _registrationDate != _originalRegistrationDate;

  bool get _dirty => _profileLoaded && (_profileDirty || _photoChanged);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    _code.dispose();
    _correctionReason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    if (!_dirty) {
      _close(_committedCorrection);
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });
    StoredMemberPhoto? savedPhoto;
    final oldPhotoPath = _originalPhotoPath;
    try {
      if (_photoChanged && _photoBytes != null) {
        savedPhoto = await MemberPhotoStorage.local().save(_photoBytes!);
      }
      if (_profileDirty && _photoChanged) {
        await widget.repository.updateMember(
          memberId: widget.memberId,
          actor: widget.actorId,
          name: _name.text.trim(),
          phone: _phone.text.trim(),
          notes: _notes.text.trim(),
          memberCode: _code.text,
          registrationDate: _registrationDate,
          correctionReason: _correctionReason.text,
          photoChanged: true,
          photoPath: _removePhoto ? null : savedPhoto?.path,
          photoSizeBytes: _removePhoto ? null : savedPhoto?.sizeBytes,
        );
      } else if (_profileDirty) {
        await widget.repository.updateMember(
          memberId: widget.memberId,
          actor: widget.actorId,
          name: _name.text.trim(),
          phone: _phone.text.trim(),
          notes: _notes.text.trim(),
          memberCode: _code.text,
          registrationDate: _registrationDate,
          correctionReason: _correctionReason.text,
        );
      } else if (_photoChanged) {
        await widget.repository.setMemberPhoto(
          memberId: widget.memberId,
          actor: widget.actorId,
          photoPath: _removePhoto ? null : savedPhoto?.path,
          photoSizeBytes: _removePhoto ? null : savedPhoto?.sizeBytes,
        );
      }
      if (_photoChanged && oldPhotoPath != null) {
        try {
          await MemberPhotoStorage.local().delete(oldPhotoPath);
        } on Object {
          // An unreferenced image is harmless; the committed database path is
          // authoritative, so file cleanup must not turn a saved edit into a
          // reported transaction failure.
        }
      }
      AssistantWorkflowRuntime.session.completeEvent(
        'member.profile.edit.saved',
      );
      if (mounted) _close(true);
    } catch (error, stackTrace) {
      if (savedPhoto != null) {
        try {
          await MemberPhotoStorage.local().delete(savedPhoto.path);
        } on Object {
          // Keep the original path and form draft available for a retry.
        }
      }
      debugPrint(
        'Member profile update rolled back (${error.runtimeType})\n$stackTrace',
      );
      if (mounted) {
        setState(() {
          _saving = false;
          if (error is DuplicateMemberPhoneException) {
            _phoneError = PhoneValidationService.duplicateMessage;
          } else if (error is InvalidMemberPhoneException) {
            _phoneError = error.message;
          } else {
            _saveError = _memberEditError(error);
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

  Future<void> _editPhoto() async {
    if (_saving) return;
    final selection = await showMemberPhotoPicker(
      context,
      currentPath: _photoChanged ? null : _photoPath,
      currentBytes: _photoChanged && !_removePhoto ? _photoBytes : null,
    );
    if (!mounted || selection == null || !selection.changed) return;
    setState(() {
      _photoChanged = true;
      _photoBytes = selection.bytes;
      _removePhoto = selection.remove;
    });
  }

  Future<void> _requestClose() async {
    if (_saving || _confirmingDiscard) return;
    if (!_dirty) {
      _close(_committedCorrection);
      return;
    }
    _confirmingDiscard = true;
    final discard = await showTopGymDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(L10n.t('discardChangesf2a1be')),
        content: Text(L10n.t('unsavedMemberProfileChangesWillBeb3ab60')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(L10n.t('continueEditingde68b9')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(L10n.t('discardChanges39364a')),
          ),
        ],
      ),
    );
    _confirmingDiscard = false;
    if (discard == true && mounted) _close(_committedCorrection);
  }

  void _close(bool saved) {
    if (!mounted) return;
    setState(() {
      _saving = false;
      _allowPop = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(saved);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final maxHeight = size.height * .92;
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.escape): _MemberEditEscapeIntent(),
      },
      child: Actions(
        actions: {
          _MemberEditEscapeIntent: CallbackAction<_MemberEditEscapeIntent>(
            onInvoke: (_) {
              _requestClose();
              return null;
            },
          ),
        },
        child: PopScope<bool>(
          canPop: _allowPop || (!_saving && !_dirty),
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _requestClose();
          },
          child: Dialog(
            insetPadding: const EdgeInsets.all(20),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 920,
                minWidth: size.width < 600 ? size.width - 40 : 560,
                maxHeight: maxHeight,
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      24,
                      20,
                      16,
                      16,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.person_outline,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                L10n.tr(context, 'editMemberDetails08651b'),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                L10n.tr(
                                  context,
                                  'savedProfileMembershipsAndFinancialSummary322678',
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _memberGuideTarget(
                          id: 'member.edit.close',
                          explanationAr:
                              'أغلق محرر الملف؛ إذا كانت هناك تغييرات غير محفوظة فسيظهر تأكيد التخلص منها.',
                          explanationEn:
                              'Close the profile editor; unsaved changes trigger the existing discard confirmation.',
                          child: IconButton(
                            key: const Key('member-edit-close'),
                            tooltip: L10n.tr(context, 'close5bf826'),
                            onPressed: _saving ? null : _requestClose,
                            icon: const Icon(Icons.close),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: FutureBuilder<_EditMemberData>(
                      future: _load,
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return _editLoadError(
                            context,
                            snapshot.error!,
                            () => setState(() => _load = _loadMember()),
                          );
                        }
                        if (!snapshot.hasData) {
                          return const Center(
                            child: SizedBox(
                              width: 30,
                              height: 30,
                              child: CircularProgressIndicator(),
                            ),
                          );
                        }
                        return _editForm(context, snapshot.data!);
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      24,
                      12,
                      24,
                      16,
                    ),
                    child: Row(
                      children: [
                        const Spacer(),
                        _memberGuideTarget(
                          id: 'member.edit.cancel',
                          explanationAr:
                              'ألغِ التعديل وأغلق الملف؛ سيُطلب تأكيد إذا وُجدت تغييرات غير محفوظة.',
                          explanationEn:
                              'Cancel editing; the current discard confirmation is shown when there are unsaved changes.',
                          child: OutlinedButton(
                            key: const Key('member-edit-cancel'),
                            onPressed: _saving ? null : _requestClose,
                            child: Text(L10n.tr(context, 'cancele776b0')),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _memberGuideTarget(
                          id: 'member.edit.save',
                          explanationAr:
                              'تحقق من الحقول واحفظ تعديل الملف عبر المستودع الحالي؛ لا يكتمل الإرشاد إلا بعد نجاح الحفظ.',
                          explanationEn:
                              'Validate and save through the existing repository; the guide completes only after a successful save.',
                          child: FilledButton.icon(
                            key: const Key('member-edit-save'),
                            onPressed: _saving || !_profileLoaded
                                ? null
                                : _save,
                            icon: _saving
                                ? const SizedBox.square(
                                    dimension: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.check),
                            label: Text(
                              _saving
                                  ? L10n.tr(context, 'saving78179f')
                                  : L10n.tr(context, 'saveChanges41097c'),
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
        ),
      ),
    );
  }

  Widget _editLoadError(
    BuildContext context,
    Object error,
    VoidCallback retry,
  ) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent),
          const SizedBox(height: 10),
          Text(
            _memberEditError(error),
            textAlign: TextAlign.center,
            key: const Key('member-edit-load-error'),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: retry,
            icon: const Icon(Icons.refresh),
            label: Text(L10n.tr(context, 'retry2e47b5')),
          ),
        ],
      ),
    ),
  );

  Widget _editForm(BuildContext context, _EditMemberData data) {
    final details = data.details;
    final selected = _displayedSubscription(data);
    final validPayments = details.payments
        .where((payment) => payment.voidedAt == null)
        .toList();
    final validPaymentIds = validPayments.map((payment) => payment.id).toSet();
    final refunds = details.refunds
        .where((refund) => validPaymentIds.contains(refund.paymentId))
        .toList();
    final paidMinor = validPayments.fold<int>(
      0,
      (total, payment) => total + payment.amountMinor,
    );
    final refundedMinor = refunds.fold<int>(
      0,
      (total, refund) => total + refund.amountMinor,
    );
    final outstandingMinor = data.outstandingBySubscription.values.fold<int>(
      0,
      (total, balance) => total + balance,
    );
    final rows = memberFormResponsiveRow;
    return Column(
      children: [
        if (_saveError case final message?)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 12, 24, 0),
            child: _MemberEditError(message: message),
          ),
        Expanded(
          child: SingleChildScrollView(
            key: const Key('member-edit-form-scroll'),
            padding: const EdgeInsetsDirectional.fromSTEB(24, 18, 24, 24),
            child: Form(
              key: _form,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MemberFormSection(
                    icon: Icons.badge_outlined,
                    title: L10n.tr(context, 'memberDetails8df84a'),
                    subtitle: L10n.tr(
                      context,
                      'nameContactNumberAndRegistrationDetails261436',
                    ),
                    child: Column(
                      children: [
                        _MemberEditPhotoField(
                          path: _photoChanged
                              ? (_removePhoto ? null : _originalPhotoPath)
                              : _photoPath,
                          bytes: _photoChanged && !_removePhoto
                              ? _photoBytes
                              : null,
                          enabled: !_saving,
                          onEdit: _editPhoto,
                          onRemove: _photoChanged
                              ? !_removePhoto
                              : _photoPath != null,
                          onRemovePressed: () => setState(() {
                            _photoChanged = true;
                            _photoBytes = null;
                            _removePhoto = true;
                          }),
                        ),
                        const SizedBox(height: 14),
                        rows(context, [
                          _memberGuideTarget(
                            id: 'member.edit.name',
                            explanationAr:
                                'الاسم الكامل مطلوب لحفظ ملف العضو، ويخضع للتحقق الظاهر في النموذج.',
                            explanationEn:
                                'The full name is required and uses the validation shown in this form.',
                            child: TopGymTextFormField(
                              fieldKey: const Key('member-edit-name'),
                              label: L10n.tr(context, 'fullName27694d'),
                              controller: _name,
                              autofocus: true,
                              textInputAction: TextInputAction.next,
                              onChanged: (value) {
                                setState(() {});
                                _memberEditFieldEvent(
                                  'name',
                                  value.trim().isNotEmpty,
                                );
                              },
                              icon: Icons.person_outline,
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? L10n.tr(context, 'fullNameIsRequiredc58ec1')
                                  : null,
                            ),
                          ),
                          _memberGuideTarget(
                            id: 'member.edit.code',
                            explanationAr:
                                'كود العضوية معرف فريد. تغييره يُعد تصحيحًا حساسًا ويتطلب سببًا قبل الحفظ.',
                            explanationEn:
                                'The membership code is a unique identifier. Changing it is a controlled correction and requires a reason.',
                            child: TopGymTextFormField(
                              fieldKey: const Key('member-edit-code'),
                              label: L10n.tr(context, 'membershipCodee04b7d'),
                              controller: _code,
                              onChanged: (_) => setState(() {}),
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? L10n.tr(
                                      context,
                                      'membershipCodeIsRequiredada2bf',
                                    )
                                  : null,
                              helperText: L10n.tr(
                                context,
                                'uniqueCorrectingItDoesNotChange9b014a',
                              ),
                              icon: Icons.qr_code_2_rounded,
                            ),
                          ),
                        ]),
                        const SizedBox(height: 14),
                        rows(context, [
                          _memberGuideTarget(
                            id: 'member.edit.phone',
                            explanationAr:
                                'رقم الهاتف يستخدم تنسيق الهاتف المصري والتحقق من الصيغة والتكرار. يمكن إبقاء الرقم الأصلي.',
                            explanationEn:
                                'The phone field applies Egyptian phone formatting and format/duplicate validation. The original number may remain unchanged.',
                            child: TopGymTextFormField(
                              key: _phoneWidgetKey,
                              fieldKey: const Key('member-edit-phone'),
                              label: L10n.tr(context, 'phoneNumber0a630f'),
                              controller: _phone,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              onChanged: (value) {
                                setState(() => _phoneError = null);
                                final unchanged =
                                    value.trim().isNotEmpty &&
                                    value.trim() == _originalPhone.trim();
                                _memberEditFieldEvent(
                                  'phone',
                                  unchanged ||
                                      PhoneValidationService.validate(value) ==
                                          null,
                                );
                              },
                              icon: Icons.phone_outlined,
                              helperText:
                                  PhoneValidationService.validate(
                                        _originalPhone,
                                      ) ==
                                      null
                                  ? L10n.tr(
                                      context,
                                      'digitEgyptianMobileNumber60b6aa',
                                    )
                                  : L10n.tr(
                                      context,
                                      'previouslySavedNumberAValidNumbera6f366',
                                    ),
                              inputFormatters: [PhoneInputFormatter()],
                              autovalidateMode:
                                  AutovalidateMode.onUserInteraction,
                              forceErrorText: _phoneError,
                              validator: (value) =>
                                  value != null &&
                                      value.trim().isNotEmpty &&
                                      value.trim() == _originalPhone.trim()
                                  ? null
                                  : PhoneValidationService.validate(value),
                            ),
                          ),
                          _memberGuideTarget(
                            id: 'member.edit.registrationDate',
                            explanationAr:
                                'تاريخ التسجيل قابل للتصحيح من خلال منتقي التاريخ، ويتطلب إدخال سبب للتصحيح.',
                            explanationEn:
                                'Registration date can be corrected with the date picker; a correction reason is required.',
                            child: InkWell(
                              key: const Key('member-edit-registration-date'),
                              borderRadius: BorderRadius.circular(12),
                              onTap: _saving
                                  ? null
                                  : () async {
                                      final selected = await showDatePicker(
                                        context: context,
                                        initialDate: widget.clock.cairoDate(
                                          _registrationDate!,
                                        ),
                                        firstDate: DateTime(2000),
                                        lastDate: widget.clock.cairoDate(
                                          widget.clock.nowUtc(),
                                        ),
                                      );
                                      if (selected != null && mounted) {
                                        setState(
                                          () => _registrationDate = selected,
                                        );
                                      }
                                    },
                              child: MemberFormValueField(
                                label: L10n.tr(
                                  context,
                                  'registrationDate53187a',
                                ),
                                value: _memberDate(
                                  widget.clock.cairoDate(_registrationDate!),
                                ),
                                icon: Icons.calendar_month_outlined,
                                helperText: L10n.tr(
                                  context,
                                  'clickToCorrectTheDate26ea32',
                                ),
                              ),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 20),
                        if (_code.text != _originalCode ||
                            _registrationDate != _originalRegistrationDate) ...[
                          _memberGuideTarget(
                            id: 'member.edit.correctionReason',
                            explanationAr:
                                'سبب التغيير مطلوب عند تصحيح كود العضوية أو تاريخ التسجيل لتوثيق الإجراء.',
                            explanationEn:
                                'A reason is required when correcting the member code or registration date to document the change.',
                            child: TopGymTextFormField(
                              fieldKey: const Key(
                                'member-edit-correction-reason',
                              ),
                              label: L10n.tr(
                                context,
                                'reasonForCorrectingCodeRegistrationDatef51b58',
                              ),
                              controller: _correctionReason,
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? L10n.tr(
                                      context,
                                      'correctionReasonIsRequiredd23f87',
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                        _memberGuideTarget(
                          id: 'member.edit.notes',
                          explanationAr:
                              'ملاحظات الملف اختيارية وتحفظ مع بيانات العضو عند إجراء تعديل.',
                          explanationEn:
                              'Profile notes are optional and save with the member record when changes are submitted.',
                          child: TopGymTextFormField(
                            fieldKey: const Key('member-edit-notes'),
                            label: L10n.tr(context, 'notesOptional46e5ed'),
                            controller: _notes,
                            textInputAction: TextInputAction.newline,
                            minLines: 2,
                            maxLines: 4,
                            onChanged: (value) {
                              setState(() {});
                              _memberEditFieldEvent('notes', true);
                            },
                            icon: Icons.notes_rounded,
                            alignLabelWithHint: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  MemberFormSection(
                    icon: Icons.card_membership_outlined,
                    title: L10n.tr(context, 'membership289feb'),
                    subtitle: L10n.tr(
                      context,
                      'savedMembershipSnapshotsWithoutRepricingFromc22fa6',
                    ),
                    child: _subscriptionSnapshot(context, data, selected),
                  ),
                  const SizedBox(height: 16),
                  MemberFormSection(
                    icon: Icons.payments_outlined,
                    title: L10n.tr(context, 'financialDetails95599d'),
                    subtitle: L10n.tr(
                      context,
                      'fromSavedPaymentsRefundsAndAdjustments413178',
                    ),
                    child: _financialSnapshot(
                      context,
                      data,
                      selected,
                      paidMinor: paidMinor,
                      refundedMinor: refundedMinor,
                      outstandingMinor: outstandingMinor,
                      validPaymentIds: validPaymentIds,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Subscription? _displayedSubscription(_EditMemberData data) {
    final today = data.businessDate;
    final subscriptions = data.details.subscriptions;
    final current = subscriptions.where((subscription) {
      return subscription.status != 'cancelled' &&
          !today.isBefore(subscription.startDate) &&
          !today.isAfter(subscription.endDateInclusive);
    }).toList()..sort((a, b) => b.startDate.compareTo(a.startDate));
    if (current.isNotEmpty) return current.first;
    final future =
        subscriptions
            .where(
              (subscription) =>
                  subscription.status != 'cancelled' &&
                  subscription.startDate.isAfter(today),
            )
            .toList()
          ..sort((a, b) => a.startDate.compareTo(b.startDate));
    if (future.isNotEmpty) return future.first;
    return subscriptions.firstOrNull;
  }

  Widget _subscriptionSnapshot(
    BuildContext context,
    _EditMemberData data,
    Subscription? selected,
  ) {
    if (selected == null) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text(L10n.tr(context, 'thisMemberHasNoCurrentOr61883d')),
      );
    }
    final status = _subscriptionStatus(selected, data);
    final snapshots = <Widget>[
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: OutlinedButton.icon(
          key: const Key('member-edit-correct-subscription'),
          onPressed: selected.status == 'cancelled'
              ? null
              : () async {
                  final saved = await showTopGymDialog<bool>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) => SubscriptionCorrectionDialog(
                      repository: widget.repository,
                      actorId: widget.actorId,
                      subscription: selected,
                    ),
                  );
                  if (saved == true && mounted) {
                    setState(() {
                      _committedCorrection = true;
                      _load = _loadMember(preserveDraft: true);
                    });
                  }
                },
          icon: const Icon(Icons.edit_calendar_outlined),
          label: Text(
            L10n.tr(context, 'correctPackageDurationDatesPriceAnd2e7232'),
          ),
        ),
      ),
      const SizedBox(height: 20),
      memberFormResponsiveRow(context, [
        MemberFormValueField(
          key: const Key('member-edit-package-snapshot'),
          label: L10n.tr(context, 'currentRecordedPackageeb6792'),
          value: selected.planNameSnapshot,
          icon: Icons.fitness_center_rounded,
        ),
        MemberFormValueField(
          key: const Key('member-edit-type-snapshot'),
          label: L10n.tr(context, 'membershipTypeDurationb00f8f'),
          value:
              '${selected.membershipTypeNameSnapshot} • ${_durationSnapshot(selected)}',
          icon: Icons.schedule_rounded,
        ),
      ]),
      const SizedBox(height: 14),
      memberFormResponsiveRow(context, [
        MemberFormValueField(
          key: const Key('member-edit-start-snapshot'),
          label: L10n.tr(context, 'startDate0173a7'),
          value: _memberDate(selected.startDate),
          icon: Icons.event_available_outlined,
        ),
        MemberFormValueField(
          key: const Key('member-edit-end-snapshot'),
          label: L10n.tr(context, 'inclusiveEndDate0d2bc7'),
          value: _memberDate(selected.endDateInclusive),
          icon: Icons.event_busy_outlined,
        ),
      ]),
      const SizedBox(height: 14),
      MemberFormValueField(
        key: const Key('member-edit-status-snapshot'),
        label: L10n.tr(context, 'membershipStatus82c319'),
        value: status,
        icon: Icons.verified_outlined,
        helperText: L10n.tr(
          context,
          'manageTheMembershipUsingTheAuthorizedb44d3f',
        ),
      ),
      const SizedBox(height: 14),
      Text(
        L10n.tr(context, 'currentFutureAndHistoricalMemberships307606'),
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      for (final subscription in _orderedSubscriptions(data))
        _subscriptionHistoryItem(context, subscription, data),
      const SizedBox(height: 6),
      Text(
        L10n.tr(context, 'useCorrectionToChangeMembershipDetailsd44362'),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: snapshots,
    );
  }

  List<Subscription> _orderedSubscriptions(_EditMemberData data) {
    final values = [...data.details.subscriptions];
    values.sort((a, b) {
      final rankA = _subscriptionRank(a, data);
      final rankB = _subscriptionRank(b, data);
      if (rankA != rankB) return rankA.compareTo(rankB);
      return b.startDate.compareTo(a.startDate);
    });
    return values;
  }

  int _subscriptionRank(Subscription subscription, _EditMemberData data) {
    if (subscription.status == 'cancelled') return 3;
    if (subscription.startDate.isAfter(data.businessDate)) return 1;
    if (!subscription.endDateInclusive.isBefore(data.businessDate)) return 0;
    return 2;
  }

  Widget _subscriptionHistoryItem(
    BuildContext context,
    Subscription subscription,
    _EditMemberData data,
  ) => Container(
    key: Key('member-edit-subscription-${subscription.id}'),
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Theme.of(context).dividerColor),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.card_membership_outlined, size: 19),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${subscription.planNameSnapshot} • ${subscription.membershipTypeNameSnapshot}',
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 3),
              Text(
                '${_memberDate(subscription.startDate)} — ${_memberDate(subscription.endDateInclusive)}  ·  ${_subscriptionStatus(subscription, data)}',
              ),
              const SizedBox(height: 3),
              Text(
                L10n.tr(context, 'savedPriceDiscountTotalc42122', [
                  _memberMoney(subscription.originalPriceMinor),
                  _discountSnapshot(subscription),
                  _memberMoney(subscription.finalPriceMinor),
                ]),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  String _subscriptionStatus(Subscription subscription, _EditMemberData data) {
    if (subscription.status == 'cancelled') return L10n.t('cancelled91b1e1');
    final day = data.businessDate;
    if (day.isBefore(subscription.startDate)) return L10n.t('future43c389');
    if (day.isAfter(subscription.endDateInclusive)) {
      return L10n.t('expireda6ed2a');
    }
    if (data.summary?.status == 'frozen' &&
        data.summary?.currentSubscription?.id == subscription.id) {
      return L10n.t('frozenf71313');
    }
    return subscription.endDateInclusive.difference(day).inDays <= 7
        ? L10n.t('activeExpiringSoonab4a28')
        : L10n.t('active41b054');
  }

  Widget _financialSnapshot(
    BuildContext context,
    _EditMemberData data,
    Subscription? selected, {
    required int paidMinor,
    required int refundedMinor,
    required int outstandingMinor,
    required Set<String> validPaymentIds,
  }) {
    final adjustmentMinor = data.details.adjustments.fold<int>(
      0,
      (sum, adjustment) =>
          sum + (adjustment.type == 'charge' ? adjustment.amountMinor : 0),
    );
    final netOutstanding = outstandingMinor;
    final financialRows = _ledgerLines(data, validPaymentIds);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        memberFormResponsiveRow(context, [
          MemberFormValueField(
            key: const Key('member-edit-original-price'),
            label: L10n.tr(context, 'savedBasePriced564cd'),
            value: selected == null
                ? '—'
                : _memberMoney(selected.originalPriceMinor),
            icon: Icons.sell_outlined,
          ),
          MemberFormValueField(
            key: const Key('member-edit-discount-type'),
            label: L10n.tr(context, 'discountType4941cb'),
            value: selected == null ? '—' : _discountTypeLabel(selected),
            icon: Icons.discount_outlined,
          ),
        ]),
        const SizedBox(height: 14),
        memberFormResponsiveRow(context, [
          MemberFormValueField(
            key: const Key('member-edit-discount-value'),
            label: L10n.tr(context, 'savedDiscountValue0630a5'),
            value: selected == null ? '—' : _discountSnapshot(selected),
            icon: Icons.percent_rounded,
          ),
          MemberFormValueField(
            key: const Key('member-edit-final-price'),
            label: L10n.tr(context, 'savedFinalPricefc696b'),
            value: selected == null
                ? '—'
                : _memberMoney(selected.finalPriceMinor),
            icon: Icons.calculate_outlined,
          ),
        ]),
        const SizedBox(height: 14),
        memberFormResponsiveRow(context, [
          MemberFormValueField(
            key: const Key('member-edit-total-payments'),
            label: L10n.tr(context, 'totalValidPayments0297af'),
            value: _memberMoney(paidMinor),
            icon: Icons.payments_outlined,
          ),
          MemberFormValueField(
            key: const Key('member-edit-total-refunds'),
            label: L10n.tr(context, 'totalValidRefunds5e6f16'),
            value: _memberMoney(refundedMinor),
            icon: Icons.reply_rounded,
          ),
        ]),
        const SizedBox(height: 14),
        memberFormResponsiveRow(context, [
          MemberFormValueField(
            key: const Key('member-edit-outstanding'),
            label: L10n.tr(context, 'outstandingBalanceb63d2e'),
            value: _memberMoney(netOutstanding),
            icon: Icons.account_balance_outlined,
          ),
          MemberFormValueField(
            key: const Key('member-edit-adjustments'),
            label: L10n.tr(context, 'recordedAdjustmentChargesd806af'),
            value: _memberMoney(adjustmentMinor),
            icon: Icons.tune_rounded,
          ),
        ]),
        const SizedBox(height: 14),
        Text(
          L10n.tr(context, 'paymentsRefundsAndAdjustmentsNewestFirstd0f99a'),
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (financialRows.isEmpty)
          Text(L10n.tr(context, 'noFinancialTransactionsRecordedd5b8dc'))
        else
          for (final line in financialRows) _ledgerLine(context, line),
        const SizedBox(height: 8),
        Text(
          L10n.tr(context, 'theseValuesAreReadOnlyUse112797'),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  List<_MemberLedgerLine> _ledgerLines(
    _EditMemberData data,
    Set<String> validPaymentIds,
  ) {
    final lines = <_MemberLedgerLine>[];
    for (final payment in data.details.payments) {
      lines.add(
        _MemberLedgerLine(
          date: payment.paidAt,
          title: payment.voidedAt == null
              ? L10n.t('payment11fcb8', [_methodLabel(payment.method)])
              : L10n.t('reversedPayment49db1b', [_methodLabel(payment.method)]),
          amountMinor: payment.voidedAt == null ? payment.amountMinor : 0,
          icon: payment.voidedAt == null
              ? Icons.payments_outlined
              : Icons.money_off_csred_outlined,
          subline: payment.voidedAt == null
              ? L10n.t('collectedOn127a5a', [
                  _memberDateTime(payment.paidAt, widget.clock),
                ])
              : L10n.t('reversedOn272cc0', [
                  _memberDateTime(payment.voidedAt!, widget.clock),
                ]),
        ),
      );
    }
    for (final refund in data.details.refunds) {
      final valid = validPaymentIds.contains(refund.paymentId);
      lines.add(
        _MemberLedgerLine(
          date: refund.refundedAt,
          title: valid
              ? L10n.t('refund6f729e', [_methodLabel(refund.method)])
              : L10n.t('refundLinkedToAReversedPaymentbf7c65'),
          amountMinor: valid ? -refund.amountMinor : 0,
          icon: Icons.reply_rounded,
          subline:
              '${_memberDateTime(refund.refundedAt, widget.clock)} • ${refund.reason}',
        ),
      );
    }
    for (final adjustment in data.details.adjustments) {
      lines.add(
        _MemberLedgerLine(
          date: adjustment.createdAt,
          title: adjustment.type == 'waiver'
              ? L10n.t('waiverSettlement3df7b5')
              : L10n.t('additionalChargeAdjustmentf4187c'),
          amountMinor: adjustment.type == 'waiver'
              ? -adjustment.amountMinor
              : adjustment.amountMinor,
          icon: Icons.tune_rounded,
          subline:
              '${_memberDateTime(adjustment.createdAt, widget.clock)} • ${adjustment.reason}',
        ),
      );
    }
    lines.sort((a, b) => b.date.compareTo(a.date));
    return lines;
  }

  Widget _ledgerLine(BuildContext context, _MemberLedgerLine line) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Icon(line.icon, size: 19),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(line.title),
              Text(
                line.subline,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          line.amountMinor == 0
              ? '—'
              : '${line.amountMinor < 0 ? '−' : '+'}${_memberMoney(line.amountMinor.abs())}',
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.end,
        ),
      ],
    ),
  );
}

class _MemberEditPhotoField extends StatelessWidget {
  const _MemberEditPhotoField({
    required this.path,
    required this.bytes,
    required this.enabled,
    required this.onEdit,
    required this.onRemove,
    required this.onRemovePressed,
  });

  final String? path;
  final Uint8List? bytes;
  final bool enabled;
  final VoidCallback onEdit;
  final bool onRemove;
  final VoidCallback onRemovePressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          UserAvatar(photoPath: path, imageBytes: bytes, size: 54),
          SizedBox(
            width: 220,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  L10n.tr(context, 'memberPhoto'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  L10n.tr(context, 'memberPhotoStorageLocation'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            key: const Key('member-edit-photo-open'),
            onPressed: enabled ? onEdit : null,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: Text(L10n.tr(context, 'choosePhotoFromDevice')),
          ),
          if (onRemove)
            IconButton(
              tooltip: L10n.tr(context, 'removeMemberPhoto'),
              onPressed: enabled ? onRemovePressed : null,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
    );
  }
}

class _EditMemberData {
  const _EditMemberData({
    required this.details,
    required this.summary,
    required this.outstandingBySubscription,
    required this.businessDate,
  });

  final MemberDetails details;
  final MemberSummary? summary;
  final Map<String, int> outstandingBySubscription;
  final DateTime businessDate;
}

class _MemberLedgerLine {
  const _MemberLedgerLine({
    required this.date,
    required this.title,
    required this.amountMinor,
    required this.icon,
    required this.subline,
  });

  final DateTime date;
  final String title;
  final int amountMinor;
  final IconData icon;
  final String subline;
}

String _memberDate(DateTime value) => TopGymDisplayFormat.date(value);

String _memberDateTime(DateTime value, BusinessClock clock) {
  final date = clock.cairoDate(value);
  return '${_memberDate(date)} ${TopGymDisplayFormat.time(date)}';
}

String _memberMoney(int minor) => TopGymDisplayFormat.moneyMinor(minor);

String _discountTypeLabel(Subscription subscription) =>
    switch (subscription.discountType) {
      'amount' => L10n.t('fixedAmount98046a'),
      'percent' => L10n.t('percentage90227f'),
      _ => L10n.t('noDiscount575b30'),
    };

String _discountSnapshot(Subscription subscription) =>
    switch (subscription.discountType) {
      'amount' => _memberMoney(subscription.discountValue),
      'percent' => '${subscription.discountValue}%',
      _ => L10n.t('noDiscount575b30'),
    };

String _durationSnapshot(Subscription subscription) {
  final value = subscription.durationValueSnapshot;
  return subscription.durationUnitSnapshot == 'months'
      ? '$value ${value == 1 ? L10n.t('calendarMonth8cf648') : L10n.t('calendarMonthsdcbc28')}'
      : L10n.t('days931d38', [value]);
}

String _methodLabel(String method) => switch (method) {
  'cash' => L10n.t('cashbaaa80'),
  'transfer' => L10n.t('transfer0326e4'),
  _ => method,
};

class _MemberEditEscapeIntent extends Intent {
  const _MemberEditEscapeIntent();
}

class _MemberEditError extends StatelessWidget {
  const _MemberEditError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const Key('member-edit-error'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: scheme.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

String _memberEditError(Object error) {
  final detail = error.toString();
  if ((error is ArgumentError || error is StateError) &&
      RegExp(r'[\u0600-\u06ff]').hasMatch(detail)) {
    return L10n.current.error(error);
  }
  if (detail.contains('duplicate member phone')) {
    return L10n.t('thisPhoneNumberBelongsToAnother535f16');
  }
  if (detail.contains('not authorized') ||
      detail.contains('authenticated local staff')) {
    return L10n.t('youDoNotHavePermissionTo119831');
  }
  if (detail.contains('Member not found')) {
    return L10n.t('theMemberRecordNoLongerExistsb912c7');
  }
  if (detail.contains('Archived members')) {
    return L10n.t('archivedMembersCannotBeEditedRestore4d1e43');
  }
  if (detail.contains('required')) {
    return L10n.t('checkTheNameAndPhoneNumberb1999a');
  }
  return L10n.t('aDatabaseErrorPreventedSavingTheb44b15');
}

Future<void> showMemberDetailsDialogForMember({
  required BuildContext context,
  required GymRepository repository,
  required String memberId,
  required String actorId,
  required bool canManageFinance,
  required Set<String> permissions,
  required DateTime businessDate,
  required DateTime nowUtc,
  required VoidCallback onChanged,
  int initialTabIndex = 0,
  String? highlightSubscriptionId,
}) async {
  final row = await repository.getMemberSummaryById(
    memberId: memberId,
    actor: actorId,
    businessDate: businessDate,
    nowUtc: nowUtc,
  );
  if (!context.mounted || row == null) return;
  await showTopGymDialog<void>(
    context: context,
    builder: (_) => _MemberDetailsDialog(
      row: row,
      actorId: actorId,
      canManageFinance: canManageFinance,
      permissions: permissions,
      onChanged: onChanged,
      initialTabIndex: initialTabIndex,
      highlightSubscriptionId: highlightSubscriptionId,
    ),
  );
}

class _MemberDetailsDialog extends ConsumerStatefulWidget {
  const _MemberDetailsDialog({
    required this.row,
    required this.actorId,
    required this.canManageFinance,
    required this.permissions,
    required this.onChanged,
    required this.initialTabIndex,
    this.highlightSubscriptionId,
  });
  final MemberSummary row;
  final String actorId;
  final bool canManageFinance;
  final Set<String> permissions;
  final VoidCallback onChanged;
  final int initialTabIndex;
  final String? highlightSubscriptionId;
  @override
  ConsumerState<_MemberDetailsDialog> createState() =>
      _MemberDetailsDialogState();
}

class _MemberDetailsDialogState extends ConsumerState<_MemberDetailsDialog> {
  late Future<MemberDetails> details = _load();
  MemberSummary? _freshSummary;
  bool _photoSaving = false;
  bool _subscriptionScrollScheduled = false;
  final GlobalKey _highlightedSubscriptionKey = GlobalKey();
  MemberSummary get _summary => _freshSummary ?? widget.row;
  bool _can(String code) => widget.permissions.contains(code);
  Future<MemberDetails> _load() async {
    final repository = ref.read(gymRepositoryProvider);
    final result = await repository.getMemberDetails(
      memberId: widget.row.member.id,
      actor: widget.actorId,
    );
    final clock = ref.read(businessClockProvider);
    _freshSummary = await repository.getMemberSummaryById(
      memberId: result.member.id,
      actor: widget.actorId,
      businessDate: clock.cairoDate(clock.nowUtc()),
      nowUtc: clock.nowUtc(),
    );
    return result;
  }

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.all(20),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 1050,
        maxHeight: MediaQuery.sizeOf(context).height * .9,
      ),
      child: FutureBuilder<MemberDetails>(
        future: details,
        builder: (context, snap) {
          if (snap.hasError) {
            return _EmptyPanel(
              icon: Icons.error_outline,
              title: L10n.tr(context, 'couldNotLoadMemberHistory1a705b'),
              detail: '${snap.error}',
              action: TextButton(
                onPressed: () => setState(() {
                  details = _load();
                }),
                child: Text(L10n.tr(context, 'retry2e47b5')),
              ),
            );
          }
          if (!snap.hasData) {
            return const SizedBox(
              height: 360,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final d = snap.data!;
          if (widget.highlightSubscriptionId != null &&
              !d.subscriptions.any(
                (subscription) =>
                    subscription.id == widget.highlightSubscriptionId,
              )) {
            return _EmptyPanel(
              icon: Icons.search_off_outlined,
              title: Localizations.localeOf(context).languageCode == 'en'
                  ? 'Subscription unavailable'
                  : 'الاشتراك غير متاح',
              detail: Localizations.localeOf(context).languageCode == 'en'
                  ? 'It may have been removed or is no longer available in this branch.'
                  : 'ربما أزيل أو لم يعد متاحًا في هذا الفرع.',
            );
          }
          final freezeCount = d.freezes
              .where((freeze) => freeze.status != 'cancelled')
              .length;
          final clock = ref.read(businessClockProvider);
          final businessDay = dateOnly(clock.cairoDate(clock.nowUtc()));
          final activeSubscriptions =
              d.subscriptions.where((subscription) {
                return subscription.status == 'active' &&
                    !businessDay.isBefore(subscription.startDate) &&
                    !businessDay.isAfter(subscription.endDateInclusive);
              }).toList()..sort(
                (left, right) => right.startDate.compareTo(left.startDate),
              );
          final hasCurrentFreeze = d.freezes.any(
            (freeze) =>
                freeze.status == 'active' &&
                !businessDay.isBefore(freeze.startDate) &&
                !businessDay.isAfter(freeze.endDate),
          );
          final detailTabs = MemberManagementTabs.entries
              .where(
                (entry) =>
                    entry.$1 != 'qr' || _can(AppPermissionCatalog.membersQr),
              )
              .toList(growable: false);
          final freezeDisabledReason = _summary.status == 'archived'
              ? L10n.tr(context, 'restoreTheMemberBeforeFreezing62fe35')
              : hasCurrentFreeze
              ? L10n.tr(context, 'membershipIsAlreadyFrozen537658')
              : activeSubscriptions.isEmpty
              ? L10n.tr(context, 'noActiveMembershipToFreezef9b9dc')
              : freezeCount >= 3
              ? L10n.tr(context, 'allThreeLifetimeFreezesHaveBeen1cc14e')
              : null;
          return DefaultTabController(
            length: detailTabs.length,
            initialIndex: widget.initialTabIndex.clamp(
              0,
              detailTabs.length - 1,
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 14, 12),
                  child: Row(
                    children: [
                      UserAvatar(photoPath: d.photoPath, size: 52),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              d.member.name,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            Text('${d.member.memberCode} • ${d.member.phone}'),
                          ],
                        ),
                      ),
                      if (_can(AppPermissionCatalog.membersEdit) &&
                          d.member.archivedAt == null)
                        IconButton(
                          tooltip: L10n.tr(context, 'changeMemberPhoto'),
                          onPressed: _photoSaving ? null : () => _editPhoto(d),
                          icon: _photoSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.photo_camera_outlined),
                        ),
                      if (_can(AppPermissionCatalog.membersQr))
                        IconButton(
                          tooltip: L10n.tr(context, 'viewQrCode2fc999'),
                          onPressed: () => showTopGymDialog<void>(
                            context: context,
                            builder: (_) => _MemberQrDialog(member: d.member),
                          ),
                          icon: const Icon(Icons.qr_code_2),
                        ),
                      if (_can(AppPermissionCatalog.membersPrint))
                        IconButton(
                          tooltip: L10n.tr(
                            context,
                            'membershipPrintPreview5d8939',
                          ),
                          onPressed: () => _showSubscriptionPrint(
                            d.member,
                            _summary.latestSubscription,
                          ),
                          icon: const Icon(Icons.print_outlined),
                        ),
                      IconButton(
                        tooltip: L10n.tr(context, 'close5bf826'),
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                if ([
                  _can(AppPermissionCatalog.membersEdit),
                  _can(AppPermissionCatalog.membersRenew),
                  _can(AppPermissionCatalog.membersPayment),
                  _can(AppPermissionCatalog.membersFreeze),
                  _can(AppPermissionCatalog.membersAdjustment),
                ].any((value) => value))
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: MemberActionStrip(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (_can(AppPermissionCatalog.membersEdit))
                          OutlinedButton.icon(
                            onPressed: d.member.archivedAt == null
                                ? () async {
                                    try {
                                      final saved = await _showMemberEditDialog(
                                        context,
                                        repository: ref.read(
                                          gymRepositoryProvider,
                                        ),
                                        actorId: widget.actorId,
                                        memberId: d.member.id,
                                        clock: ref.read(businessClockProvider),
                                      );
                                      if (saved == true && mounted) {
                                        widget.onChanged();
                                        setState(() {
                                          details = _load();
                                        });
                                        _message(
                                          L10n.t('memberDetailsUpdated7e3cee'),
                                        );
                                      }
                                    } catch (error, stackTrace) {
                                      debugPrint(
                                        'Unable to load member for editing: '
                                        '$error\n$stackTrace',
                                      );
                                      if (mounted) {
                                        _message(
                                          _memberEditError(error),
                                          type: TopGymNotificationType.error,
                                        );
                                      }
                                    }
                                  }
                                : null,
                            icon: const Icon(Icons.edit),
                            label: Text(L10n.tr(context, 'editb4f76c')),
                          ),
                        if (_can(AppPermissionCatalog.membersRenew))
                          OutlinedButton.icon(
                            onPressed: d.member.archivedAt == null
                                ? () => _renewFromDetails(d)
                                : null,
                            icon: const Icon(Icons.autorenew),
                            label: Text(L10n.tr(context, 'renewalc0dfca')),
                          ),
                        if (_can(AppPermissionCatalog.membersPayment))
                          OutlinedButton.icon(
                            onPressed: d.subscriptions.isNotEmpty
                                ? () => _paymentFromDetails(d)
                                : null,
                            icon: const Icon(Icons.payments),
                            label: Text(L10n.tr(context, 'paymentfb13a0')),
                          ),
                        if (_can(AppPermissionCatalog.membersFreeze))
                          Tooltip(
                            message:
                                freezeDisabledReason ??
                                L10n.tr(context, 'freezeMembershipc95008'),
                            child: OutlinedButton.icon(
                              onPressed: freezeDisabledReason == null
                                  ? () => _freeze(d)
                                  : null,
                              icon: const Icon(Icons.pause_circle),
                              label: Text(L10n.tr(context, 'freeze46b8ec')),
                            ),
                          ),
                        if (_can(AppPermissionCatalog.membersAdjustment))
                          OutlinedButton.icon(
                            onPressed: d.subscriptions.isNotEmpty
                                ? () => _adjust(d)
                                : null,
                            icon: const Icon(Icons.account_balance),
                            label: Text(
                              L10n.tr(context, 'financialAdjustmentf2e774'),
                            ),
                          ),
                      ],
                    ),
                  ),
                MemberManagementTabs(visibleTabs: detailTabs),
                Expanded(
                  child: TabBarView(
                    children: [
                      _detailOverview(d),
                      _subscriptionsTab(d),
                      _paymentsTab(d),
                      _freezesTab(d),
                      _attendanceTab(d),
                      if (_can(AppPermissionCatalog.membersQr)) _qrTab(d),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );

  Widget _detailOverview(MemberDetails d) {
    final current = _summary.currentSubscription;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        MemberFormSection(
          icon: Icons.badge_outlined,
          title: L10n.t('profile2f1419'),
          subtitle: L10n.t('contactRegistrationDetails402107'),
          child: Column(
            children: [
              memberFormResponsiveRow(context, [
                _info(L10n.t('name0a9249'), d.member.name),
                _info(L10n.t('phone760c65'), d.member.phone),
              ]),
              memberFormResponsiveRow(context, [
                _info(L10n.t('memberCode94741d'), d.member.memberCode),
                _info(
                  L10n.t('registrationDate53187a'),
                  _date(d.member.createdAt),
                ),
              ]),
              _info(
                L10n.t('notes480656'),
                d.member.notes?.isNotEmpty == true
                    ? d.member.notes!
                    : L10n.t('noNotes6401ab'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        MemberFormSection(
          icon: Icons.card_membership_outlined,
          title: L10n.t('membershipSummary255066'),
          subtitle: L10n.t('currentStatusAndLatestMembershipBalancea2dbc6'),
          child: Column(
            children: [
              memberFormResponsiveRow(context, [
                _info(
                  L10n.t('operationalStatus3a403b'),
                  _labelStatus(_summary.status),
                ),
                _info(
                  L10n.t('operationalMembership2400bb'),
                  current?.planNameSnapshot ??
                      L10n.t('noActiveMembership3dfb15'),
                ),
              ]),
              memberFormResponsiveRow(context, [
                _info(
                  L10n.t('durationfbd816'),
                  current?.membershipTypeNameSnapshot ?? '—',
                ),
                _info(
                  L10n.t('period42cd7d'),
                  current == null
                      ? '—'
                      : '${_date(current.startDate)} — ${_date(current.endDateInclusive)}',
                ),
              ]),
              memberFormResponsiveRow(context, [
                _info(
                  L10n.t('netPaidLatestMembership7068c6'),
                  _money(_summary.paidMinor),
                ),
                _info(
                  L10n.t('balanceLatestMembership45ba42'),
                  _money(_summary.outstandingMinor),
                ),
              ]),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _editPhoto(MemberDetails details) async {
    final selection = await showMemberPhotoPicker(
      context,
      currentPath: details.photoPath,
    );
    if (!mounted || selection == null || !selection.changed) return;
    setState(() => _photoSaving = true);
    StoredMemberPhoto? stored;
    try {
      if (selection.bytes != null) {
        stored = await MemberPhotoStorage.local().save(selection.bytes!);
      }
      await ref
          .read(gymRepositoryProvider)
          .setMemberPhoto(
            memberId: details.member.id,
            actor: widget.actorId,
            photoPath: stored?.path,
            photoSizeBytes: stored?.sizeBytes,
          );
      if (details.photoPath != null && details.photoPath != stored?.path) {
        try {
          await MemberPhotoStorage.local().delete(details.photoPath!);
        } catch (_) {
          // The database no longer references the old file; keep the committed
          // change and leave an undeletable file for later safe cleanup.
        }
      }
      if (!mounted) return;
      widget.onChanged();
      setState(() {
        _photoSaving = false;
        this.details = _load();
      });
      _message(
        L10n.tr(
          context,
          selection.remove ? 'memberPhotoRemoved' : 'memberPhotoSaved',
        ),
      );
    } catch (error) {
      if (stored != null) {
        try {
          await MemberPhotoStorage.local().delete(stored.path);
        } catch (_) {
          // Keep the original persistence error; the unused file is local.
        }
      }
      if (!mounted) return;
      setState(() => _photoSaving = false);
      _message(
        L10n.tr(context, 'couldNotSaveChange09a3f3', [
          L10n.current.error(error),
        ]),
        type: TopGymNotificationType.error,
      );
    }
  }

  Widget _subscriptionsTab(MemberDetails d) => ListView(
    padding: const EdgeInsets.all(20),
    children: d.subscriptions.map((s) {
      final isAssistantTarget = s.id == widget.highlightSubscriptionId;
      if (isAssistantTarget && !_subscriptionScrollScheduled) {
        _subscriptionScrollScheduled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final targetContext = _highlightedSubscriptionKey.currentContext;
          if (!mounted || targetContext == null) {
            _subscriptionScrollScheduled = false;
            return;
          }
          Scrollable.ensureVisible(
            targetContext,
            alignment: 0.15,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
          );
        });
      }
      return KeyedSubtree(
        key: isAssistantTarget ? _highlightedSubscriptionKey : null,
        child: MemberHistoryCard(
          key: ValueKey('member-subscription-record-${s.id}'),
          selected: isAssistantTarget,
          title: Text(s.planNameSnapshot),
          subtitle: Text(
            L10n.t('originalPriceDiscountTotal3fd964', [
              s.membershipTypeNameSnapshot,
              _date(s.startDate),
              _date(s.endDateInclusive),
              _labelStatus(s.status),
              _money(s.originalPriceMinor),
              _money(s.originalPriceMinor - s.finalPriceMinor),
              _money(s.finalPriceMinor),
            ]),
          ),
          trailing: Wrap(
            children: [
              IconButton(
                tooltip: L10n.t('printMembershipb89a96'),
                icon: const Icon(Icons.print_outlined),
                onPressed: () => _showSubscriptionPrint(d.member, s),
              ),
              if (_can(AppPermissionCatalog.subscriptionCorrect)) ...[
                if (s.status != 'cancelled')
                  IconButton(
                    tooltip: L10n.t('correctMembershipDetails84208e'),
                    icon: const Icon(Icons.edit_calendar_outlined),
                    onPressed: () async {
                      final saved = await showTopGymDialog<bool>(
                        context: context,
                        barrierDismissible: false,
                        builder: (_) => SubscriptionCorrectionDialog(
                          repository: ref.read(gymRepositoryProvider),
                          actorId: widget.actorId,
                          subscription: s,
                        ),
                      );
                      if (saved == true && mounted) {
                        widget.onChanged();
                        setState(() => details = _load());
                        _message(L10n.t('membershipCorrectionSaved0b6c48'));
                      }
                    },
                  ),
                if (s.status != 'cancelled')
                  IconButton(
                    key: ValueKey('member-subscription-cancel-${s.id}'),
                    tooltip: L10n.t('cancelMembershipcad2ca'),
                    icon: const Icon(Icons.cancel_outlined),
                    onPressed: () => _cancelSubscription(s),
                  ),
                if (s.status == 'cancelled')
                  IconButton(
                    key: ValueKey('member-subscription-restore-${s.id}'),
                    tooltip: L10n.t('restoreMembershipb30138'),
                    icon: const Icon(Icons.restore),
                    onPressed: () => _restoreSubscription(s),
                  ),
              ],
            ],
          ),
        ),
      );
    }).toList(),
  );
  Widget _paymentsTab(MemberDetails d) {
    final validPayments = d.payments
        .where((payment) => payment.voidedAt == null)
        .toList();
    final validIds = validPayments.map((payment) => payment.id).toSet();
    final validRefunds = d.refunds
        .where((refund) => validIds.contains(refund.paymentId))
        .toList();
    final paidMinor = validPayments.fold<int>(
      0,
      (sum, payment) => sum + payment.amountMinor,
    );
    final refundedMinor = validRefunds.fold<int>(
      0,
      (sum, refund) => sum + refund.amountMinor,
    );
    final charges = d.adjustments
        .where((row) => row.type == 'charge')
        .fold<int>(0, (sum, row) => sum + row.amountMinor);
    final waivers = d.adjustments
        .where((row) => row.type == 'waiver')
        .fold<int>(0, (sum, row) => sum + row.amountMinor);
    final totalDues =
        d.subscriptions.fold<int>(0, (sum, row) => sum + row.finalPriceMinor) +
        charges -
        waivers;
    var outstandingMinor = 0;
    for (final subscription in d.subscriptions) {
      final subPaid = validPayments
          .where((row) => row.subscriptionId == subscription.id)
          .fold<int>(0, (sum, row) => sum + row.amountMinor);
      final subRefunds = validRefunds
          .where((row) => row.subscriptionId == subscription.id)
          .fold<int>(0, (sum, row) => sum + row.amountMinor);
      final subCharges = d.adjustments
          .where(
            (row) =>
                row.subscriptionId == subscription.id && row.type == 'charge',
          )
          .fold<int>(0, (sum, row) => sum + row.amountMinor);
      final subWaivers = d.adjustments
          .where(
            (row) =>
                row.subscriptionId == subscription.id && row.type == 'waiver',
          )
          .fold<int>(0, (sum, row) => sum + row.amountMinor);
      final balance =
          subscription.finalPriceMinor +
          subCharges -
          subPaid +
          subRefunds -
          subWaivers;
      if (balance > 0) outstandingMinor += balance;
    }

    final history = <({DateTime at, Widget row})>[];
    for (final payment in d.payments) {
      final refunded = d.refunds
          .where((row) => row.paymentId == payment.id)
          .fold<int>(0, (sum, row) => sum + row.amountMinor);
      history.add((
        at: payment.paidAt,
        row: MemberHistoryCard(
          leading: const Icon(Icons.receipt_long),
          title: Text(_money(payment.amountMinor)),
          subtitle: Text(
            L10n.t('refunded97642d', [
              payment.method == 'cash'
                  ? L10n.t('cashbaaa80')
                  : L10n.t('transfer0326e4'),
              _date(payment.paidAt),
              _money(refunded),
              payment.voidedAt == null ? '' : L10n.t('voided6042df'),
            ]),
          ),
          trailing: Wrap(
            children: [
              IconButton(
                tooltip: L10n.t('printReceipt15f05c'),
                icon: const Icon(Icons.print_outlined),
                onPressed: () => showTopGymDialog<void>(
                  context: context,
                  builder: (_) => _PaymentReceiptPreview(
                    member: d.member,
                    subscription: d.subscriptions.firstWhere(
                      (row) => row.id == payment.subscriptionId,
                    ),
                    payment: payment,
                  ),
                ),
              ),
              if (_can(AppPermissionCatalog.membersRefund) &&
                  payment.voidedAt == null &&
                  refunded < payment.amountMinor)
                IconButton(
                  tooltip: L10n.t('refundPaymentae3d48'),
                  icon: const Icon(Icons.currency_exchange),
                  onPressed: () =>
                      _refund(payment, payment.amountMinor - refunded),
                ),
            ],
          ),
        ),
      ));
    }
    for (final refund in d.refunds) {
      history.add((
        at: refund.refundedAt,
        row: MemberHistoryCard(
          leading: const Icon(Icons.undo_rounded),
          title: Text(L10n.t('refund3a4ff1', [_money(refund.amountMinor)])),
          subtitle: Text('${refund.reason} \u2022 ${_date(refund.refundedAt)}'),
        ),
      ));
    }
    for (final adjustment in d.adjustments) {
      history.add((
        at: adjustment.createdAt,
        row: MemberHistoryCard(
          leading: const Icon(Icons.tune_rounded),
          title: Text(
            '${adjustment.type == 'waiver' ? L10n.t('waiver1ebdf6') : L10n.t('charge9ceb0d')} ${_money(adjustment.amountMinor)}',
          ),
          subtitle: Text(
            '${adjustment.reason} \u2022 ${_date(adjustment.createdAt)}',
          ),
        ),
      ));
    }
    history.sort((left, right) => right.at.compareTo(left.at));

    Widget summaryItem(String label, int amount, {bool strong = false}) =>
        SizedBox(
          width: 180,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _money(amount),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        );

    return _memberGuideTarget(
      id: 'member.finance.refund.list',
      explanationAr:
          'يعرض ملخص المستحقات وسجل الدفعات والاستردادات والتسويات. يمكن استرداد دفعة مؤهلة جزئيًا أو كليًا حسب المتبقي.',
      explanationEn:
          'Shows dues, payments, refunds and adjustments. An eligible payment may be refunded partially or fully up to its remaining amount.',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 18,
                runSpacing: 8,
                children: [
                  summaryItem(L10n.t('totalAmountDuebb198e'), totalDues),
                  summaryItem(L10n.t('validPaymentsed5545'), paidMinor),
                  summaryItem(L10n.t('refundsa391f3'), refundedMinor),
                  summaryItem(
                    L10n.t('netAdjustmentsf611b8'),
                    charges - waivers,
                  ),
                  summaryItem(
                    L10n.t('remainingBalancec3ce01'),
                    outstandingMinor,
                    strong: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (history.isEmpty)
            MemberHistoryCard(
              title: Text(L10n.t('noFinancialTransactionsForThisMemberbe6e7e')),
            )
          else
            for (final entry in history) entry.row,
        ],
      ),
    );
  }

  Widget _qrTab(MemberDetails d) => LayoutBuilder(
    builder: (context, constraints) => ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Text(
                      L10n.t('membershipCode9549f2'),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    QrImageView(
                      key: const ValueKey('member-management-qr'),
                      data: const LogicFitPrintService().memberQrPayload(
                        d.member,
                      ),
                      version: QrVersions.auto,
                      size: constraints.maxWidth < 320 ? 184 : 232,
                      backgroundColor: Colors.white,
                      errorCorrectionLevel: QrErrorCorrectLevel.M,
                    ),
                    const SizedBox(height: 12),
                    SelectableText(d.member.memberCode),
                    const SizedBox(height: 4),
                    SelectableText(
                      const LogicFitPrintService().memberQrPayload(d.member),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      L10n.t('thisCodeIdentifiesTheMemberOnlyc4ddd9'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        if (_can(AppPermissionCatalog.membersQr))
                          OutlinedButton.icon(
                            onPressed: () => _printMemberQr(context, d.member),
                            icon: const Icon(Icons.print_outlined),
                            label: Text(L10n.t('printQrb3611c')),
                          ),
                        if (_can(AppPermissionCatalog.membersPrint))
                          FilledButton.tonalIcon(
                            onPressed: () => _showSubscriptionPrint(
                              d.member,
                              _summary.latestSubscription,
                            ),
                            icon: const Icon(Icons.receipt_long_outlined),
                            label: Text(L10n.t('printMembershipb89a96')),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
  Widget _attendanceTab(MemberDetails d) => ListView(
    padding: const EdgeInsets.all(20),
    children: d.attendance
        .map(
          (v) => MemberHistoryCard(
            leading: const Icon(Icons.fact_check),
            title: Text('${_date(v.businessDate)} • ${_time(v.checkInAt)}'),
            subtitle: Text(
              v.checkOutAt == null
                  ? L10n.t('openUntil143178', [_time(v.autoCheckoutDueAt)])
                  : L10n.t('checkoutStaffcfd3ef', [
                      _time(v.checkOutAt!),
                      v.checkoutType,
                      v.staffId,
                    ]),
            ),
            trailing: v.checkOutAt == null
                ? TextButton(
                    onPressed: () async {
                      await ref
                          .read(gymRepositoryProvider)
                          .manualCheckout(
                            visitId: v.id,
                            actor: widget.actorId,
                            at: ref.read(businessClockProvider).nowUtc(),
                          );
                      widget.onChanged();
                      setState(() {
                        details = _load();
                      });
                    },
                    child: Text(L10n.t('checkout106dfb')),
                  )
                : null,
          ),
        )
        .toList(),
  );
  Widget _freezesTab(MemberDetails d) {
    final used = d.freezes
        .where((freeze) => freeze.status != 'cancelled')
        .length;
    final remaining = (3 - used).clamp(0, 3);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 22,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  L10n.t('lifetimeFreezeAllowance63c72c'),
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(L10n.t('total713714')),
                Text(L10n.t('used0793f2', [used])),
                Text(
                  L10n.t('balancef0914b', [remaining]),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
        if (d.freezes.isEmpty)
          MemberHistoryCard(title: Text(L10n.t('noFreezeHistorya740cf')))
        else
          ...d.freezes.map(
            (freeze) => MemberHistoryCard(
              leading: const Icon(Icons.pause_circle_outline),
              title: Text(
                '${_date(freeze.startDate)} \u2014 ${_date(freeze.endDate)}',
              ),
              subtitle: Text(
                L10n.t('by681255', [
                  freeze.status,
                  freeze.createdBy,
                  freeze.cancelReason == null
                      ? ''
                      : ' \u2022 ${freeze.cancelReason}',
                ]),
              ),
              trailing:
                  _can(AppPermissionCatalog.membersFreeze) &&
                      freeze.status == 'active'
                  ? Wrap(
                      children: [
                        _memberGuideTarget(
                          id: 'member.freeze.resume',
                          explanationAr:
                              'ينهي فترة التجميد النشطة بعد التأكيد باستخدام تاريخ العمل الحالي، ولا ينشئ دفعة.',
                          explanationEn:
                              'Ends the active freeze after confirmation using the current business date; it does not create a payment.',
                          child: IconButton(
                            key: ValueKey('member-freeze-resume-${freeze.id}'),
                            tooltip: L10n.t('resumeMembershipf7d1fb'),
                            onPressed: () => _resumeFreeze(freeze.id),
                            icon: const Icon(Icons.play_circle_outline),
                          ),
                        ),
                        _memberGuideTarget(
                          id: 'member.freeze.cancel:${freeze.id}',
                          explanationAr:
                              'يلغي سجل التجميد بسبب موثق، ويعيد فرصة التجميد وفق قواعد المستودع الحالي.',
                          explanationEn:
                              'Cancels the freeze with a reason and restores the allowance according to current repository rules.',
                          child: IconButton(
                            key: ValueKey('member-freeze-cancel-${freeze.id}'),
                            tooltip: L10n.t(
                              'cancelFreezeAndRestoreAllowance88994d',
                            ),
                            onPressed: () => _cancelFreeze(freeze.id),
                            icon: const Icon(Icons.restore),
                          ),
                        ),
                      ],
                    )
                  : null,
            ),
          ),
      ],
    );
  }

  Widget _info(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: MemberFormValueField(
      label: label,
      value: value,
      icon: Icons.info_outline,
    ),
  );
  void _showSubscriptionPrint(Member member, Subscription? subscription) {
    _showSubscriptionPrintDialog(context, member, subscription);
  }

  Future<void> _renewFromDetails(MemberDetails d) async {
    AssistantWorkflowRuntime.session.completeEvent(
      'member.subscription.renew.open',
    );
    final clock = ref.read(businessClockProvider);
    final now = clock.nowUtc();
    final repository = ref.read(gymRepositoryProvider);
    final draft = await showSubscriptionEntryDialog(
      context,
      repository: repository,
      memberId: d.member.id,
      actorId: widget.actorId,
      canManageFinance: widget.canManageFinance,
      permissions: widget.permissions,
      clock: clock,
      onSave: (draft) async {
        await repository.renew(
          memberId: d.member.id,
          planCode: draft.planCode,
          membershipTypeCode: draft.typeCode,
          actor: widget.actorId,
          renewalDate: dateOnly(clock.cairoDate(now)),
          now: now,
          authorizedStartDate: draft.startDate != draft.defaultStartDate
              ? draft.startDate
              : null,
          authorizedDateChange:
              draft.startDate != draft.defaultStartDate &&
              _can(AppPermissionCatalog.subscriptionChangeDates),
          advancePaymentMinor: draft.initialPaymentMinor,
          paymentMethod: draft.paymentMethod,
          collectedAt: draft.collectedAt,
          discountType: draft.discountType,
          discountValue: draft.discountValue,
          authorizedDiscount: _can(AppPermissionCatalog.membersDiscount),
        );
      },
    );
    if (draft == null) {
      _cancelAbandonedMemberWorkflow('member.subscription.renew');
      return;
    }
    AssistantWorkflowRuntime.session.completeEvent(
      'member.subscription.renew.saved',
    );
    widget.onChanged();
    if (mounted) {
      setState(() {
        details = _load();
      });
    }
  }

  Future<void> _paymentFromDetails(MemberDetails d) async {
    AssistantWorkflowRuntime.session.completeEvent(
      'member.payment.record.open',
    );
    final selected = await showTopGymDialog<Subscription>(
      context: context,
      builder: (_) => _SubscriptionPicker(subscriptions: d.subscriptions),
    );
    if (selected == null || !mounted) return;
    final input = await showTopGymDialog<_PaymentInput>(
      context: context,
      builder: (_) => const _PaymentEntryDialog(),
    );
    if (input == null) return;
    try {
      await ref
          .read(gymRepositoryProvider)
          .recordPayment(
            subscriptionId: selected.id,
            actor: widget.actorId,
            amountMinor: input.amountMinor,
            method: input.method,
            paidAt: input.paidAt,
          );
      AssistantWorkflowRuntime.session.completeEvent(
        'member.payment.record.saved',
      );
      widget.onChanged();
      if (mounted) {
        setState(() {
          details = _load();
        });
      }
    } catch (e) {
      if (mounted) {
        _message(
          L10n.t('couldNotRecordPaymentf08efd', [L10n.current.error(e)]),
          type: TopGymNotificationType.error,
        );
      }
    }
  }

  Future<void> _refund(Payment p, int max) async {
    AssistantWorkflowRuntime.session.completeEvent(
      'member.payment.refund.open',
    );
    final input = await showTopGymDialog<_RefundInput>(
      context: context,
      builder: (_) => _RefundDialog(maxMinor: max),
    );
    if (input == null) return;
    try {
      await ref
          .read(gymRepositoryProvider)
          .refund(
            paymentId: p.id,
            actor: widget.actorId,
            amountMinor: input.amountMinor,
            method: input.method,
            reason: input.reason,
            refundedAt: input.at,
            authorized: true,
          );
      AssistantWorkflowRuntime.session.completeEvent(
        'member.payment.refund.saved',
      );
      widget.onChanged();
      if (mounted) {
        setState(() {
          details = _load();
        });
      }
    } catch (e) {
      if (mounted) {
        _message(
          L10n.t('couldNotRecordRefunda3b68a', [L10n.current.error(e)]),
          type: TopGymNotificationType.error,
        );
      }
    }
  }

  Future<void> _adjust(MemberDetails d) async {
    final subscriptions = d.subscriptions;
    if (subscriptions.isEmpty) return;
    final input = await showTopGymDialog<_AdjustmentInput>(
      context: context,
      builder: (_) => _AdjustmentDialog(subscriptions: subscriptions),
    );
    if (input == null) return;
    try {
      await ref
          .read(gymRepositoryProvider)
          .adjustBalance(
            subscriptionId: input.subscriptionId,
            actor: widget.actorId,
            amountMinor: input.amountMinor,
            waiver: input.waiver,
            reason: input.reason,
            authorized: true,
            at: ref.read(businessClockProvider).nowUtc(),
          );
      widget.onChanged();
      if (mounted) {
        setState(() {
          details = _load();
        });
      }
    } catch (e) {
      if (mounted) {
        _message(
          L10n.t('couldNotSaveAdjustmentb2ee53', [L10n.current.error(e)]),
          type: TopGymNotificationType.error,
        );
      }
    }
  }

  Future<void> _freeze(MemberDetails d) async {
    final clock = ref.read(businessClockProvider);
    final today = dateOnly(clock.cairoDate(clock.nowUtc()));
    final active =
        d.subscriptions.where((subscription) {
            return subscription.status == 'active' &&
                !today.isBefore(subscription.startDate) &&
                !today.isAfter(subscription.endDateInclusive);
          }).toList()
          ..sort((left, right) => right.startDate.compareTo(left.startDate));
    if (active.isEmpty) {
      _message(
        L10n.t('thereIsNoActiveMembershipTo562bb6'),
        type: TopGymNotificationType.warning,
      );
      return;
    }
    try {
      final saved = await _showFreezeWorkflow(
        context,
        repository: ref.read(gymRepositoryProvider),
        details: d,
        subscription: active.first,
        actorId: widget.actorId,
        clock: clock,
      );
      if (saved) {
        widget.onChanged();
        if (mounted) {
          setState(() {
            details = _load();
          });
          _message(L10n.t('membershipFreezeRecorded0d4c0a'));
        }
      } else {
        _cancelAbandonedMemberWorkflow('member.subscription.freeze');
      }
    } catch (error, stackTrace) {
      _cancelAbandonedMemberWorkflow('member.subscription.freeze');
      debugPrint('Unable to freeze membership: $error\n$stackTrace');
      if (mounted) {
        _message(
          L10n.t('couldNotFreezeMembership944673', [L10n.current.error(error)]),
          type: TopGymNotificationType.error,
        );
      }
    }
  }

  Future<void> _cancelFreeze(String id) async {
    final reason = await _reason(
      L10n.t('reasonForCancellingTheFreezeAndf79e49'),
    );
    if (reason == null) return;
    try {
      await ref
          .read(gymRepositoryProvider)
          .cancelFreeze(
            freezeId: id,
            actor: widget.actorId,
            reason: reason,
            at: ref.read(businessClockProvider).nowUtc(),
            authorized: true,
          );
      widget.onChanged();
      if (mounted) {
        setState(() {
          details = _load();
        });
      }
    } catch (e) {
      if (mounted) {
        _message(
          L10n.t('couldNotCancelFreezeded7c0', [L10n.current.error(e)]),
          type: TopGymNotificationType.error,
        );
      }
    }
  }

  Future<void> _resumeFreeze(String id) async {
    if (!await _confirmDialog(
      context,
      L10n.t('resumeThisMembershipdf34ce'),
      L10n.t('theActiveFreezeWillEndTodaybe7b27'),
    )) {
      return;
    }
    final clock = ref.read(businessClockProvider);
    try {
      await ref
          .read(gymRepositoryProvider)
          .resumeFreeze(
            freezeId: id,
            actor: widget.actorId,
            at: clock.cairoDate(clock.nowUtc()),
          );
      AssistantWorkflowRuntime.session.completeEvent(
        'member.subscription.unfreeze.saved',
      );
      widget.onChanged();
      if (mounted) {
        setState(() {
          details = _load();
        });
      }
    } catch (e) {
      if (mounted) {
        _message(
          L10n.t('couldNotResumeMembership368665', [L10n.current.error(e)]),
          type: TopGymNotificationType.error,
        );
      }
    }
  }

  Future<void> _cancelSubscription(Subscription sub) async {
    final reason = await _reason(L10n.t('membershipCancellationReason3cae4e'));
    if (reason == null) return;
    try {
      await ref
          .read(gymRepositoryProvider)
          .cancelSubscription(
            subscriptionId: sub.id,
            actor: widget.actorId,
            effectiveAt: ref.read(businessClockProvider).nowUtc(),
            reason: reason,
          );
      widget.onChanged();
      if (mounted) {
        setState(() {
          details = _load();
        });
      }
    } catch (e) {
      if (mounted) {
        _message(
          L10n.t('couldNotCancelMembershipae3fa0', [L10n.current.error(e)]),
          type: TopGymNotificationType.error,
        );
      }
    }
  }

  Future<void> _restoreSubscription(Subscription sub) async {
    if (!await _confirmDialog(
      context,
      L10n.t('restoreThisMembership53b17e'),
      L10n.t('noPaymentsWillBeRecreated3cd5f5'),
    )) {
      return;
    }
    try {
      await ref
          .read(gymRepositoryProvider)
          .restoreSubscription(
            subscriptionId: sub.id,
            actor: widget.actorId,
            now: ref.read(businessClockProvider).nowUtc(),
            authorized: true,
          );
      widget.onChanged();
      if (mounted) {
        setState(() {
          details = _load();
        });
      }
    } catch (e) {
      if (mounted) {
        _message(
          L10n.t('couldNotRestoreMembershipbf5d05', [L10n.current.error(e)]),
          type: TopGymNotificationType.error,
        );
      }
    }
  }

  Future<String?> _reason(String title) async {
    var reason = '';
    return showTopGymDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: TextField(
            key: const ValueKey('member-action-reason'),
            maxLines: 3,
            onChanged: (value) => setDialogState(() => reason = value),
            decoration: InputDecoration(
              labelText: L10n.t('reasonRequired74c124'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(L10n.t('cancele776b0')),
            ),
            FilledButton(
              key: const ValueKey('member-action-reason-save'),
              onPressed: reason.trim().isEmpty
                  ? null
                  : () => Navigator.pop(context, reason.trim()),
              child: Text(L10n.t('save56ee6e')),
            ),
          ],
        ),
      ),
    );
  }

  void _message(
    String text, {
    TopGymNotificationType type = TopGymNotificationType.success,
  }) {
    TopGymNotification.show(context, text, type: type);
  }
}

void _showSubscriptionPrintDialog(
  BuildContext context,
  Member member,
  Subscription? subscription,
) {
  showTopGymDialog<void>(
    context: context,
    builder: (_) =>
        _SubscriptionPrintPreview(member: member, subscription: subscription),
  );
}

class _MemberQrDialog extends StatelessWidget {
  const _MemberQrDialog({required this.member});
  final Member member;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(L10n.tr(context, 'memberQr462e6c')),
    content: SizedBox(
      width: 330,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 240,
            height: 240,
            child: FittedBox(
              child: QrImageView(
                data: const LogicFitPrintService().memberQrPayload(member),
                version: QrVersions.auto,
                size: 240,
                backgroundColor: Colors.white,
                errorCorrectionLevel: QrErrorCorrectLevel.M,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SelectableText(member.memberCode),
          const SizedBox(height: 8),
          Text(
            L10n.tr(context, 'useThisCodeToFindThe6f136f'),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
    actions: [
      OutlinedButton.icon(
        onPressed: () => _printMemberQr(context, member),
        icon: const Icon(Icons.print_outlined),
        label: Text(L10n.tr(context, 'printa37bb6')),
      ),
      OutlinedButton.icon(
        onPressed: () => _saveMemberQrPdf(context, member),
        icon: const Icon(Icons.picture_as_pdf_outlined),
        label: Text(L10n.tr(context, 'savePdfd65acb')),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context),
        child: Text(L10n.tr(context, 'close5bf826')),
      ),
    ],
  );
}

class _MemberRowIconButton extends StatelessWidget {
  const _MemberRowIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.disabledReason,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final String? disabledReason;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 36,
    child: IconButton(
      tooltip: onPressed == null && disabledReason != null
          ? '$tooltip — $disabledReason'
          : tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
      style: IconButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
        minimumSize: const Size.square(36),
        maximumSize: const Size.square(36),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    ),
  );
}

Future<void> _printMemberQr(BuildContext context, Member member) async {
  try {
    final settings = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(systemSettingsProvider);
    final service = const LogicFitPrintService();
    final bytes = await service.buildMemberQrPdf(
      member: member,
      settings: settings,
    );
    await service.printPdf(bytes);
  } catch (error) {
    if (context.mounted) {
      TopGymNotification.show(
        context,
        L10n.tr(context, 'couldNotPrintMemberQr9781eb', [
          L10n.of(context).error(error),
        ]),
        type: TopGymNotificationType.error,
      );
    }
  }
}

Future<void> _saveMemberQrPdf(BuildContext context, Member member) async {
  try {
    final settings = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(systemSettingsProvider);
    final service = const LogicFitPrintService();
    final bytes = await service.buildMemberQrPdf(
      member: member,
      settings: settings,
    );
    final path = await service.savePdf(
      bytes: bytes,
      suggestedName: 'LogicFit-QR-${member.memberCode}',
    );
    if (path != null && context.mounted) {
      TopGymNotification.show(
        context,
        L10n.tr(context, 'pdfSaved351fa8', [path]),
        type: TopGymNotificationType.success,
      );
    }
  } catch (error) {
    if (context.mounted) {
      TopGymNotification.show(
        context,
        L10n.tr(context, 'couldNotSaveMemberQrPdfba9649', [
          L10n.of(context).error(error),
        ]),
        type: TopGymNotificationType.error,
      );
    }
  }
}

class _SubscriptionPrintPreview extends StatelessWidget {
  const _SubscriptionPrintPreview({
    required this.member,
    required this.subscription,
  });
  final Member member;
  final Subscription? subscription;

  @override
  Widget build(BuildContext context) => _BrandedPrintPreview(
    title: L10n.tr(context, 'membershipDocumente6d7eb'),
    suggestedName: 'LogicFit-Subscription-${member.memberCode}',
    buildPdf: (settings) => const LogicFitPrintService().buildSubscriptionPdf(
      member: member,
      subscription: subscription,
      settings: settings,
    ),
    preview: (context, settings) {
      final sub = subscription;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _printPreviewRow(L10n.tr(context, 'memberNamecd9e58'), member.name),
          _printPreviewRow(
            L10n.tr(context, 'memberCode94741d'),
            member.memberCode,
          ),
          _printPreviewRow(L10n.tr(context, 'phoneNumber211cce'), member.phone),
          if (sub != null) ...[
            const Divider(height: 20),
            _printPreviewRow(
              L10n.tr(context, 'packagebcbc89'),
              sub.planNameSnapshot,
            ),
            _printPreviewRow(
              L10n.tr(context, 'membershipTypeba6625'),
              sub.membershipTypeNameSnapshot,
            ),
            _printPreviewRow(
              L10n.tr(context, 'durationfbd816'),
              '${_date(sub.startDate)} — ${_date(sub.endDateInclusive)}',
            ),
            _printPreviewRow(
              L10n.tr(context, 'originalPrice351ce2'),
              _money(sub.originalPriceMinor),
            ),
            _printPreviewRow(
              L10n.tr(context, 'discount57092d'),
              _money(sub.originalPriceMinor - sub.finalPriceMinor),
            ),
            _printPreviewRow(
              L10n.tr(context, 'totalAmountDue1eae39'),
              _money(sub.finalPriceMinor),
            ),
          ] else
            Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text(
                L10n.tr(context, 'noRecordedMembershipForThisMember035b48'),
              ),
            ),
          const SizedBox(height: 12),
          Center(
            child: SizedBox.square(
              dimension: 104,
              child: QrImageView(
                data: const LogicFitPrintService().memberQrPayload(member),
                size: 104,
                backgroundColor: Colors.white,
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _PaymentReceiptPreview extends StatelessWidget {
  const _PaymentReceiptPreview({
    required this.member,
    required this.subscription,
    required this.payment,
  });
  final Member member;
  final Subscription subscription;
  final Payment payment;

  @override
  Widget build(BuildContext context) => _BrandedPrintPreview(
    title: L10n.tr(context, 'paymentReceipt81f5c7'),
    suggestedName: 'LogicFit-Receipt-${payment.id}',
    buildPdf: (settings) => const LogicFitPrintService().buildPaymentReceiptPdf(
      member: member,
      subscription: subscription,
      payment: payment,
      settings: settings,
    ),
    preview: (context, settings) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _printPreviewRow(L10n.tr(context, 'memberNamecd9e58'), member.name),
        _printPreviewRow(
          L10n.tr(context, 'memberCode94741d'),
          member.memberCode,
        ),
        _printPreviewRow(
          L10n.tr(context, 'packagebcbc89'),
          subscription.planNameSnapshot,
        ),
        _printPreviewRow(
          L10n.tr(context, 'paymentMethodc37662'),
          payment.method == 'cash'
              ? L10n.tr(context, 'cashbaaa80')
              : L10n.tr(context, 'transfer0326e4'),
        ),
        _printPreviewRow(
          L10n.tr(context, 'collectionDatefbb60d'),
          _date(payment.paidAt),
        ),
        _printPreviewRow(
          L10n.tr(context, 'amountCollected24b270'),
          _money(payment.amountMinor),
        ),
        if (payment.voidedAt != null)
          _printPreviewRow(
            L10n.tr(context, 'statusd63704'),
            L10n.tr(context, 'cancelled91b1e1'),
          ),
      ],
    ),
  );
}

class _BrandedPrintPreview extends StatefulWidget {
  const _BrandedPrintPreview({
    required this.title,
    required this.suggestedName,
    required this.buildPdf,
    required this.preview,
  });
  final String title;
  final String suggestedName;
  final Future<Uint8List> Function(SystemSettings settings) buildPdf;
  final Widget Function(BuildContext context, SystemSettings settings) preview;

  @override
  State<_BrandedPrintPreview> createState() => _BrandedPrintPreviewState();
}

class _BrandedPrintPreviewState extends State<_BrandedPrintPreview> {
  bool busy = false;
  String? error;
  String? savedPath;

  SystemSettings get _settings => ProviderScope.containerOf(
    context,
    listen: false,
  ).read(systemSettingsProvider);

  Future<Uint8List> _createDocument() => widget.buildPdf(_settings);

  Future<void> _print() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
      savedPath = null;
    });
    try {
      final bytes = await _createDocument();
      final printed = await const LogicFitPrintService().printPdf(bytes);
      if (mounted && !printed) {
        setState(() => error = L10n.t('noPrinterSelected63e09a'));
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error = L10n.t('printingFailed00a6d9', [L10n.current.error(e)]),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _savePdf() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
      savedPath = null;
    });
    try {
      final bytes = await _createDocument();
      final path = await const LogicFitPrintService().savePdf(
        bytes: bytes,
        suggestedName: widget.suggestedName,
      );
      if (mounted && path != null) setState(() => savedPath = path);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = L10n.t('couldNotSavePdfFileda787c', [
            L10n.current.error(e),
          ]),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    final primary = Color(settings.primaryColor);
    final onPrimary =
        ThemeData.estimateBrightnessForColor(primary) == Brightness.dark
        ? Colors.white
        : Colors.black87;
    return AlertDialog(
      scrollable: true,
      title: Text(L10n.tr(context, 'previewc1c472', [widget.title])),
      content: SizedBox(
        width: 500,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: primary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Container(
                    width: 4,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Color(settings.secondaryColor),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          settings.clubName,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: onPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        Text(widget.title, style: TextStyle(color: onPrimary)),
                      ],
                    ),
                  ),
                  Icon(Icons.workspace_premium_rounded, color: onPrimary),
                ],
              ),
            ),
            const SizedBox(height: 12),
            widget.preview(context, settings),
            if (busy) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (savedPath != null) ...[
              const SizedBox(height: 8),
              SelectableText(
                L10n.tr(context, 'pdfSavedTo0babfc', [savedPath]),
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: Text(L10n.tr(context, 'close5bf826')),
        ),
        OutlinedButton.icon(
          onPressed: busy ? null : _savePdf,
          icon: const Icon(Icons.picture_as_pdf_outlined),
          label: Text(L10n.tr(context, 'savePdfd65acb')),
        ),
        FilledButton.icon(
          onPressed: busy ? null : _print,
          icon: busy
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.print_outlined),
          label: Text(L10n.tr(context, 'printa37bb6')),
        ),
      ],
    );
  }
}

Widget _printPreviewRow(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    children: [
      Expanded(child: Text(value, textAlign: TextAlign.start)),
      const SizedBox(width: 12),
      Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    ],
  ),
);

class _SubscriptionPicker extends StatelessWidget {
  const _SubscriptionPicker({required this.subscriptions});
  final List<Subscription> subscriptions;
  @override
  Widget build(BuildContext context) => MemberActionDialog(
    title: L10n.tr(context, 'selectMembership350dc7'),
    icon: Icons.card_membership_outlined,
    content: _memberGuideTarget(
      id: 'member.payment.subscription.selector',
      explanationAr:
          'اختر الاشتراك المحدد لتُربط الدفعة به؛ الاختيار لا يسجل التحصيل بمفرده.',
      explanationEn:
          'Select the exact subscription to associate with this payment; selection alone does not record a collection.',
      child: SizedBox(
        width: 520,
        height: (subscriptions.length * 80.0).clamp(
          0.0,
          MediaQuery.sizeOf(context).height * .5,
        ),
        child: ListView(
          shrinkWrap: true,
          children: subscriptions
              .map(
                (s) => MemberHistoryCard(
                  key: ValueKey('member-payment-subscription-${s.id}'),
                  title: Text(s.planNameSnapshot),
                  subtitle: Text(
                    '${s.membershipTypeNameSnapshot} • ${_date(s.startDate)} — ${_date(s.endDateInclusive)} • ${_labelStatus(s.status)}',
                  ),
                  onTap: () {
                    AssistantWorkflowRuntime.session.completeEvent(
                      'member.payment.record.subscription.selected',
                    );
                    Navigator.pop(context, s);
                  },
                ),
              )
              .toList(),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(L10n.tr(context, 'cancele776b0')),
      ),
    ],
  );
}

class _PaymentInput {
  const _PaymentInput(this.amountMinor, this.method, this.paidAt);
  final int amountMinor;
  final PaymentMethod method;
  final DateTime paidAt;
}

class _PaymentEntryDialog extends StatelessWidget {
  const _PaymentEntryDialog();
  @override
  Widget build(BuildContext context) => MemberFinanceForm(
    mode: MemberFinanceMode.payment,
    onSubmit: (amount, method, date, reason, sub, waiver) =>
        Navigator.pop(context, _PaymentInput(amount, method, date)),
  );
}

class _RefundInput {
  const _RefundInput(this.amountMinor, this.method, this.reason, this.at);
  final int amountMinor;
  final PaymentMethod method;
  final String reason;
  final DateTime at;
}

class _RefundDialog extends StatelessWidget {
  const _RefundDialog({required this.maxMinor});
  final int maxMinor;
  @override
  Widget build(BuildContext context) => MemberFinanceForm(
    mode: MemberFinanceMode.refund,
    maxMinor: maxMinor,
    onSubmit: (amount, method, date, reason, sub, waiver) =>
        Navigator.pop(context, _RefundInput(amount, method, reason, date)),
  );
}

class _AdjustmentInput {
  const _AdjustmentInput(
    this.subscriptionId,
    this.amountMinor,
    this.waiver,
    this.reason,
  );
  final String subscriptionId;
  final int amountMinor;
  final bool waiver;
  final String reason;
}

class _AdjustmentDialog extends StatelessWidget {
  const _AdjustmentDialog({required this.subscriptions});
  final List<Subscription> subscriptions;
  @override
  Widget build(BuildContext context) => MemberFinanceForm(
    mode: MemberFinanceMode.adjustment,
    subscriptions: subscriptions,
    onSubmit: (amount, method, date, reason, sub, waiver) =>
        Navigator.pop(context, _AdjustmentInput(sub!, amount, waiver, reason)),
  );
}

Future<bool> _showFreezeWorkflow(
  BuildContext context, {
  required GymRepository repository,
  required MemberDetails details,
  required Subscription? subscription,
  required String actorId,
  required BusinessClock clock,
}) async {
  if (subscription == null) return false;
  final used = details.freezes
      .where((freeze) => freeze.status != 'cancelled')
      .length;
  if (used >= 3) return false;
  AssistantWorkflowRuntime.session.completeEvent(
    'member.subscription.freeze.open',
  );
  final today = clock.cairoDate(clock.nowUtc());
  final dates = await showTopGymDialog<(DateTime, DateTime)>(
    context: context,
    builder: (_) => _FreezeDialog(
      member: details.member,
      subscription: subscription,
      remainingOpportunities: 3 - used,
      start: today,
      today: today,
      endLimit: subscription.endDateInclusive,
    ),
  );
  if (dates == null || !context.mounted) return false;
  final confirmed = await _confirmDialog(
    context,
    L10n.tr(context, 'confirmMembershipFreeze00a4e6'),
    L10n.tr(context, 'theFreezeWillRunFromTo7d5fc6', [
      _date(dates.$1),
      _date(dates.$2),
      3 - used,
    ]),
  );
  if (!confirmed || !context.mounted) return false;
  await repository.createFreeze(
    memberId: details.member.id,
    subscriptionId: subscription.id,
    startDate: dates.$1,
    endDate: dates.$2,
    today: clock.nowUtc(),
    actor: actorId,
  );
  AssistantWorkflowRuntime.session.completeEvent(
    'member.subscription.freeze.saved',
  );
  return true;
}

class _SubscriptionCancellationDialog extends StatefulWidget {
  const _SubscriptionCancellationDialog();

  @override
  State<_SubscriptionCancellationDialog> createState() =>
      _SubscriptionCancellationDialogState();
}

class _SubscriptionCancellationDialogState
    extends State<_SubscriptionCancellationDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(L10n.t('cancelCurrentMembershipc7efa7')),
    content: _memberGuideTarget(
      id: 'member.subscription.cancel.reason',
      explanationAr:
          'سبب الإلغاء مطلوب وغير فارغ؛ يُحفظ السبب مع حالة الاشتراك ولا تُحذف الدفعات السابقة.',
      explanationEn:
          'A non-empty cancellation reason is required and stored with the subscription state; previous payments remain unchanged.',
      child: TextField(
        key: const ValueKey('member-subscription-cancel-reason'),
        controller: _reason,
        autofocus: true,
        maxLines: 3,
        onChanged: (value) {
          setState(() {});
          if (value.trim().isNotEmpty) {
            AssistantWorkflowRuntime.session.completeEvent(
              'member.subscription.cancel.reason.valid',
            );
          }
        },
        decoration: InputDecoration(
          labelText: L10n.t('cancellationReason271557'),
          helperText: L10n.t('paymentHistoryWillRemainUnchangeddd2cca'),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(L10n.t('cancele776b0')),
      ),
      _memberGuideTarget(
        id: 'member.subscription.cancel.confirm',
        explanationAr:
            'تابع بعد مراجعة سبب الإلغاء؛ يحفظ النظام التغيير عبر خدمة الاشتراكات الحالية.',
        explanationEn:
            'Continue after reviewing the reason; the caller saves through the existing subscription service.',
        child: FilledButton(
          key: const ValueKey('member-subscription-cancel-confirm'),
          onPressed: _reason.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _reason.text.trim()),
          child: Text(L10n.t('followUpb1f6bc')),
        ),
      ),
    ],
  );
}

class _FreezeDialog extends StatefulWidget {
  const _FreezeDialog({
    required this.member,
    required this.subscription,
    required this.remainingOpportunities,
    required this.start,
    required this.today,
    required this.endLimit,
  });
  final Member member;
  final Subscription subscription;
  final int remainingOpportunities;
  final DateTime start;
  final DateTime today;
  final DateTime endLimit;
  @override
  State<_FreezeDialog> createState() => _FreezeDialogState();
}

class _FreezeDialogState extends State<_FreezeDialog> {
  late DateTime start = dateOnly(widget.start);
  late DateTime end = start;
  Future<void> pick(bool isStart) async {
    final value = isStart ? start : end;
    final chosen = await showDatePicker(
      context: context,
      initialDate: value,
      firstDate: isStart ? widget.subscription.startDate : start,
      lastDate: isStart ? widget.today : widget.endLimit,
    );
    if (chosen != null) {
      setState(() {
        if (isStart) {
          start = chosen;
          if (end.isBefore(start)) end = start;
        } else {
          end = chosen;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => MemberActionDialog(
    title: L10n.tr(context, 'freezeMembershipc95008'),
    icon: Icons.ac_unit_outlined,
    content: SizedBox(
      width: 470,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.member.name,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text('${widget.member.memberCode} • ${widget.member.phone}'),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(L10n.tr(context, 'currentMembershipf9a69e')),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.subscription.planNameSnapshot} • '
                      '${widget.subscription.membershipTypeNameSnapshot}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      L10n.tr(context, 'expiresbae8d2', [
                        _date(widget.subscription.endDateInclusive),
                      ]),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      L10n.tr(context, 'freezesRemainingOfc33b54', [
                        widget.remainingOpportunities,
                      ]),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            _memberGuideTarget(
              id: 'member.freeze.startDate',
              explanationAr:
                  'بداية التجميد لا تسبق بداية الاشتراك ولا تتجاوز تاريخ اليوم حسب ساعة العمل.',
              explanationEn:
                  'The freeze start cannot precede the subscription or be later than today under the business clock.',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(L10n.tr(context, 'freezeStart24af0f')),
                subtitle: Text(_date(start)),
                trailing: IconButton(
                  tooltip: L10n.tr(context, 'selectStartDate1b77a4'),
                  icon: const Icon(Icons.calendar_month),
                  onPressed: () => pick(true),
                ),
              ),
            ),
            _memberGuideTarget(
              id: 'member.freeze.endDate',
              explanationAr:
                  'نهاية التجميد لا تسبق البداية ولا تتجاوز انتهاء الاشتراك، مع احتساب حد فرص التجميد الحالي.',
              explanationEn:
                  'The freeze end cannot precede the start or exceed membership expiry; the current freeze allowance also applies.',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(L10n.tr(context, 'freezeEnddda772')),
                subtitle: Text(_date(end)),
                trailing: IconButton(
                  tooltip: L10n.tr(context, 'selectEndDatec236a5'),
                  icon: const Icon(Icons.calendar_month),
                  onPressed: () => pick(false),
                ),
              ),
            ),
            Text(
              L10n.tr(context, 'aFreezeMayStartTodayOr508d6f'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(L10n.tr(context, 'cancele776b0')),
      ),
      _memberGuideTarget(
        id: 'member.freeze.review',
        explanationAr:
            'يتحقق من مدى التواريخ ثم يفتح التأكيد؛ الحفظ لا يحدث إلا بعد التأكيد ونجاح المستودع.',
        explanationEn:
            'Validates the date range and opens confirmation; saving occurs only after confirmation and repository success.',
        child: FilledButton(
          key: const ValueKey('member-freeze-review'),
          onPressed:
              end.isBefore(start) ||
                  start.isAfter(widget.today) ||
                  start.isBefore(widget.subscription.startDate) ||
                  end.isAfter(widget.endLimit)
              ? null
              : () => Navigator.pop(context, (start, end)),
          child: Text(L10n.tr(context, 'reviewFreezee73861')),
        ),
      ),
    ],
  );
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
  });
  final IconData icon;
  final String title, detail;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 44,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 10),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(detail, textAlign: TextAlign.center),
            ?action,
          ],
        ),
      ),
    ),
  );
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.status});
  final String status;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground = TopGymSemanticColors.subscriptionStatus(
      status,
      dark: dark,
    );
    return Semantics(
      label: L10n.tr(context, 'membershipStatus9b0434', [_labelStatus(status)]),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: foreground.withValues(alpha: dark ? .16 : .1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          _labelStatus(status),
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            color: foreground,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

String _labelStatus(String status) => switch (status) {
  'active' => L10n.t('active41b054'),
  'expiring' => L10n.t('expiringSoon64a41a'),
  'expired' => L10n.t('expireda6ed2a'),
  'frozen' => L10n.t('frozenf71313'),
  'unsubscribed' => L10n.t('noActiveMembership820349'),
  'archived' => L10n.t('archived9742be'),
  'queued' => L10n.t('upcoming7d08ec'),
  'cancelled' => L10n.t('cancelled91b1e1'),
  _ => status,
};
String _normalize(String text) {
  var value = text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
  const map = {
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
    '۰': '0',
    '۱': '1',
    '۲': '2',
    '۳': '3',
    '۴': '4',
    '۵': '5',
    '۶': '6',
    '۷': '7',
    '۸': '8',
    '۹': '9',
    'أ': 'ا',
    'إ': 'ا',
    'آ': 'ا',
    'ى': 'ي',
  };
  map.forEach((a, b) => value = value.replaceAll(a, b));
  return value;
}

String _date(DateTime? value) =>
    value == null ? '—' : TopGymDisplayFormat.date(value);
String _time(DateTime value) => TopGymDisplayFormat.time(value.toLocal());
String _money(int amountMinor) => TopGymDisplayFormat.moneyMinor(amountMinor);

Future<bool> _confirmDialog(
  BuildContext context,
  String title,
  String body,
) async =>
    await showTopGymDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(L10n.tr(context, 'cancele776b0')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(L10n.tr(context, 'confirm911aaf')),
          ),
        ],
      ),
    ) ??
    false;
