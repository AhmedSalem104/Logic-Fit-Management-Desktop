import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/navigation/navigation_service.dart';
import '../../../app/navigation/app_route_registry.dart';
import '../../../app/navigation/guided_workflow_engine.dart';
import '../../../app/theme/top_gym_theme.dart';
import '../../../app/widgets/top_gym_notification.dart';
import '../../../app/widgets/user_avatar.dart';
import '../../../app/widgets/member_photo_picker.dart';
import '../../../app/services/member_photo_storage.dart';
import '../../../data/local/app_database.dart';
import '../../../domain/phone_validation_service.dart';
import '../../../features/branches/domain/branch_constants.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';
import '../../../security/local_auth_service.dart';
import '../data/users_access_repository.dart';
import 'user_permission_matrix.dart';

enum _UsersTab { accounts, roles, audit }

enum _AccountFilter { all, active, inactive }

Widget _employeeGuideTarget({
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

void _completeEmployeeActionsMenuOpen() {
  final session = AssistantWorkflowRuntime.session;
  if (session.step?.requiredCompletionEvent ==
      'employee.account.actions.open') {
    session.completeEvent('employee.account.actions.open');
  }
}

class UsersAccessScreen extends ConsumerStatefulWidget {
  const UsersAccessScreen({
    required this.actor,
    required this.isActive,
    this.assistantRecordSelection,
    super.key,
  });

  final LocalStaffSession actor;
  final bool isActive;
  final AssistantRecordSelection? assistantRecordSelection;

  @override
  ConsumerState<UsersAccessScreen> createState() => _UsersAccessScreenState();
}

class _UsersAccessScreenState extends ConsumerState<UsersAccessScreen> {
  _UsersTab _tab = _UsersTab.accounts;
  _AccountFilter _status = _AccountFilter.all;
  StaffRole? _roleFilter;
  String? _branchFilter;
  final _search = TextEditingController();
  Timer? _searchDebounce;
  String _query = '';
  late Future<List<UserAccessAccount>> _accounts;
  late Future<List<Branche>> _branches;
  late Future<List<UserAccessAuditEntry>> _audit;
  int _page = 0;
  int? _handledAssistantRecordRequest;
  static const _pageSize = 10;

  @override
  void initState() {
    super.initState();
    _search.addListener(_onSearchChanged);
    if (widget.actor.role == StaffRole.owner) _reload();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openAssistantRecordIfRequested();
    });
  }

  @override
  void didUpdateWidget(covariant UsersAccessScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.actor.id != widget.actor.id ||
        oldWidget.actor.role != widget.actor.role) {
      _search.clear();
      _query = '';
      if (widget.actor.role == StaffRole.owner) _reload();
    }
    if (widget.assistantRecordSelection?.requestId !=
        oldWidget.assistantRecordSelection?.requestId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openAssistantRecordIfRequested();
      });
    }
  }

  Future<void> _openAssistantRecordIfRequested() async {
    final selection = widget.assistantRecordSelection;
    if (!mounted ||
        widget.actor.role != StaffRole.owner ||
        selection == null ||
        selection.entityType != 'employee' ||
        selection.requestId == _handledAssistantRecordRequest) {
      return;
    }
    _handledAssistantRecordRequest = selection.requestId;
    try {
      final accounts = await _accounts;
      if (!mounted) return;
      final account = accounts
          .where((item) => item.account.id == selection.id)
          .firstOrNull;
      if (account == null) {
        TopGymNotification.show(
          context,
          L10n.tr(context, 'userActionDenied'),
          type: TopGymNotificationType.info,
        );
        return;
      }
      setState(() => _tab = _UsersTab.accounts);
      await _showDetails(account);
    } on Object {
      if (!mounted) return;
      TopGymNotification.show(
        context,
        L10n.tr(context, 'userSaveFailed'),
        type: TopGymNotificationType.info,
      );
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    final repository = ref.read(usersAccessRepositoryProvider);
    setState(() {
      _accounts = repository.listAccounts(actorId: widget.actor.id);
      _branches = repository.listAssignableBranches(actorId: widget.actor.id);
      _audit = repository.listUserAudit(actorId: widget.actor.id);
      _page = 0;
    });
  }

  void _onSearchChanged() {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      setState(() {
        _query = _search.text.trim().toLowerCase();
        _page = 0;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.actor.role != StaffRole.owner) {
      return Center(child: Text(L10n.tr(context, 'userActionDenied')));
    }
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 900;
          final inset = compact ? TopGymSpacing.base : TopGymSpacing.xl;
          return Padding(
            padding: EdgeInsets.fromLTRB(inset, compact ? 12 : 22, inset, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PageHeader(
                  compact: compact,
                  title: L10n.tr(context, 'usersAndAccess'),
                  subtitle: L10n.tr(context, 'usersAccessSubtitle'),
                  onRefresh: _reload,
                  onCreate: () => _createUser(),
                ),
                const SizedBox(height: 14),
                _UsersTabs(
                  selected: _tab,
                  onChanged: (value) {
                    setState(() => _tab = value);
                    if (value == _UsersTab.roles &&
                        AssistantWorkflowRuntime.session.workflow?.id ==
                            'employee.permissions.update') {
                      AssistantWorkflowRuntime.session.completeEvent(
                        'employee.permissions.update.open',
                      );
                    }
                    if (value == _UsersTab.audit &&
                        AssistantWorkflowRuntime.session.workflow?.id ==
                            'employee.audit.review') {
                      AssistantWorkflowRuntime.session.completeEvent(
                        'employee.audit.open',
                      );
                    }
                  },
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: switch (_tab) {
                    _UsersTab.accounts => _accountsPanel(compact),
                    _UsersTab.roles => _rolesPanel(compact),
                    _UsersTab.audit => _auditPanel(compact),
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _accountsPanel(bool compact) => FutureBuilder<List<UserAccessAccount>>(
    future: _accounts,
    builder: (context, accountSnapshot) {
      if (accountSnapshot.hasError) {
        return _LoadState(
          icon: Icons.error_outline_rounded,
          message: L10n.tr(context, 'userSaveFailed'),
          action: _reload,
        );
      }
      if (!accountSnapshot.hasData) {
        return const _LoadState(loading: true);
      }
      final accounts = accountSnapshot.data!;
      return FutureBuilder<List<Branche>>(
        future: _branches,
        builder: (context, branchSnapshot) {
          if (branchSnapshot.hasError) {
            return _LoadState(
              icon: Icons.error_outline_rounded,
              message: L10n.tr(context, 'userSaveFailed'),
              action: _reload,
            );
          }
          if (!branchSnapshot.hasData) return const _LoadState(loading: true);
          final branches = branchSnapshot.data!;
          final filtered = _filteredAccounts(accounts);
          final pages = (filtered.length / _pageSize).ceil();
          final page = _page >= pages && pages > 0 ? pages - 1 : _page;
          final rows = filtered
              .skip(page * _pageSize)
              .take(_pageSize)
              .toList(growable: false);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AccountSummary(accounts: accounts),
              const SizedBox(height: 12),
              _AccountToolbar(
                search: _search,
                status: _status,
                role: _roleFilter,
                branch: _branchFilter,
                branches: branches,
                onStatus: (value) => setState(() {
                  _status = value;
                  _page = 0;
                }),
                onRole: (value) => setState(() {
                  _roleFilter = value;
                  _page = 0;
                }),
                onBranch: (value) => setState(() {
                  _branchFilter = value;
                  _page = 0;
                }),
                onRefresh: _reload,
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _AccountTable(
                  accounts: rows,
                  branches: branches,
                  compact: compact,
                  onDetails: _showDetails,
                  onEdit: _editUser,
                  onResetPassword: _resetPassword,
                  onSetEnabled: _setEnabled,
                ),
              ),
              const SizedBox(height: 8),
              _Pagination(
                total: filtered.length,
                page: page,
                pageCount: pages,
                onChanged: (value) => setState(() => _page = value),
              ),
            ],
          );
        },
      );
    },
  );

  List<UserAccessAccount> _filteredAccounts(List<UserAccessAccount> source) {
    return source
        .where((item) {
          final account = item.account;
          if (_status == _AccountFilter.active && !account.enabled) {
            return false;
          }
          if (_status == _AccountFilter.inactive && account.enabled) {
            return false;
          }
          if (_roleFilter != null && account.role != _roleFilter!.name) {
            return false;
          }
          if (_branchFilter != null &&
              account.role != StaffRole.owner.name &&
              !item.branches.any((branch) => branch.id == _branchFilter)) {
            return false;
          }
          if (_query.isEmpty) return true;
          return account.displayName.toLowerCase().contains(_query) ||
              account.username.toLowerCase().contains(_query) ||
              (account.phone?.contains(_query) ?? false);
        })
        .toList(growable: false);
  }

  Widget _rolesPanel(bool compact) => UserPermissionMatrix(
    actorId: widget.actor.id,
    accounts: _accounts,
    repository: ref.read(usersAccessRepositoryProvider),
    onSaved: _reload,
  );

  Widget _auditPanel(bool compact) => FutureBuilder<List<UserAccessAuditEntry>>(
    future: _audit,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _LoadState(
          icon: Icons.error_outline_rounded,
          message: L10n.tr(context, 'userSaveFailed'),
          action: _reload,
        );
      }
      if (!snapshot.hasData) return const _LoadState(loading: true);
      return _employeeGuideTarget(
        id: 'employee.audit.entries',
        explanationAr:
            'يعرض سجل تدقيق الحسابات والعمليات المنفذة، من دون إظهار كلمات المرور أو أسرار المصادقة.',
        explanationEn:
            'Shows account audit entries and completed operations without exposing passwords or authentication secrets.',
        child: _AuditPanel(entries: snapshot.data!, compact: compact),
      );
    },
  );

  void _completeEmployeeEventIfExpected(String event) {
    final session = AssistantWorkflowRuntime.session;
    if (session.workflow?.id.startsWith('employee.') == true &&
        session.step?.requiredCompletionEvent == event) {
      session.completeEvent(event);
    }
  }

  Future<void> _createUser() async {
    final branches = await _branches;
    if (!mounted) return;
    final outcomeFuture = showDialog<_UserFormOutcome>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _UserFormDialog(
        actor: widget.actor,
        branches: branches,
        onSave: (draft) async {
          StoredMemberPhoto? photo;
          try {
            if (draft.photoBytes != null) {
              photo = await MemberPhotoStorage.local().save(draft.photoBytes!);
            }
            await ref
                .read(localAuthServiceProvider)
                .provisionStaff(
                  actor: widget.actor,
                  username: draft.username,
                  displayName: draft.displayName,
                  phone: draft.phone,
                  password: draft.temporaryPassword,
                  role: draft.role,
                  branchIds: draft.branchIds.toList(growable: false),
                  preferredBranchId: draft.preferredBranchId,
                  mustChangePassword: true,
                  photoPath: photo?.path,
                  photoSizeBytes: photo?.sizeBytes,
                );
          } catch (_) {
            if (photo != null) {
              try {
                await MemberPhotoStorage.local().delete(photo.path);
              } on Object {
                // Keep failed account creation from retaining an orphan image.
              }
            }
            rethrow;
          }
          return draft.temporaryPassword;
        },
      ),
    );
    AssistantWorkflowRuntime.session.completeEvent(
      'employee.account.create.open',
    );
    final outcome = await outcomeFuture;
    if (!mounted || outcome == null) {
      if (AssistantWorkflowRuntime.session.workflow?.id ==
          'employee.account.create') {
        AssistantWorkflowRuntime.session.cancel();
      }
      return;
    }
    AssistantWorkflowRuntime.session.completeEvent(
      'employee.account.create.saved',
    );
    _reload();
    TopGymNotification.show(
      context,
      L10n.tr(context, 'userCreated'),
      type: TopGymNotificationType.success,
    );
    if (outcome.oneTimePassword case final password?) {
      await _showTemporaryPassword(password);
    }
  }

  Future<void> _editUser(UserAccessAccount value) async {
    if (value.account.role == StaffRole.owner.name) return;
    final branches = await _branches;
    if (!mounted) return;
    _completeEmployeeEventIfExpected('employee.account.edit.open');
    final outcome = await showDialog<_UserFormOutcome>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _UserFormDialog(
        actor: widget.actor,
        branches: branches,
        initial: value,
        onSave: (draft) async {
          StoredMemberPhoto? photo;
          try {
            if (draft.photoChanged && draft.photoBytes != null) {
              photo = await MemberPhotoStorage.local().save(draft.photoBytes!);
            }
            await ref
                .read(usersAccessRepositoryProvider)
                .updateStaff(
                  actorId: widget.actor.id,
                  targetUserId: value.account.id,
                  displayName: draft.displayName,
                  phone: draft.phone,
                  role: draft.role,
                  enabled: draft.enabled,
                  branchIds: draft.branchIds,
                  preferredBranchId: draft.preferredBranchId,
                  photoChanged: draft.photoChanged,
                  photoPath: draft.removePhoto ? null : photo?.path,
                  photoSizeBytes: draft.removePhoto ? null : photo?.sizeBytes,
                );
            if (draft.photoChanged && value.account.photoPath != null) {
              try {
                await MemberPhotoStorage.local().delete(
                  value.account.photoPath!,
                );
              } on Object {
                // The committed local path is authoritative.
              }
            }
          } catch (_) {
            if (photo != null) {
              try {
                await MemberPhotoStorage.local().delete(photo.path);
              } on Object {
                // Keep the old account photo referenced after failure.
              }
            }
            rethrow;
          }
          return null;
        },
      ),
    );
    if (!mounted || outcome == null) {
      if (AssistantWorkflowRuntime.session.workflow?.id ==
          'employee.account.edit') {
        AssistantWorkflowRuntime.session.cancel();
      }
      return;
    }
    _completeEmployeeEventIfExpected('employee.account.edit.saved');
    _reload();
    TopGymNotification.show(
      context,
      L10n.tr(context, 'userSaved'),
      type: TopGymNotificationType.success,
    );
  }

  Future<void> _showDetails(UserAccessAccount value) async {
    final action = await showDialog<_UserDetailsAction>(
      context: context,
      builder: (context) => _UserDetailsDialog(value: value),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _UserDetailsAction.edit:
        await _editUser(value);
      case _UserDetailsAction.resetPassword:
        await _resetPassword(value);
    }
  }

  Future<void> _setEnabled(UserAccessAccount value, bool enabled) async {
    final confirmation = showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(L10n.tr(context, 'confirmDisableTitle')),
        content: Text(L10n.tr(context, 'confirmDisableBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(L10n.tr(context, 'cancel')),
          ),
          _employeeGuideTarget(
            id: 'employee.account.status.confirm',
            explanationAr:
                'يؤكد تغيير حالة الحساب بعد مراجعة الاسم والإجراء المطلوب.',
            explanationEn:
                'Confirms the account status change after reviewing the account and requested operation.',
            child: FilledButton(
              key: const ValueKey('employee-account-status-confirm'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                L10n.tr(context, enabled ? 'enableAccount' : 'disableAccount'),
              ),
            ),
          ),
        ],
      ),
    );
    _completeEmployeeEventIfExpected('employee.account.status.confirm.open');
    final confirmed = await confirmation;
    if (confirmed != true || !mounted) {
      if (AssistantWorkflowRuntime.session.workflow?.id ==
          'employee.account.status') {
        AssistantWorkflowRuntime.session.cancel();
      }
      return;
    }
    try {
      final repository = ref.read(usersAccessRepositoryProvider);
      await repository.updateStaff(
        actorId: widget.actor.id,
        targetUserId: value.account.id,
        displayName: value.account.displayName,
        phone: value.account.phone,
        role: StaffRole.values.byName(value.account.role),
        enabled: enabled,
        branchIds: value.branches.map((branch) => branch.id).toSet(),
        preferredBranchId: _preferredBranch(value),
      );
      if (!mounted) return;
      _completeEmployeeEventIfExpected('employee.account.status.saved');
      _reload();
      TopGymNotification.show(
        context,
        L10n.tr(context, enabled ? 'userSaved' : 'disableAccount'),
        type: TopGymNotificationType.success,
      );
    } on Object {
      if (!mounted) return;
      if (AssistantWorkflowRuntime.session.workflow?.id ==
          'employee.account.status') {
        AssistantWorkflowRuntime.session.cancel();
      }
      TopGymNotification.show(
        context,
        L10n.tr(context, 'userSaveFailed'),
        type: TopGymNotificationType.error,
      );
    }
  }

  Future<void> _resetPassword(UserAccessAccount value) async {
    if (value.account.role == StaffRole.owner.name || !value.account.enabled) {
      return;
    }
    try {
      final password = await ref
          .read(localAuthServiceProvider)
          .resetStaffPassword(
            actor: widget.actor,
            targetUserId: value.account.id,
          );
      if (!mounted) return;
      _completeEmployeeEventIfExpected('employee.password.reset.saved');
      _reload();
      TopGymNotification.show(
        context,
        L10n.tr(context, 'passwordResetDone'),
        type: TopGymNotificationType.info,
      );
      await _showTemporaryPassword(password);
    } on Object {
      if (!mounted) return;
      if (AssistantWorkflowRuntime.session.workflow?.id ==
          'employee.account.password.reset') {
        AssistantWorkflowRuntime.session.cancel();
      }
      TopGymNotification.show(
        context,
        L10n.tr(context, 'userSaveFailed'),
        type: TopGymNotificationType.error,
      );
    }
  }

  Future<void> _showTemporaryPassword(String password) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      icon: Icon(
        Icons.key_rounded,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: Text(L10n.tr(context, 'temporaryPassword')),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SelectableText(
              password,
              key: const ValueKey('user-one-time-password'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontFamily: 'Consolas',
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(L10n.tr(context, 'temporaryPasswordShownOnce')),
          ],
        ),
      ),
      actions: [
        FilledButton(
          key: const ValueKey('user-one-time-password-close'),
          onPressed: () => Navigator.pop(context),
          child: Text(L10n.tr(context, 'save56ee6e')),
        ),
      ],
    ),
  );

  String _preferredBranch(UserAccessAccount value) =>
      value.preferredBranchId ?? value.branches.first.id;
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({
    required this.compact,
    required this.title,
    required this.subtitle,
    required this.onRefresh,
    required this.onCreate,
  });
  final bool compact;
  final String title;
  final String subtitle;
  final VoidCallback onRefresh;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (!compact) ...[
                const SizedBox(height: 3),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        IconButton.outlined(
          tooltip: L10n.tr(context, 'refresh'),
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh_rounded),
        ),
        const SizedBox(width: 8),
        _employeeGuideTarget(
          id: 'employee.account.create',
          explanationAr:
              'يفتح نموذج إنشاء حساب موظف جديد. الإنشاء متاح للمالك فقط.',
          explanationEn:
              'Opens the existing new employee account form. Creation is owner-only.',
          child: FilledButton.icon(
            key: const ValueKey('users-create-button'),
            onPressed: onCreate,
            icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
            label: Text(L10n.tr(context, 'createEmployee')),
          ),
        ),
      ],
    );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 14 : 20,
          vertical: compact ? 10 : 14,
        ),
        child: header,
      ),
    );
  }
}

