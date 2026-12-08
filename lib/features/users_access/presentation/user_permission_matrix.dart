import 'package:flutter/material.dart';

import '../../../app/navigation/app_route_registry.dart';
import '../../../app/navigation/guided_workflow_engine.dart';
import '../../../app/widgets/top_gym_notification.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../../../security/app_permission_catalog.dart';
import '../data/users_access_repository.dart';

Widget _permissionGuideTarget({
  required String id,
  required Widget child,
  required String explanationAr,
  required String explanationEn,
}) => GuideTarget(
  id: id,
  route: AppRouteId.usersAccess,
  explanationAr: explanationAr,
  explanationEn: explanationEn,
  child: child,
);

class UserPermissionMatrix extends StatefulWidget {
  const UserPermissionMatrix({
    required this.actorId,
    required this.accounts,
    required this.repository,
    required this.onSaved,
    super.key,
  });

  final String actorId;
  final Future<List<UserAccessAccount>> accounts;
  final UsersAccessRepository repository;
  final VoidCallback onSaved;

  @override
  State<UserPermissionMatrix> createState() => _UserPermissionMatrixState();
}

class _UserPermissionMatrixState extends State<UserPermissionMatrix> {
  String? _selectedId;
  String? _loadedFor;
  String? _draftLoadedFor;
  Future<UserPermissionSnapshot>? _snapshot;
  Set<String> _selected = {};
  bool _saving = false;

