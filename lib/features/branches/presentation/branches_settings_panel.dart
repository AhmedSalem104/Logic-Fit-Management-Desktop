import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/top_gym_theme.dart';
import '../../../app/widgets/top_gym_text_form_field.dart';
import '../../../data/local/app_database.dart';
import '../../../features/branches/data/branch_repository.dart';
import '../domain/branch_constants.dart';

/// Local branch and section administration. No branch records or member data
/// are uploaded; cloud branch synchronization remains intentionally disabled.
class BranchesSettingsPanel extends ConsumerStatefulWidget {
  const BranchesSettingsPanel({
    super.key,
    required this.actorId,
    required this.isOwner,
    required this.activeBranchId,
  });

  final String actorId;
  final bool isOwner;
  final String? activeBranchId;

  @override
  ConsumerState<BranchesSettingsPanel> createState() =>
      _BranchesSettingsPanelState();
}

class _BranchesSettingsPanelState extends ConsumerState<BranchesSettingsPanel> {
  late Future<List<Branche>> _branches;
  late Future<List<LocalStaffAccount>> _staff;
  bool _busy = false;

  BranchRepository get _repository => ref.read(branchRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _branches = widget.isOwner
        ? _repository.listAllForOwner(widget.actorId)
        : _repository.listForUser(widget.actorId);
    _staff = widget.isOwner
        ? _repository.listStaff(widget.actorId)
        : Future.value(const <LocalStaffAccount>[]);
  }

  Future<void> _refresh() async {
    setState(_reload);
    await ref.read(branchSessionProvider.notifier).refreshForCurrentUser();
  }