class _UsersTabs extends StatelessWidget {
  const _UsersTabs({required this.selected, required this.onChanged});
  final _UsersTab selected;
  final ValueChanged<_UsersTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final labels = {
      _UsersTab.accounts: L10n.tr(context, 'usersTab'),
      _UsersTab.roles: L10n.tr(context, 'userPermissionsTab'),
      _UsersTab.audit: L10n.tr(context, 'usersAuditTab'),
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final tab in _UsersTab.values) ...[
            if (tab != _UsersTab.values.first)
              const SizedBox(width: TopGymSpacing.sm),
            Builder(
              builder: (context) {
                final chip = ChoiceChip(
                  key: ValueKey('users-tab-${tab.name}'),
                  label: Text(
                    labels[tab]!,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  selected: tab == selected,
                  onSelected: (_) => onChanged(tab),
                  showCheckmark: false,
                  avatar: Icon(switch (tab) {
                    _UsersTab.accounts => Icons.people_alt_outlined,
                    _UsersTab.roles => Icons.admin_panel_settings_outlined,
                    _UsersTab.audit => Icons.history_rounded,
                  }, size: 18),
                );
                if (tab == _UsersTab.accounts) return chip;
                if (tab == _UsersTab.roles) {
                  return _employeeGuideTarget(
                    id: 'employee.permissions.tab',
                    explanationAr:
                        'يفتح مصفوفة تفويض صلاحيات الشاشات والإجراءات لحساب موظف غير المالك.',
                    explanationEn:
                        'Opens the screen and action permission matrix for a non-owner employee account.',
                    child: chip,
                  );
                }
                return _employeeGuideTarget(
                  id: 'employee.audit.tab',
                  explanationAr: 'يفتح سجل تدقيق عمليات حسابات المستخدمين.',
                  explanationEn: 'Opens the audit history for user accounts.',
                  child: chip,
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _AccountSummary extends StatelessWidget {
  const _AccountSummary({required this.accounts});
  final List<UserAccessAccount> accounts;

  @override
  Widget build(BuildContext context) {
    final enabled = accounts.where((value) => value.account.enabled).length;
    final disabled = accounts.length - enabled;
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        _SummaryTile(
          icon: Icons.people_outline_rounded,
          title: L10n.tr(context, 'accountCount'),
          value: TopGymDisplayFormat.number(accounts.length),
        ),
        _SummaryTile(
          icon: Icons.verified_user_outlined,
          title: L10n.tr(context, 'enabledCount'),
          value: TopGymDisplayFormat.number(enabled),
          tint: TopGymSemanticColors.success,
        ),
        _SummaryTile(
          icon: Icons.person_off_outlined,
          title: L10n.tr(context, 'disabledCount'),
          value: TopGymDisplayFormat.number(disabled),
          tint: Theme.of(context).colorScheme.error,
        ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.icon,
    required this.title,
    required this.value,
    this.tint,
  });
  final IconData icon;
  final String title;
  final String value;
  final Color? tint;
  @override
  Widget build(BuildContext context) {
    final color = tint ?? Theme.of(context).colorScheme.primary;
    return Container(
      constraints: const BoxConstraints(minWidth: 140),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.labelSmall),
              Text(
                value,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AccountToolbar extends StatelessWidget {
  const _AccountToolbar({
    required this.search,
    required this.status,
    required this.role,
    required this.branch,
    required this.branches,
    required this.onStatus,
    required this.onRole,
    required this.onBranch,
    required this.onRefresh,
  });
  final TextEditingController search;
  final _AccountFilter status;
  final StaffRole? role;
  final String? branch;
  final List<Branche> branches;
  final ValueChanged<_AccountFilter> onStatus;
  final ValueChanged<StaffRole?> onRole;
  final ValueChanged<String?> onBranch;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: 360,
                  child: _employeeGuideTarget(
                    id: 'employee.account.search',
                    explanationAr:
                        'ابحث في الحسابات المتاحة بالاسم أو اسم الدخول أو رقم الهاتف، ثم تحقق من النتيجة قبل تنفيذ إجراء إداري.',
                    explanationEn:
                        'Search available accounts by display name, username, or phone, then verify the result before an administrative action.',
                    child: TextField(
                      key: const ValueKey('employee-account-search'),
                      controller: search,
                      decoration: InputDecoration(
                        isDense: true,
                        prefixIcon: const Icon(Icons.search_rounded),
                        hintText: L10n.tr(context, 'searchUsers'),
                        suffixIcon: search.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: L10n.tr(context, 'clear'),
                                onPressed: search.clear,
                                icon: const Icon(Icons.close_rounded),
                              ),
                      ),
                    ),
                  ),
                ),
                Wrap(
                  spacing: 4,
                  children: [
                    _FilterChip(
                      label: L10n.tr(context, 'allUsers'),
                      selected: status == _AccountFilter.all,
                      onTap: () => onStatus(_AccountFilter.all),
                    ),
                    _FilterChip(
                      label: L10n.tr(context, 'activeUsers'),
                      selected: status == _AccountFilter.active,
                      onTap: () => onStatus(_AccountFilter.active),
                    ),
                    _FilterChip(
                      label: L10n.tr(context, 'inactiveUsers'),
                      selected: status == _AccountFilter.inactive,
                      onTap: () => onStatus(_AccountFilter.inactive),
                    ),
                    IconButton(
                      tooltip: L10n.tr(context, 'refresh'),
                      onPressed: onRefresh,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Text(
                    '${L10n.tr(context, 'filterByRole')}:',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: L10n.tr(context, 'allUsers'),
                    selected: role == null,
                    onTap: () => onRole(null),
                  ),
                  for (final value in [
                    StaffRole.owner,
                    StaffRole.manager,
                    StaffRole.staff,
                  ])
                    _FilterChip(
                      label: _roleLabel(context, value),
                      selected: role == value,
                      onTap: () => onRole(role == value ? null : value),
                    ),
                  const SizedBox(width: 16),
                  Text(
                    '${L10n.tr(context, 'filterByBranch')}:',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: L10n.tr(context, 'allUsers'),
                    selected: branch == null,
                    onTap: () => onBranch(null),
                  ),
                  for (final item in branches)
                    _FilterChip(
                      label: item.name,
                      selected: branch == item.id,
                      onTap: () => onBranch(branch == item.id ? null : item.id),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 4),
    child: ChoiceChip(
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 7),
    ),
  );
}

class _AccountTable extends StatelessWidget {
  const _AccountTable({
    required this.accounts,
    required this.branches,
    required this.compact,
    required this.onDetails,
    required this.onEdit,
    required this.onResetPassword,
    required this.onSetEnabled,
  });
  final List<UserAccessAccount> accounts;
  final List<Branche> branches;
  final bool compact;
  final ValueChanged<UserAccessAccount> onDetails;
  final ValueChanged<UserAccessAccount> onEdit;
  final ValueChanged<UserAccessAccount> onResetPassword;
  final void Function(UserAccessAccount, bool) onSetEnabled;

  @override
  Widget build(BuildContext context) {
    if (accounts.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.manage_accounts_outlined,
              size: 42,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 10),
            Text(L10n.tr(context, 'noUsersFound')),
          ],
        ),
      );
    }
    if (compact) {
      return ListView.separated(
        itemCount: accounts.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) => _AccountCard(
          value: accounts[index],
          guideFirstRecord: index == 0,
          onDetails: () => onDetails(accounts[index]),
          onEdit: () => onEdit(accounts[index]),
          onResetPassword: () => onResetPassword(accounts[index]),
          onSetEnabled: (enabled) => onSetEnabled(accounts[index], enabled),
        ),
      );
    }
    return Column(
      children: [
        _TableHeader(),
        const SizedBox(height: 4),
        Expanded(
          child: ListView.separated(
            itemCount: accounts.length,
            separatorBuilder: (_, _) => const SizedBox(height: 4),
            itemBuilder: (context, index) => _AccountRow(
              value: accounts[index],
              guideFirstRecord: index == 0,
              onTap: () => onDetails(accounts[index]),
              onEdit: () => onEdit(accounts[index]),
              onResetPassword: () => onResetPassword(accounts[index]),
              onSetEnabled: (enabled) => onSetEnabled(accounts[index], enabled),
            ),
          ),
        ),
      ],
    );
  }
}

class _TableHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .56),
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          _HeaderCell(L10n.tr(context, 'accountName'), flex: 3),
          _HeaderCell(L10n.tr(context, 'accountRole'), flex: 2),
          _HeaderCell(L10n.tr(context, 'branchAccess'), flex: 3),
          _HeaderCell(L10n.tr(context, 'status'), flex: 1),
          _HeaderCell(L10n.tr(context, 'lastSignIn'), flex: 2),
          SizedBox(
            width: 132,
            child: Text(
              L10n.tr(context, 'actions'),
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell(this.text, {required this.flex});
  final String text;
  final int flex;
  @override
  Widget build(BuildContext context) => Expanded(
    flex: flex,
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: Theme.of(
        context,
      ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800),
    ),
  );
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.value,
    required this.guideFirstRecord,
    required this.onTap,
    required this.onEdit,
    required this.onResetPassword,
    required this.onSetEnabled,
  });
  final UserAccessAccount value;
  final bool guideFirstRecord;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onResetPassword;
  final ValueChanged<bool> onSetEnabled;