  Future<UserPermissionSnapshot> _load(String userId) {
    if (_loadedFor != userId || _snapshot == null) {
      _loadedFor = userId;
      _draftLoadedFor = null;
      _selected = {};
      _snapshot = widget.repository.loadPermissions(
        actorId: widget.actorId,
        targetUserId: userId,
      );
    }
    return _snapshot!;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<UserAccessAccount>>(
    future: widget.accounts,
    builder: (context, accountsSnapshot) {
      if (accountsSnapshot.hasError) {
        return Center(child: Text(L10n.tr(context, 'userSaveFailed')));
      }
      if (!accountsSnapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final accounts = accountsSnapshot.data!
          .where((item) => item.account.role != 'owner')
          .toList(growable: false);
      if (accounts.isEmpty) {
        return Center(child: Text(L10n.tr(context, 'noStaffForPermissions')));
      }
      final target = accounts.where((item) => item.account.id == _selectedId);
      final selected = target.isEmpty ? accounts.first : target.first;
      if (_selectedId != selected.account.id) {
        _selectedId = selected.account.id;
      }
      return FutureBuilder<UserPermissionSnapshot>(
        future: _load(selected.account.id),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text(L10n.tr(context, 'userSaveFailed')));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_draftLoadedFor != selected.account.id) {
            _selected = {...snapshot.data!.current};
            _draftLoadedFor = selected.account.id;
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 10),
                child: Text(
                  L10n.tr(context, 'roleManagementTitle'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _permissionGuideTarget(
                        id: 'employee.permissions.employee',
                        explanationAr:
                            'اختر حساب موظف نشطًا غير المالك لعرض صلاحياته الحالية.',
                        explanationEn:
                            'Select an active non-owner employee account to inspect its current permissions.',
                        child: SizedBox(
                          width: 330,
                          child: DropdownButtonFormField<String>(
                            key: ValueKey(
                              'permission-user-${selected.account.id}',
                            ),
                            isExpanded: true,
                            initialValue: selected.account.id,
                            decoration: InputDecoration(
                              labelText: L10n.tr(context, 'permissionEmployee'),
                              prefixIcon: const Icon(
                                Icons.person_outline_rounded,
                              ),
                            ),
                            items: [
                              for (final account in accounts)
                                DropdownMenuItem(
                                  value: account.account.id,
                                  child: Text(
                                    '${account.account.displayName} · ${account.account.username}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: _saving
                                ? null
                                : (value) => setState(() {
                                    _selectedId = value;
                                    _loadedFor = null;
                                    _draftLoadedFor = null;
                                    _snapshot = null;
                                    _selected = {};
                                  }),
                          ),
                        ),
                      ),
                      Chip(
                        avatar: const Icon(Icons.badge_outlined, size: 17),
                        label: Text(_roleName(context, selected.account.role)),
                      ),
                      OutlinedButton.icon(
                        onPressed: _saving
                            ? null
                            : () => setState(() {
                                _selected = {
                                  for (final screen
                                      in AppPermissionCatalog.screens)
                                    if (!screen.ownerOnly) ...{
                                      screen.viewCode,
                                      for (final action in screen.actions)
                                        if (!AppPermissionCatalog.isOwnerOnly(
                                          action,
                                        ))
                                          action,
                                    },
                                };
                              }),
                        icon: const Icon(Icons.select_all_rounded),
                        label: Text(L10n.tr(context, 'permissionSelectAll')),
                      ),
                      OutlinedButton.icon(
                        onPressed: _saving ? null : _restoreDefaults,
                        icon: const Icon(Icons.restart_alt_rounded),
                        label: Text(
                          L10n.tr(context, 'permissionResetDefaults'),
                        ),
                      ),
                      _permissionGuideTarget(
                        id: 'employee.permissions.save',
                        explanationAr:
                            'يحفظ تغييرات الصلاحيات بعد التحقق من بقاء شاشة واحدة على الأقل ومنع تفويض صلاحيات المالك.',
                        explanationEn:
                            'Saves permission changes after enforcing at least one visible screen and preventing delegation of owner-only permissions.',
                        child: FilledButton.icon(
                          key: const ValueKey('permissionSave'),
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? const SizedBox.square(
                                  dimension: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.save_outlined),
                          label: Text(L10n.tr(context, 'permissionSave')),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _permissionGuideTarget(
                  id: 'employee.permissions.matrix',
                  explanationAr:
                      'تعرض المصفوفة صلاحيات عرض كل شاشة وصلاحيات إجراءاتها. صلاحيات المالك غير قابلة للتفويض.',
                  explanationEn:
                      'The matrix lists screen visibility and per-action permissions. Owner-only permissions cannot be delegated.',
                  child: ListView.separated(
                    itemCount: AppPermissionCatalog.screens.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final screen = AppPermissionCatalog.screens[index];
                      final route = AppRouteRegistry.routes.where(
                        (item) => item.id.name == screen.routeId,
                      );
                      final title = route.isEmpty
                          ? screen.routeId
                          : L10n.tr(context, route.first.labelKey);
                      final protected = screen.ownerOnly;
                      final screenEnabled = _selected.contains(screen.viewCode);
                      return Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: ExpansionTile(
                          key: ValueKey('permission-screen-${screen.routeId}'),
                          initiallyExpanded: false,
                          leading: Icon(
                            protected
                                ? Icons.lock_outline_rounded
                                : Icons.dashboard_customize_outlined,
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                L10n.tr(context, 'permissionScreenVisibility'),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              Checkbox(
                                key: ValueKey(
                                  'permission-${selected.account.id}-${screen.viewCode}',
                                ),
                                value: _selected.contains(screen.viewCode),
                                onChanged: protected || _saving
                                    ? null
                                    : (value) => _toggle(
                                        screen.viewCode,
                                        value == true,
                                      ),
                              ),
                            ],
                          ),
                          subtitle: protected
                              ? Text(L10n.tr(context, 'permissionOwnerOnly'))
                              : Text(
                                  L10n.tr(context, 'permissionActionsControl'),
                                ),
                          children: [
                            if (protected)
                              ListTile(
                                dense: true,
                                leading: const Icon(Icons.info_outline_rounded),
                                title: Text(
                                  L10n.tr(
                                    context,
                                    'permissionOwnerOnlyExplanation',
                                  ),
                                ),
                              ),
                            for (final code in screen.actions)
                              CheckboxListTile(
                                key: ValueKey(
                                  'permission-${selected.account.id}-$code',
                                ),
                                dense: true,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                title: Text(_actionLabel(context, code)),
                                value: _selected.contains(code),
                                onChanged:
                                    protected ||
                                        AppPermissionCatalog.isOwnerOnly(
                                          code,
                                        ) ||
                                        !screenEnabled ||
                                        _saving
                                    ? null
                                    : (value) => _toggle(code, value == true),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );

  void _toggle(String code, bool enabled) => setState(() {
    if (enabled) {
      _selected.add(code);
    } else {
      _selected.remove(code);
    }
  });

  Future<void> _save() async {
    final id = _selectedId;
    if (id == null || _saving) return;
    final hasVisibleScreen = AppPermissionCatalog.screens.any(
      (screen) => !screen.ownerOnly && _selected.contains(screen.viewCode),
    );
    if (!hasVisibleScreen) {
      TopGymNotification.show(
        context,
        L10n.tr(context, 'permissionKeepOneScreen'),
        type: TopGymNotificationType.error,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.repository.savePermissions(
        actorId: widget.actorId,
        targetUserId: id,
        allowedCodes: _selected,
      );
      if (!mounted) return;
      widget.onSaved();
      AssistantWorkflowRuntime.session.completeEvent(
        'employee.permissions.update.saved',
      );
      TopGymNotification.show(
        context,
        L10n.tr(context, 'permissionSaveSuccess'),
        type: TopGymNotificationType.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      TopGymNotification.show(
        context,
        L10n.of(context).error(error),
        type: TopGymNotificationType.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _restoreDefaults() async {
    final id = _selectedId;
    if (id == null || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.repository.resetPermissionsToRoleDefaults(
        actorId: widget.actorId,
        targetUserId: id,
      );
      _loadedFor = null;
      _draftLoadedFor = null;
      _snapshot = null;
      _selected = {};
      if (mounted) setState(() {});
      if (mounted) {
        TopGymNotification.show(
          context,
          L10n.tr(context, 'permissionDefaultsRestored'),
          type: TopGymNotificationType.success,
        );
      }
    } on Object catch (error) {
      if (mounted) {
        TopGymNotification.show(
          context,
          L10n.of(context).error(error),
          type: TopGymNotificationType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

String _roleName(BuildContext context, String role) => switch (role) {
  'manager' => L10n.tr(context, 'managerRole'),
  'staff' => L10n.tr(context, 'staffRole'),
  _ => role,
};

String _actionLabel(BuildContext context, String code) {
  final key = switch (code) {
    AppPermissionCatalog.membersCreate ||
    AppPermissionCatalog.sessionsCreate => 'permissionCreate',
    AppPermissionCatalog.membersEdit ||
    AppPermissionCatalog.packagesEdit ||
    AppPermissionCatalog.pricesEdit ||
    AppPermissionCatalog.typesEdit => 'permissionEdit',
    AppPermissionCatalog.membersDetails => 'permissionDetails',
    AppPermissionCatalog.membersRenew => 'permissionRenew',
    AppPermissionCatalog.membersPayment => 'permissionRecordPayment',
    AppPermissionCatalog.membersRefund => 'permissionRefund',
    AppPermissionCatalog.membersDiscount => 'permissionDiscount',
    AppPermissionCatalog.membersAdjustment => 'permissionAdjustBalance',
    AppPermissionCatalog.membersFreeze => 'permissionFreeze',
    AppPermissionCatalog.membersFreezeCancel => 'permissionCancelFreeze',
    AppPermissionCatalog.membersSubscriptionCancel ||
    AppPermissionCatalog.sessionsCancel => 'permissionCancel',
    AppPermissionCatalog.membersArchive => 'permissionArchive',
    AppPermissionCatalog.membersRestore ||
    AppPermissionCatalog.membersSubscriptionRestore => 'permissionRestore',
    AppPermissionCatalog.membersPrint ||
    AppPermissionCatalog.sessionsPrint => 'permissionPrint',
    AppPermissionCatalog.membersQr => 'permissionQr',
    AppPermissionCatalog.subscriptionCreate => 'permissionCreateSubscription',
    AppPermissionCatalog.subscriptionCorrect => 'permissionCorrectSubscription',
    AppPermissionCatalog.subscriptionChangeDates =>
      'permissionCorrectSubscription',
    AppPermissionCatalog.attendanceCheckIn => 'permissionCheckIn',
    AppPermissionCatalog.attendanceCheckOut => 'permissionCheckOut',
    AppPermissionCatalog.attendanceOverride => 'permissionAttendanceOverride',
    AppPermissionCatalog.attendanceHistory => 'permissionAttendanceHistory',
    AppPermissionCatalog.packagesCreate ||
    AppPermissionCatalog.pricesCreate ||
    AppPermissionCatalog.typesCreate => 'permissionCreate',
    AppPermissionCatalog.packagesStatus ||
    AppPermissionCatalog.pricesStatus ||
    AppPermissionCatalog.typesStatus => 'permissionChangeStatus',
    AppPermissionCatalog.packagesDeleteArchive ||
    AppPermissionCatalog.pricesDeleteArchive ||
    AppPermissionCatalog.typesDeleteArchive => 'permissionArchive',
    AppPermissionCatalog.workoutPlansDelete ||
    AppPermissionCatalog.nutritionPlansDelete => 'permissionHardDelete',
    AppPermissionCatalog.sessionsPriceManage => 'permissionManageSessionPrices',
    AppPermissionCatalog.expensesCreate => 'permissionCreateExpense',
    AppPermissionCatalog.expensesEdit => 'permissionEditExpense',
    AppPermissionCatalog.expensesDelete => 'permissionVoidExpense',
    AppPermissionCatalog.sessionsCollect => 'permissionCollect',
    AppPermissionCatalog.reportsFinancial => 'permissionFinancialData',
    AppPermissionCatalog.reportsExport ||
    AppPermissionCatalog.storeReports => 'permissionExport',
    AppPermissionCatalog.branchesManage => 'permissionManageBranches',
    AppPermissionCatalog.branchesClassify => 'permissionClassifyMembers',
    AppPermissionCatalog.settingsManage => 'permissionManageSettings',
    AppPermissionCatalog.storeProductsManage => 'permissionManageProducts',
    AppPermissionCatalog.storeSales => 'permissionSell',
    AppPermissionCatalog.storeCollect => 'permissionCollect',
    AppPermissionCatalog.storePurchases => 'permissionManagePurchases',
    AppPermissionCatalog.storeInventory => 'permissionManageInventory',
    AppPermissionCatalog.storeCustomers => 'permissionManageCustomers',
    AppPermissionCatalog.storeReturns => 'permissionManageReturns',
    'users.accounts.manage' => 'permissionManageUserAccounts',
    'users.permissions.manage' => 'permissionManagePermissions',
    'users.audit.view' => 'permissionViewAudit',
    'dashboard.addMember' => 'permissionCreate',
    'dashboard.addSession' => 'permissionCreate',
    'dashboard.quickCheckIn' => 'permissionCheckIn',
    _ => 'permissionAction',
  };
  return L10n.tr(context, key);
}