  Future<void> _run(
    Future<void> Function() operation, {
    bool refreshBranchChoices = false,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await operation();
      if (mounted) {
        setState(_reload);
        if (refreshBranchChoices) {
          await ref
              .read(branchSessionProvider.notifier)
              .refreshForCurrentUser();
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(L10n.t('branchSettingsSavedLocally5d6de9'))),
        );
      }
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              L10n.t('couldNotCompleteActione75d12', [
                L10n.current.error(error),
              ]),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                L10n.tr(context, 'branchesSectionsbbfe90'),
                key: const ValueKey('page-title-branches'),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            IconButton(
              tooltip: L10n.tr(context, 'refreshBranches5ff0d8'),
              onPressed: _busy ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
            if (widget.isOwner)
              FilledButton.icon(
                onPressed: _busy ? null : _createBranch,
                icon: const Icon(Icons.add_business_rounded),
                label: Text(L10n.tr(context, 'addBranchef80f4')),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          widget.isOwner
              ? L10n.tr(context, 'manageBranchesStaffAccessAndMember0ab21a')
              : L10n.tr(context, 'branchesAvailableToYourAccountAnd31a37a'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: FutureBuilder<List<Branche>>(
            future: _branches,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _message(
                  L10n.tr(context, 'couldNotLoadBranchesd548e5', [
                    L10n.of(context).error(snapshot.error),
                  ]),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.data!.isEmpty) {
                return _message(
                  L10n.tr(context, 'noBranchesAreAvailableToThis1bbdbf'),
                );
              }
              return ListView.separated(
                itemCount: snapshot.data!.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final branch = snapshot.data![index];
                  return _branchCard(branch);
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _branchCard(Branche branch) {
    final isArchived = branch.archivedAt != null;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: ValueKey('branch-${branch.id}'),
        leading: CircleAvatar(
          child: Icon(
            branch.id == widget.activeBranchId
                ? Icons.storefront_rounded
                : Icons.business_outlined,
          ),
        ),
        title: Text(branch.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${branch.code} • ${isArchived
              ? L10n.t('archived9742be')
              : branch.isActive
              ? L10n.t('active41b054')
              : L10n.t('inactive499473')}',
        ),
        trailing: widget.isOwner
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _branchActions(branch),
                  const Padding(
                    padding: EdgeInsetsDirectional.only(end: 8),
                    child: Icon(Icons.expand_more_rounded),
                  ),
                ],
              )
            : null,
        children: [
          if (branch.id == widget.activeBranchId || widget.isOwner)
            _sectionRows(branch),
          if (widget.isOwner && !isArchived) _assignmentRows(branch),
        ],
      ),
    );
  }

  Widget _branchActions(Branche branch) {
    final archived = branch.archivedAt != null;
    final compact = MediaQuery.sizeOf(context).width < 720;
    if (!compact) {
      return Wrap(
        spacing: 2,
        children: [
          IconButton(
            tooltip: L10n.t('editBranchDetails9e700d'),
            onPressed: _busy || archived ? null : () => _editBranch(branch),
            icon: const Icon(Icons.edit_outlined),
          ),
          if (!archived)
            IconButton(
              tooltip: L10n.t(
                branch.isActive
                    ? 'deactivateBranch3a15ad'
                    : 'activateBranchf14acb',
              ),
              onPressed:
                  _busy ||
                      branch.id == BranchBootstrap.mainId && branch.isActive
                  ? null
                  : () => _run(
                      () => _repository.setBranchActive(
                        actorId: widget.actorId,
                        branchId: branch.id,
                        active: !branch.isActive,
                      ),
                      refreshBranchChoices: true,
                    ),
              icon: Icon(
                branch.isActive
                    ? Icons.pause_circle_outline
                    : Icons.play_circle_outline,
              ),
            ),
          if (archived)
            IconButton(
              tooltip: L10n.t('restoreBranch522230'),
              onPressed: _busy
                  ? null
                  : () => _run(
                      () => _repository.restoreBranch(
                        actorId: widget.actorId,
                        branchId: branch.id,
                      ),
                      refreshBranchChoices: true,
                    ),
              icon: const Icon(Icons.unarchive_outlined),
            )
          else if (!branch.isActive && branch.id != BranchBootstrap.mainId)
            IconButton(
              tooltip: L10n.t('archiveBranch11ff18'),
              onPressed: _busy ? null : () => _confirmArchive(branch),
              icon: const Icon(Icons.archive_outlined),
            ),
        ],
      );
    }
    return PopupMenuButton<_BranchAction>(
      key: ValueKey('branch-actions-${branch.id}'),
      tooltip: L10n.t('actions732b0b'),
      onSelected: (action) {
        switch (action) {
          case _BranchAction.edit:
            _editBranch(branch);
          case _BranchAction.toggleActive:
            _run(
              () => _repository.setBranchActive(
                actorId: widget.actorId,
                branchId: branch.id,
                active: !branch.isActive,
              ),
              refreshBranchChoices: true,
            );
          case _BranchAction.archive:
            _confirmArchive(branch);
          case _BranchAction.restore:
            _run(
              () => _repository.restoreBranch(
                actorId: widget.actorId,
                branchId: branch.id,
              ),
              refreshBranchChoices: true,
            );
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: _BranchAction.edit,
          enabled: !_busy && !archived,
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.edit_outlined),
            title: Text(L10n.t('editBranchDetails9e700d')),
          ),
        ),
        if (!archived)
          PopupMenuItem(
            value: _BranchAction.toggleActive,
            enabled:
                !_busy &&
                !(branch.id == BranchBootstrap.mainId && branch.isActive),
            child: ListTile(
              dense: true,
              leading: Icon(
                branch.isActive
                    ? Icons.pause_circle_outline
                    : Icons.play_circle_outline,
              ),
              title: Text(
                L10n.t(
                  branch.isActive
                      ? 'deactivateBranch3a15ad'
                      : 'activateBranchf14acb',
                ),
              ),
            ),
          ),
        if (archived)
          PopupMenuItem(
            value: _BranchAction.restore,
            enabled: !_busy,
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.unarchive_outlined),
              title: Text(L10n.t('restoreBranch522230')),
            ),
          )
        else if (!branch.isActive && branch.id != BranchBootstrap.mainId)
          PopupMenuItem(
            value: _BranchAction.archive,
            enabled: !_busy,
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.archive_outlined),
              title: Text(L10n.t('archiveBranch11ff18')),
            ),
          ),
      ],
      child: const SizedBox.square(
        dimension: 40,
        child: Icon(Icons.more_vert_rounded),
      ),
    );
  }

  Widget _sectionRows(Branche branch) => FutureBuilder<List<BranchSection>>(
    future: _repository.listSections(branch.id),
    builder: (context, snapshot) {
      if (!snapshot.hasData) return const LinearProgressIndicator();
      return Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
        child: Column(
          children: [
            for (final section in snapshot.data!)
              SwitchListTile.adaptive(
                dense: true,
                title: Text(_sectionLabel(section.code)),
                subtitle: Text(section.code),
                value: section.isEnabled,
                onChanged: !widget.isOwner || _busy || branch.archivedAt != null
                    ? null
                    : (enabled) => _run(
                        () => _repository.setSectionEnabled(
                          actorId: widget.actorId,
                          branchId: branch.id,
                          sectionId: section.id,
                          enabled: enabled,
                        ),
                      ),
              ),
          ],
        ),
      );
    },
  );

  Widget _assignmentRows(Branche branch) =>
      FutureBuilder<List<LocalStaffAccount>>(
        future: _staff,
        builder: (context, staffSnapshot) {
          if (!staffSnapshot.hasData) return const LinearProgressIndicator();
          final staff = staffSnapshot.data!
              .where((account) => account.role != 'owner')
              .toList();
          return Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(),
                ListTile(title: Text(L10n.t('staffAccessToThisBranch53cc6c'))),
                for (final account in staff)
                  FutureBuilder<bool>(
                    key: ValueKey('assignment-${account.id}-${branch.id}'),
                    future: _repository.hasUserAssignment(
                      userId: account.id,
                      branchId: branch.id,
                    ),
                    builder: (context, assignedSnapshot) {
                      if (!assignedSnapshot.hasData) {
                        return const LinearProgressIndicator();
                      }
                      return CheckboxListTile(
                        dense: true,
                        value: assignedSnapshot.data,
                        title: Text(account.displayName),
                        subtitle: Text(account.role),
                        onChanged: _busy || branch.archivedAt != null
                            ? null
                            : (value) => _run(() async {
                                if (value == true) {
                                  await _repository.assignUser(
                                    actorId: widget.actorId,
                                    userId: account.id,
                                    branchId: branch.id,
                                  );
                                } else {
                                  await _repository.revokeUser(
                                    actorId: widget.actorId,
                                    userId: account.id,
                                    branchId: branch.id,
                                  );
                                }
                              }),
                      );
                    },
                  ),
              ],
            ),
          );
        },
      );

  Future<void> _createBranch() async {
    final values = await _branchDialog();
    if (values == null) return;
    await _run(() async {
      await _repository.createBranch(
        actorId: widget.actorId,
        code: values.code,
        name: values.name,
        address: values.address,
        phone: values.phone,
      );
    }, refreshBranchChoices: true);
  }

  Future<void> _editBranch(Branche branch) async {
    final values = await _branchDialog(branch: branch);
    if (values == null) return;
    await _run(
      () => _repository.updateBranch(
        actorId: widget.actorId,
        branchId: branch.id,
        name: values.name,
        address: values.address,
        phone: values.phone,
      ),
      refreshBranchChoices: true,
    );
  }

  Future<_BranchFormValue?> _branchDialog({Branche? branch}) =>
      showDialog<_BranchFormValue>(
        context: context,
        builder: (context) => _BranchFormDialog(branch: branch),
      );

  Future<void> _confirmArchive(Branche branch) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(L10n.t('archiveThisBranchdaf628')),
        content: Text(
          L10n.t('operationalAccessToWillStopHistorical5a96e9', [branch.name]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(L10n.t('cancele776b0')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(L10n.t('archiveb42d1d')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _run(
        () => _repository.archiveBranch(
          actorId: widget.actorId,
          branchId: branch.id,
        ),
        refreshBranchChoices: true,
      );
    }
  }

  Widget _message(String text) => Center(
    child: Padding(padding: const EdgeInsets.all(24), child: Text(text)),
  );

  String _sectionLabel(String code) => switch (code) {
    'men' => L10n.t('menfa2c36'),
    'women' => L10n.t('women73bf44'),
    'mixed' => L10n.t('mixed16bce1'),
    _ => code,
  };
}

enum _BranchAction { edit, toggleActive, archive, restore }

class _BranchFormValue {
  const _BranchFormValue(this.code, this.name, this.address, this.phone);
  final String code;
  final String name;
  final String? address;
  final String? phone;
}

class _BranchFormDialog extends StatefulWidget {
  const _BranchFormDialog({this.branch});
  final Branche? branch;

  @override
  State<_BranchFormDialog> createState() => _BranchFormDialogState();
}

class _BranchFormDialogState extends State<_BranchFormDialog> {
  late final TextEditingController _code;
  late final TextEditingController _name;
  late final TextEditingController _address;
  late final TextEditingController _phone;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _code = TextEditingController(text: widget.branch?.code ?? '');
    _name = TextEditingController(text: widget.branch?.name ?? '');
    _address = TextEditingController(text: widget.branch?.address ?? '');
    _phone = TextEditingController(text: widget.branch?.phone ?? '');
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final creating = widget.branch == null;
    return Dialog(
      key: const Key('branch-form-dialog'),
      insetPadding: const EdgeInsets.all(TopGymSpacing.xl),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.modal),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height - 48,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(TopGymSpacing.lg),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(TopGymSpacing.md),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(TopGymRadius.medium),
                    ),
                    child: Icon(
                      Icons.storefront_outlined,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: TopGymSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          creating
                              ? L10n.tr(context, 'addBranchef80f4')
                              : L10n.tr(context, 'editBranch9b51a9'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: TopGymSpacing.xs),
                        Text(
                          creating
                              ? L10n.tr(
                                  context,
                                  'branchAndContactDetails68316b',
                                )
                              : L10n.tr(
                                  context,
                                  'branchCodeCannotBeChanged6c2d7e',
                                  [widget.branch!.code],
                                ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: L10n.tr(context, 'close5bf826'),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(TopGymSpacing.xl),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (creating) ...[
                        TopGymTextFormField(
                          fieldKey: const Key('branch-code'),
                          controller: _code,
                          label: L10n.tr(context, 'branchCodeae8127'),
                          icon: Icons.tag,
                          helperText: L10n.tr(
                            context,
                            'startWithAnEnglishLetterThen378e21',
                          ),
                          autofocus: true,
                          textInputAction: TextInputAction.next,
                          validator: (value) =>
                              value == null ||
                                  !RegExp(
                                    r'^[A-Za-z][A-Za-z0-9_-]{1,19}$',
                                  ).hasMatch(value.trim())
                              ? L10n.tr(
                                  context,
                                  'startWithALetterFollowedBye685ad',
                                )
                              : null,
                        ),
                        const SizedBox(height: TopGymSpacing.lg),
                      ],
                      TopGymTextFormField(
                        fieldKey: const Key('branch-name'),
                        controller: _name,
                        label: L10n.tr(context, 'branchNameb73ce0'),
                        icon: Icons.store_outlined,
                        autofocus: !creating,
                        textInputAction: TextInputAction.next,
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? L10n.tr(context, 'branchNameIsRequired9332ac')
                            : null,
                      ),
                      const SizedBox(height: TopGymSpacing.lg),
                      TopGymTextFormField(
                        fieldKey: const Key('branch-address'),
                        controller: _address,
                        label: L10n.tr(context, 'addressOptionalddb9db'),
                        icon: Icons.location_on_outlined,
                        minLines: 2,
                        maxLines: 3,
                        alignLabelWithHint: true,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: TopGymSpacing.lg),
                      TopGymTextFormField(
                        fieldKey: const Key('branch-phone'),
                        controller: _phone,
                        label: L10n.tr(context, 'contactPhoneOptionalad1ea5'),
                        icon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: TopGymSpacing.xl,
                vertical: TopGymSpacing.base,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(L10n.tr(context, 'cancele776b0')),
                  ),
                  const SizedBox(width: TopGymSpacing.md),
                  FilledButton.icon(
                    key: const Key('branch-form-save'),
                    onPressed: () {
                      if (!_formKey.currentState!.validate()) return;
                      Navigator.pop(
                        context,
                        _BranchFormValue(
                          _code.text.trim(),
                          _name.text.trim(),
                          _address.text.trim(),
                          _phone.text.trim(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.check, size: 18),
                    label: Text(L10n.tr(context, 'save56ee6e')),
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