  @override
  Widget build(BuildContext context) {
    final account = value.account;
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(TopGymRadius.medium),
      child: InkWell(
        onTap: onTap,
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 6, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TopGymRadius.medium),
            border: Border.all(
              color: theme.colorScheme.outlineVariant.withValues(alpha: .7),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    UserAvatar(photoPath: account.photoPath, size: 32),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            account.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '@${account.username}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  _roleLabel(context, StaffRole.values.byName(account.role)),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  account.role == StaffRole.owner.name
                      ? L10n.tr(context, 'ownerAllBranches')
                      : value.branches.map((item) => item.name).join('، '),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Expanded(
                flex: 1,
                child: Center(child: _StatusBadge(enabled: account.enabled)),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  account.lastSignInAt == null
                      ? L10n.tr(context, 'neverSignedIn')
                      : MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(account.lastSignInAt!.toLocal()),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ),
              SizedBox(
                width: 132,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (guideFirstRecord &&
                        account.role != StaffRole.owner.name)
                      _employeeGuideTarget(
                        id: 'employee.account.edit',
                        explanationAr:
                            'يفتح نموذج تعديل حساب الموظف الظاهر في هذا الصف.',
                        explanationEn:
                            'Opens the edit form for the employee shown in this row.',
                        child: _RowIconAction(
                          tooltip: L10n.tr(context, 'editEmployee'),
                          icon: Icons.edit_outlined,
                          onPressed: onEdit,
                        ),
                      )
                    else
                      _RowIconAction(
                        tooltip: L10n.tr(context, 'editEmployee'),
                        icon: Icons.edit_outlined,
                        onPressed: account.role == StaffRole.owner.name
                            ? null
                            : onEdit,
                      ),
                    if (guideFirstRecord &&
                        account.role != StaffRole.owner.name)
                      _employeeGuideTarget(
                        id: 'employee.account.row.actions',
                        explanationAr:
                            'يفتح إجراءات الحساب النشط أو يعرض التفعيل المتاح للحساب المعطل.',
                        explanationEn:
                            'Opens actions available for this account, including its current enabled or disabled status.',
                        child: PopupMenuButton<_AccountAction>(
                          tooltip: L10n.tr(context, 'actions'),
                          onOpened: _completeEmployeeActionsMenuOpen,
                          onSelected: _handleAction,
                          itemBuilder: _accountActions,
                          child: const SizedBox.square(
                            dimension: 38,
                            child: Icon(Icons.more_horiz_rounded, size: 20),
                          ),
                        ),
                      )
                    else
                      PopupMenuButton<_AccountAction>(
                        tooltip: L10n.tr(context, 'actions'),
                        onSelected: _handleAction,
                        itemBuilder: _accountActions,
                        child: const SizedBox.square(
                          dimension: 38,
                          child: Icon(Icons.more_horiz_rounded, size: 20),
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

  void _handleAction(_AccountAction action) {
    switch (action) {
      case _AccountAction.resetPassword:
        onResetPassword();
      case _AccountAction.disable:
        onSetEnabled(false);
      case _AccountAction.enable:
        onSetEnabled(true);
    }
  }

  List<PopupMenuEntry<_AccountAction>> _accountActions(
    BuildContext context,
  ) => [
    if (accountRoleCanReset && value.account.enabled)
      PopupMenuItem(
        value: _AccountAction.resetPassword,
        child: guideFirstRecord
            ? _employeeGuideTarget(
                id: 'employee.password.reset.action',
                explanationAr:
                    'ينشئ كلمة مرور مؤقتة للحساب النشط ويعرضها مرة واحدة بعد نجاح الخدمة.',
                explanationEn:
                    'Creates a temporary password for this active account and shows it once after the service succeeds.',
                child: Text(L10n.tr(context, 'resetPasswordAction')),
              )
            : Text(L10n.tr(context, 'resetPasswordAction')),
      ),
    if (accountRoleCanReset)
      PopupMenuItem(
        value: value.account.enabled
            ? _AccountAction.disable
            : _AccountAction.enable,
        child: guideFirstRecord
            ? _employeeGuideTarget(
                id: 'employee.account.status.action',
                explanationAr:
                    'يبدأ تأكيد تفعيل الحساب أو تعطيله. يختلف الخيار بحسب الحالة الحالية.',
                explanationEn:
                    'Starts the confirmation flow to enable or disable the account based on its current status.',
                child: Text(
                  L10n.tr(
                    context,
                    value.account.enabled ? 'disableAccount' : 'enableAccount',
                  ),
                ),
              )
            : Text(
                L10n.tr(
                  context,
                  value.account.enabled ? 'disableAccount' : 'enableAccount',
                ),
              ),
      ),
  ];

  bool get accountRoleCanReset => value.account.role != StaffRole.owner.name;
}

enum _AccountAction { resetPassword, disable, enable }

class _RowIconAction extends StatelessWidget {
  const _RowIconAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    icon: Icon(icon, size: 19),
    constraints: const BoxConstraints.tightFor(width: 38, height: 38),
    padding: EdgeInsets.zero,
  );
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.value,
    required this.guideFirstRecord,
    required this.onDetails,
    required this.onEdit,
    required this.onResetPassword,
    required this.onSetEnabled,
  });
  final UserAccessAccount value;
  final bool guideFirstRecord;
  final VoidCallback onDetails;
  final VoidCallback onEdit;
  final VoidCallback onResetPassword;
  final ValueChanged<bool> onSetEnabled;
  @override
  Widget build(BuildContext context) {
    final account = value.account;
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onDetails,
        mouseCursor: SystemMouseCursors.click,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  UserAvatar(photoPath: account.photoPath, size: 42),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '@${account.username}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  _StatusBadge(enabled: account.enabled),
                  if (guideFirstRecord && account.role != StaffRole.owner.name)
                    _employeeGuideTarget(
                      id: 'employee.account.edit',
                      explanationAr:
                          'يفتح نموذج تعديل حساب الموظف الظاهر في البطاقة.',
                      explanationEn:
                          'Opens the edit form for the employee shown in this card.',
                      child: _RowIconAction(
                        tooltip: L10n.tr(context, 'editEmployee'),
                        icon: Icons.edit_outlined,
                        onPressed: onEdit,
                      ),
                    )
                  else
                    _RowIconAction(
                      tooltip: L10n.tr(context, 'editEmployee'),
                      icon: Icons.edit_outlined,
                      onPressed: account.role == StaffRole.owner.name
                          ? null
                          : onEdit,
                    ),
                  if (guideFirstRecord && account.role != StaffRole.owner.name)
                    _employeeGuideTarget(
                      id: 'employee.account.row.actions',
                      explanationAr:
                          'يفتح إجراءات الحساب، بما فيها تغيير الحالة أو إعادة تعيين كلمة المرور للحساب النشط.',
                      explanationEn:
                          'Opens account actions, including status changes and password reset for active accounts.',
                      child: PopupMenuButton<_AccountAction>(
                        tooltip: L10n.tr(context, 'actions'),
                        onOpened: _completeEmployeeActionsMenuOpen,
                        onSelected: _handleAction,
                        itemBuilder: _accountActions,
                        child: const SizedBox.square(
                          dimension: 38,
                          child: Icon(Icons.more_horiz_rounded),
                        ),
                      ),
                    )
                  else
                    PopupMenuButton<_AccountAction>(
                      tooltip: L10n.tr(context, 'actions'),
                      onSelected: _handleAction,
                      itemBuilder: _accountActions,
                      child: const SizedBox.square(
                        dimension: 38,
                        child: Icon(Icons.more_horiz_rounded),
                      ),
                    ),
                ],
              ),
              const Divider(height: 18),
              Wrap(
                spacing: 14,
                runSpacing: 8,
                children: [
                  _InlineData(
                    label: L10n.tr(context, 'accountRole'),
                    value: _roleLabel(
                      context,
                      StaffRole.values.byName(account.role),
                    ),
                  ),
                  _InlineData(
                    label: L10n.tr(context, 'branchAccess'),
                    value: account.role == StaffRole.owner.name
                        ? L10n.tr(context, 'ownerAllBranches')
                        : value.branches
                              .map((branch) => branch.name)
                              .join('، '),
                  ),
                  _InlineData(
                    label: L10n.tr(context, 'lastSignIn'),
                    value: account.lastSignInAt == null
                        ? L10n.tr(context, 'neverSignedIn')
                        : MaterialLocalizations.of(
                            context,
                          ).formatMediumDate(account.lastSignInAt!.toLocal()),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleAction(_AccountAction action) {
    switch (action) {
      case _AccountAction.resetPassword:
        onResetPassword();
      case _AccountAction.disable:
        onSetEnabled(false);
      case _AccountAction.enable:
        onSetEnabled(true);
    }
  }

  List<PopupMenuEntry<_AccountAction>> _accountActions(
    BuildContext context,
  ) => [
    if (value.account.role != StaffRole.owner.name && value.account.enabled)
      PopupMenuItem(
        value: _AccountAction.resetPassword,
        child: guideFirstRecord
            ? _employeeGuideTarget(
                id: 'employee.password.reset.action',
                explanationAr:
                    'ينشئ كلمة مرور مؤقتة للحساب النشط ويعرضها مرة واحدة بعد نجاح الخدمة.',
                explanationEn:
                    'Creates a temporary password for this active account and shows it once after the service succeeds.',
                child: Text(L10n.tr(context, 'resetPasswordAction')),
              )
            : Text(L10n.tr(context, 'resetPasswordAction')),
      ),
    if (value.account.role != StaffRole.owner.name)
      PopupMenuItem(
        value: value.account.enabled
            ? _AccountAction.disable
            : _AccountAction.enable,
        child: guideFirstRecord
            ? _employeeGuideTarget(
                id: 'employee.account.status.action',
                explanationAr:
                    'يبدأ تأكيد تفعيل الحساب أو تعطيله بحسب الحالة الحالية.',
                explanationEn:
                    'Starts the confirmation flow to enable or disable the account based on its current status.',
                child: Text(
                  L10n.tr(
                    context,
                    value.account.enabled ? 'disableAccount' : 'enableAccount',
                  ),
                ),
              )
            : Text(
                L10n.tr(
                  context,
                  value.account.enabled ? 'disableAccount' : 'enableAccount',
                ),
              ),
      ),
  ];
}

class _InlineData extends StatelessWidget {
  const _InlineData({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelSmall),
      const SizedBox(height: 2),
      Text(
        value,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
      ),
    ],
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.enabled});
  final bool enabled;
  @override
  Widget build(BuildContext context) {
    final color = enabled
        ? TopGymSemanticColors.success
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            enabled
                ? Icons.check_circle_rounded
                : Icons.pause_circle_outline_rounded,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            L10n.tr(context, enabled ? 'enabledStatus' : 'disabledStatus'),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _Pagination extends StatelessWidget {
  const _Pagination({
    required this.total,
    required this.page,
    required this.pageCount,
    required this.onChanged,
  });
  final int total;
  final int page;
  final int pageCount;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(
        L10n.tr(context, 'resultsCount', [TopGymDisplayFormat.number(total)]),
      ),
      const Spacer(),
      IconButton(
        tooltip: L10n.tr(context, 'previousPage'),
        onPressed: page > 0 ? () => onChanged(page - 1) : null,
        icon: const Icon(Icons.chevron_left_rounded),
      ),
      Text(
        pageCount == 0
            ? '0 / 0'
            : '${TopGymDisplayFormat.number(page + 1)} / ${TopGymDisplayFormat.number(pageCount)}',
      ),
      IconButton(
        tooltip: L10n.tr(context, 'nextPage'),
        onPressed: page + 1 < pageCount ? () => onChanged(page + 1) : null,
        icon: const Icon(Icons.chevron_right_rounded),
      ),
    ],
  );
}

class _AuditPanel extends StatelessWidget {
  const _AuditPanel({required this.entries, required this.compact});
  final List<UserAccessAuditEntry> entries;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Center(child: Text(L10n.tr(context, 'noAuditEntries')));
    }
    return Card(
      margin: EdgeInsets.zero,
      child: ListView.separated(
        padding: EdgeInsets.all(compact ? 10 : 16),
        itemCount: entries.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final item = entries[index];
          final entry = item.entry;
          final action = _auditActionLabel(context, entry.action);
          return ListTile(
            dense: true,
            leading: Icon(
              _auditIcon(entry.action),
              color: Theme.of(context).colorScheme.primary,
            ),
            title: Text(action, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              '${L10n.tr(context, 'auditActor')}: ${item.actorName}${item.branchName == null ? '' : '  •  ${item.branchName}'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Text(
              '${MaterialLocalizations.of(context).formatMediumDate(entry.at.toLocal())}  ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(entry.at.toLocal()))}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          );
        },
      ),
    );
  }
}

class _LoadState extends StatelessWidget {
  const _LoadState({
    this.message,
    this.icon,
    this.action,
    this.loading = false,
  });
  final String? message;
  final IconData? icon;
  final VoidCallback? action;
  final bool loading;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (loading)
          const CircularProgressIndicator()
        else
          Icon(
            icon ?? Icons.info_outline_rounded,
            size: 38,
            color: Theme.of(context).colorScheme.error,
          ),
        if (message != null) ...[
          const SizedBox(height: 12),
          Text(message!, textAlign: TextAlign.center),
        ],
        if (action != null) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: action,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(L10n.tr(context, 'retry2e47b5')),
          ),
        ],
      ],
    ),
  );
}

String _roleLabel(BuildContext context, StaffRole role) => switch (role) {
  StaffRole.owner => L10n.tr(context, 'ownerRole'),
  StaffRole.manager => L10n.tr(context, 'managerRole'),
  StaffRole.staff => L10n.tr(context, 'staffRole'),
};

String _auditActionLabel(BuildContext context, String action) =>
    switch (action) {
      'auth.bootstrap' => L10n.tr(context, 'auditBootstrap'),
      'branch.access.granted' => L10n.tr(context, 'auditBranchAccessGranted'),
      'branch.access.revoked' => L10n.tr(context, 'auditBranchAccessRevoked'),
      'user.create' => L10n.tr(context, 'auditUserCreated'),
      'user.account.update' => L10n.tr(context, 'auditAccountUpdated'),
      'user.permissions.update' ||
      'user.permissions.reset' => L10n.tr(context, 'userPermissionsTab'),
      'user.password.reset' => L10n.tr(context, 'auditPasswordReset'),
      'user.profile.update' => L10n.tr(context, 'auditProfileUpdated'),
      'user.password.change' => L10n.tr(context, 'auditPasswordChanged'),
      _ => L10n.tr(context, 'auditAccountUpdated'),
    };

IconData _auditIcon(String action) => switch (action) {
  'auth.bootstrap' || 'user.create' => Icons.person_add_alt_1_rounded,
  'user.password.reset' || 'user.password.change' => Icons.key_rounded,
  _ => Icons.manage_accounts_outlined,
};

enum _UserDetailsAction { edit, resetPassword }

class _UserDetailsDialog extends StatelessWidget {
  const _UserDetailsDialog({required this.value});
  final UserAccessAccount value;
  @override
  Widget build(BuildContext context) {
    final account = value.account;
    return AlertDialog(
      icon: const Icon(Icons.badge_outlined),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          UserAvatar(photoPath: account.photoPath, size: 42),
          const SizedBox(width: 10),
          Flexible(child: Text(account.displayName)),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DetailLine(
              label: L10n.tr(context, 'loginName'),
              value: account.username,
            ),
            if (account.phone != null)
              _DetailLine(
                label: L10n.tr(context, 'phoneOptional'),
                value: account.phone!,
              ),
            _DetailLine(
              label: L10n.tr(context, 'accountRole'),
              value: _roleLabel(context, StaffRole.values.byName(account.role)),
            ),
            _DetailLine(
              label: L10n.tr(context, 'branchAccess'),
              value: account.role == StaffRole.owner.name
                  ? L10n.tr(context, 'ownerAllBranches')
                  : value.branches.map((branch) => branch.name).join('، '),
            ),
            _DetailLine(
              label: L10n.tr(context, 'accountStatus'),
              value: L10n.tr(
                context,
                account.enabled ? 'enabledStatus' : 'disabledStatus',
              ),
            ),
            _DetailLine(
              label: L10n.tr(context, 'lastSignIn'),
              value: account.lastSignInAt == null
                  ? L10n.tr(context, 'neverSignedIn')
                  : MaterialLocalizations.of(
                      context,
                    ).formatMediumDate(account.lastSignInAt!.toLocal()),
            ),
            _DetailLine(
              label: L10n.tr(context, 'createdAt'),
              value: MaterialLocalizations.of(
                context,
              ).formatMediumDate(account.createdAt.toLocal()),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(L10n.tr(context, 'cancel')),
        ),
        if (account.role != StaffRole.owner.name)
          TextButton.icon(
            onPressed: () =>
                Navigator.pop(context, _UserDetailsAction.resetPassword),
            icon: const Icon(Icons.key_rounded),
            label: Text(L10n.tr(context, 'resetPasswordAction')),
          ),
        if (account.role != StaffRole.owner.name)
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, _UserDetailsAction.edit),
            icon: const Icon(Icons.edit_outlined),
            label: Text(L10n.tr(context, 'editEmployee')),
          ),
      ],
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        SizedBox(
          width: 142,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _UserDraft {
  const _UserDraft({
    required this.displayName,
    required this.username,
    required this.phone,
    required this.role,
    required this.enabled,
    required this.branchIds,
    required this.preferredBranchId,
    required this.temporaryPassword,
    required this.photoBytes,
    required this.photoChanged,
    required this.removePhoto,
  });
  final String displayName;
  final String username;
  final String? phone;
  final StaffRole role;
  final bool enabled;
  final Set<String> branchIds;
  final String preferredBranchId;
  final String temporaryPassword;
  final Uint8List? photoBytes;
  final bool photoChanged;
  final bool removePhoto;
}

class _StaffPhotoField extends StatelessWidget {
  const _StaffPhotoField({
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
        spacing: 10,
        runSpacing: 8,
        children: [
          UserAvatar(photoPath: path, imageBytes: bytes, size: 54),
          SizedBox(
            width: 200,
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
            key: const ValueKey('user-photo-open'),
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

class _UserFormOutcome {
  const _UserFormOutcome({this.oneTimePassword});
  final String? oneTimePassword;
}

class _UserFormDialog extends StatefulWidget {
  const _UserFormDialog({
    required this.actor,
    required this.branches,
    required this.onSave,
    this.initial,
  });
  final LocalStaffSession actor;
  final List<Branche> branches;
  final UserAccessAccount? initial;
  final Future<String?> Function(_UserDraft draft) onSave;
  @override
  State<_UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends State<_UserFormDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _username;
  late final TextEditingController _phone;
  late final TextEditingController _tempPassword;
  late StaffRole _role;
  late bool _enabled;
  late Set<String> _branchIds;
  String? _preferred;
  bool _saving = false;
  bool _showPassword = false;
  String? _error;
  Uint8List? _photoBytes;
  bool _photoChanged = false;
  bool _removePhoto = false;
  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    final activeBranchIds = widget.branches.map((branch) => branch.id).toSet();
    final initialBranchIds = initial?.branches
        .map((branch) => branch.id)
        .where(activeBranchIds.contains)
        .toSet();
    final branches =
        initialBranchIds ??
        (widget.branches.isEmpty ? <String>{} : {widget.branches.first.id});
    _branchIds = branches;
    _preferred =
        initial != null &&
            initial.preferredBranchId != null &&
            activeBranchIds.contains(initial.preferredBranchId)
        ? initial.preferredBranchId
        : (initial == null
              ? (widget.branches.any(
                      (branch) => branch.id == BranchBootstrap.mainId,
                    )
                    ? BranchBootstrap.mainId
                    : widget.branches.firstOrNull?.id)
              : branches.firstOrNull);
    _name = TextEditingController(text: initial?.account.displayName ?? '');
    _username = TextEditingController(text: initial?.account.username ?? '');
    _phone = TextEditingController(text: initial?.account.phone ?? '');
    _tempPassword = TextEditingController();
    _role = initial == null
        ? StaffRole.staff
        : StaffRole.values.byName(initial.account.role);
    _enabled = initial?.account.enabled ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _phone.dispose();
    _tempPassword.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    if (_saving) return;
    final selection = await showMemberPhotoPicker(
      context,
      currentPath: _photoChanged ? null : widget.initial?.account.photoPath,
      currentBytes: _photoChanged && !_removePhoto ? _photoBytes : null,
    );
    if (!mounted || selection == null || !selection.changed) return;
    setState(() {
      _photoChanged = true;
      _photoBytes = selection.bytes;
      _removePhoto = selection.remove;
    });
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    if (_branchIds.isEmpty ||
        _preferred == null ||
        !_branchIds.contains(_preferred)) {
      setState(() => _error = L10n.tr(context, 'assignAtLeastBranch'));
      return;
    }
    final initial = widget.initial;
    final oldBranchIds =
        initial?.branches.map((branch) => branch.id).toSet() ??
        const <String>{};
    final isRevoking =
        initial != null &&
        (initial.account.role != _role.name ||
            !_branchIds.containsAll(oldBranchIds));
    final isDisabling = initial?.account.enabled == true && !_enabled;
    if (isRevoking || isDisabling) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            L10n.tr(
              context,
              isDisabling ? 'confirmDisableTitle' : 'confirmRevokeTitle',
            ),
          ),
          content: Text(
            L10n.tr(
              context,
              isDisabling ? 'confirmDisableBody' : 'confirmRevokeBody',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(L10n.tr(context, 'cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(L10n.tr(context, 'continueAction')),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final temporaryPassword = _editing
          ? ''
          : (_tempPassword.text.isEmpty
                ? LocalAuthService.generateTemporaryPassword()
                : _tempPassword.text);
      final outcome = await widget.onSave(
        _UserDraft(
          displayName: _name.text.trim(),
          username: _username.text.trim(),
          phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
          role: _role,
          enabled: _enabled,
          branchIds: Set<String>.unmodifiable(_branchIds),
          preferredBranchId: _preferred!,
          temporaryPassword: temporaryPassword,
          photoBytes: _photoBytes,
          photoChanged: _photoChanged || (!_editing && _photoBytes != null),
          removePhoto: _removePhoto,
        ),
      );
      if (mounted) {
        Navigator.pop(context, _UserFormOutcome(oneTimePassword: outcome));
      }
    } on Object catch (error) {
      if (!mounted) return;
      final raw = error.toString().toLowerCase();
      setState(() {
        _error =
            raw.contains('already in use') || raw.contains('unique constraint')
            ? L10n.tr(context, 'usernameAlreadyUsed')
            : raw.contains('phone') || raw.contains('الهاتف')
            ? L10n.tr(context, 'egyptianPhoneInvalid')
            : raw.contains('owner') || raw.contains('authorized')
            ? L10n.tr(context, 'userActionDenied')
            : L10n.tr(context, 'userSaveFailed');
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 720;
    final theme = Theme.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.modal),
      ),
      child: SizedBox(
        width: compact ? 540 : 780,
        height: MediaQuery.sizeOf(context).height < 760
            ? MediaQuery.sizeOf(context).height - 40
            : 700,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(22, 18, 12, 14),
                  child: Row(
                    children: [
                      Icon(
                        _editing
                            ? Icons.manage_accounts_outlined
                            : Icons.person_add_alt_1_rounded,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          L10n.tr(
                            context,
                            _editing ? 'editEmployee' : 'createEmployee',
                          ),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('users-form-close'),
                        tooltip: L10n.tr(context, 'cancel'),
                        onPressed: _saving
                            ? null
                            : () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: Form(
                    key: _form,
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        _FormSection(
                          title: L10n.tr(context, 'basicInfo'),
                          icon: Icons.badge_outlined,
                        ),
                        const SizedBox(height: 12),
                        _StaffPhotoField(
                          path: _photoChanged
                              ? (_removePhoto
                                    ? null
                                    : widget.initial?.account.photoPath)
                              : widget.initial?.account.photoPath,
                          bytes: _photoChanged && !_removePhoto
                              ? _photoBytes
                              : null,
                          enabled: !_saving,
                          onEdit: _pickPhoto,
                          onRemove: _photoChanged
                              ? !_removePhoto
                              : widget.initial?.account.photoPath != null,
                          onRemovePressed: () => setState(() {
                            _photoChanged = true;
                            _photoBytes = null;
                            _removePhoto = true;
                          }),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 14,
                          runSpacing: 12,
                          children: [
                            SizedBox(
                              width: compact ? 480 : 350,
                              child: _employeeGuideTarget(
                                id: 'employee.account.name',
                                explanationAr:
                                    'اسم العرض مطلوب ولا يتجاوز 120 حرفًا.',
                                explanationEn:
                                    'The display name is required and limited to 120 characters.',
                                child: TextFormField(
                                  key: const ValueKey('user-form-name'),
                                  controller: _name,
                                  enabled: !_saving,
                                  decoration: InputDecoration(
                                    labelText: L10n.tr(context, 'accountName'),
                                  ),
                                  validator: (value) =>
                                      value == null ||
                                          value.trim().isEmpty ||
                                          value.trim().length > 120
                                      ? L10n.tr(context, 'nameIsRequired0925fc')
                                      : null,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: compact ? 480 : 350,
                              child: _employeeGuideTarget(
                                id: 'employee.account.username',
                                explanationAr:
                                    'اسم الدخول مطلوب، من 3 إلى 40 حرفًا، ولا يقبل إلا الحروف والأرقام والنقطة والشرطة والشرطة السفلية.',
                                explanationEn:
                                    'Username is required, 3–40 characters, using letters, digits, dot, hyphen, or underscore.',
                                child: TextFormField(
                                  key: const ValueKey('user-form-username'),
                                  controller: _username,
                                  enabled: !_editing && !_saving,
                                  decoration: InputDecoration(
                                    labelText: L10n.tr(context, 'loginName'),
                                    prefixText: '@',
                                  ),
                                  validator: (value) =>
                                      value == null ||
                                          !RegExp(
                                            r'^[a-zA-Z0-9._-]{3,40}$',
                                          ).hasMatch(value.trim())
                                      ? L10n.tr(
                                          context,
                                          'enterAValidUsernameee51ab',
                                        )
                                      : null,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: compact ? 480 : 350,
                              child: _employeeGuideTarget(
                                id: 'employee.account.phone',
                                explanationAr:
                                    'رقم الهاتف اختياري، وعند إدخاله يطبّق النظام تحقق رقم الهاتف المصري الحالي.',
                                explanationEn:
                                    'Phone is optional; when provided, the current Egyptian phone validator applies.',
                                child: TextFormField(
                                  key: const ValueKey('user-form-phone'),
                                  controller: _phone,
                                  enabled: !_saving,
                                  keyboardType: TextInputType.phone,
                                  decoration: InputDecoration(
                                    labelText: L10n.tr(
                                      context,
                                      'phoneOptional',
                                    ),
                                  ),
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return null;
                                    }
                                    return PhoneValidationService.validate(
                                              value,
                                            ) ==
                                            null
                                        ? null
                                        : L10n.tr(
                                            context,
                                            'egyptianPhoneInvalid',
                                          );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        _FormSection(
                          title: L10n.tr(context, 'accessAndBranches'),
                          icon: Icons.admin_panel_settings_outlined,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _employeeGuideTarget(
                                id: 'employee.account.role',
                                explanationAr:
                                    'اختر مديرًا أو موظفًا. صلاحيات الوصول الفعلية يحددها سجل الصلاحيات، وليس اسم الدور وحده.',
                                explanationEn:
                                    'Choose manager or staff. Effective access comes from the permission registry, not the role label alone.',
                                child: DropdownButtonFormField<StaffRole>(
                                  key: const ValueKey('user-form-role'),
                                  initialValue: _role == StaffRole.owner
                                      ? StaffRole.staff
                                      : _role,
                                  decoration: InputDecoration(
                                    labelText: L10n.tr(context, 'accountRole'),
                                  ),
                                  items: [StaffRole.manager, StaffRole.staff]
                                      .map(
                                        (role) => DropdownMenuItem(
                                          value: role,
                                          child: Text(
                                            _roleLabel(context, role),
                                          ),
                                        ),
                                      )
                                      .toList(growable: false),
                                  onChanged: _saving
                                      ? null
                                      : (value) {
                                          if (value != null) {
                                            setState(() => _role = value);
                                          }
                                        },
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                key: const ValueKey('user-form-default-branch'),
                                initialValue: _preferred,
                                decoration: InputDecoration(
                                  labelText: L10n.tr(
                                    context,
                                    'preferredBranch',
                                  ),
                                ),
                                items: [
                                  for (final branch in widget.branches.where(
                                    (branch) => _branchIds.contains(branch.id),
                                  ))
                                    DropdownMenuItem(
                                      value: branch.id,
                                      child: Text(
                                        branch.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: _saving
                                    ? null
                                    : (value) =>
                                          setState(() => _preferred = value),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          L10n.tr(context, 'branchAccess'),
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        _employeeGuideTarget(
                          id: 'employee.account.branches',
                          explanationAr:
                              'حدد الفروع التي يستطيع الحساب العمل فيها. لا بد من فرع واحد على الأقل، والفرع الافتراضي يجب أن يكون ضمن الاختيارات.',
                          explanationEn:
                              'Select the branches this account may use. At least one is required, and the default branch must be one of the selected branches.',
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              for (final branch in widget.branches)
                                FilterChip(
                                  label: Text(branch.name),
                                  selected: _branchIds.contains(branch.id),
                                  onSelected: _saving
                                      ? null
                                      : (selected) {
                                          setState(() {
                                            if (selected) {
                                              _branchIds.add(branch.id);
                                              _preferred ??= branch.id;
                                            } else {
                                              _branchIds.remove(branch.id);
                                              if (_preferred == branch.id) {
                                                _preferred =
                                                    _branchIds.firstOrNull;
                                              }
                                            }
                                          });
                                        },
                                ),
                            ],
                          ),
                        ),
                        if (_editing) ...[
                          const SizedBox(height: 8),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: Text(L10n.tr(context, 'accountStatus')),
                            subtitle: Text(
                              L10n.tr(
                                context,
                                _enabled ? 'enabledStatus' : 'disabledStatus',
                              ),
                            ),
                            value: _enabled,
                            onChanged: _saving
                                ? null
                                : (value) => setState(() => _enabled = value),
                          ),
                        ],
                        if (!_editing) ...[
                          const SizedBox(height: 16),
                          _employeeGuideTarget(
                            id: 'employee.account.password',
                            explanationAr:
                                'كلمة المرور المؤقتة اختيارية. النظام ينشئ كلمة عند ترك الحقل فارغًا، ويطلب تغييرها عند أول دخول، وتُعرض مرة واحدة.',
                            explanationEn:
                                'Temporary password is optional. The system generates one when blank, requires a change at first sign-in, and shows it once.',
                            child: TextFormField(
                              key: const ValueKey(
                                'user-form-temporary-password',
                              ),
                              controller: _tempPassword,
                              enabled: !_saving,
                              obscureText: !_showPassword,
                              decoration: InputDecoration(
                                labelText: L10n.tr(
                                  context,
                                  'temporaryPassword',
                                ),
                                helperText: L10n.tr(
                                  context,
                                  'temporaryPasswordShownOnce',
                                ),
                                suffixIcon: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: L10n.tr(
                                        context,
                                        _showPassword
                                            ? 'hidePassword7fbdeb'
                                            : 'showPassword6e7844',
                                      ),
                                      onPressed: () => setState(
                                        () => _showPassword = !_showPassword,
                                      ),
                                      icon: Icon(
                                        _showPassword
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: L10n.tr(
                                        context,
                                        'generateTemporaryPassword',
                                      ),
                                      onPressed: _saving
                                          ? null
                                          : () => setState(
                                              () => _tempPassword.text =
                                                  LocalAuthService.generateTemporaryPassword(),
                                            ),
                                      icon: const Icon(Icons.autorenew_rounded),
                                    ),
                                  ],
                                ),
                              ),
                              validator: (value) =>
                                  value != null &&
                                      value.isNotEmpty &&
                                      (value.length < 12 || value.length > 256)
                                  ? L10n.tr(
                                      context,
                                      'passwordMustBeAtLeastCharactersa72123',
                                    )
                                  : null,
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        _PermissionPreview(role: _role),
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            key: const ValueKey('user-form-error'),
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ],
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
                            : () => Navigator.pop(context),
                        child: Text(L10n.tr(context, 'cancel')),
                      ),
                      const SizedBox(width: 10),
                      _employeeGuideTarget(
                        id: 'employee.account.save',
                        explanationAr:
                            'يحفظ الحساب بعد اجتياز التحقق وصلاحيات خدمة إدارة الحسابات.',
                        explanationEn:
                            'Saves the account only after current validation and account-service authorization succeed.',
                        child: FilledButton.icon(
                          key: const ValueKey('user-form-save'),
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? const SizedBox.square(
                                  dimension: 17,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.check_rounded),
                          label: Text(L10n.tr(context, 'saveUser')),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            GuidedCoachmarkOverlay(
              session: AssistantWorkflowRuntime.session,
              currentRoute: AppRouteId.usersAccess,
              onNavigate: (_) {},
              reducedMotion: MediaQuery.disableAnimationsOf(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormSection extends StatelessWidget {
  const _FormSection({required this.title, required this.icon});
  final String title;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 8),
      Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
      ),
    ],
  );
}

class _PermissionPreview extends StatelessWidget {
  const _PermissionPreview({required this.role});
  final StaffRole role;
  @override
  Widget build(BuildContext context) {
    final canFinance = role.canManageFinance;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            L10n.tr(context, 'effectivePermissions'),
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _PermissionPill(
                label: L10n.tr(context, 'capabilityOperations'),
                allowed: true,
              ),
              _PermissionPill(
                label: L10n.tr(context, 'capabilityFinance'),
                allowed: canFinance,
              ),
              _PermissionPill(
                label: L10n.tr(context, 'capabilityUsers'),
                allowed: false,
              ),
              _PermissionPill(
                label: L10n.tr(context, 'capabilityBranches'),
                allowed: false,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PermissionPill extends StatelessWidget {
  const _PermissionPill({required this.label, required this.allowed});
  final String label;
  final bool allowed;
  @override
  Widget build(BuildContext context) {
    final color = allowed
        ? TopGymSemanticColors.success
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            allowed
                ? Icons.check_circle_outline_rounded
                : Icons.remove_circle_outline_rounded,
            size: 15,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            '$label · ${L10n.tr(context, allowed ? 'allowed' : 'notAllowed')}',
          ),
        ],
      ),
    );
  }
}
