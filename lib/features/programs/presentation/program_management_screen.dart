import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/navigation/navigation_service.dart';
import '../../../app/navigation/app_route_registry.dart';
import '../../../app/navigation/guided_workflow_engine.dart';
import '../../../app/widgets/compact_filter_tabs.dart';
import '../../../app/widgets/top_gym_notification.dart';
import '../../../app/widgets/user_avatar.dart';
import '../../../app/widgets/workspace_page_heading.dart';
import '../../../app/theme/top_gym_theme.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';
import '../../../security/app_permission_catalog.dart';
import '../data/program_repository.dart';
import '../domain/program_models.dart';
import '../domain/program_print_models.dart';
import 'program_editor_dialog.dart';
import 'program_library_widgets.dart';
import 'program_pdf_dialog.dart';
import 'nutrition_pdf_factory.dart';

class ProgramManagementScreen extends ConsumerStatefulWidget {
  const ProgramManagementScreen({
    super.key,
    required this.kind,
    required this.actorId,
    required this.coachName,
    required this.branchId,
    required this.permissions,
    this.assistantRecordSelection,
    this.isActive = false,
    this.quickCreateActionId,
    this.quickCreateRequestId = 0,
  });

  final ProgramKind kind;
  final String actorId;
  final String coachName;
  final String branchId;
  final Set<String> permissions;
  final AssistantRecordSelection? assistantRecordSelection;
  final bool isActive;
  final String? quickCreateActionId;
  final int quickCreateRequestId;

  @override
  ConsumerState<ProgramManagementScreen> createState() =>
      _ProgramManagementScreenState();
}

class _ProgramManagementScreenState
    extends ConsumerState<ProgramManagementScreen> {
  final _search = TextEditingController();
  String _status = 'all';
  int _revision = 0;
  late ProgramRepository _repository;
  late Future<List<_PlanIndexItem>> _plans;

  bool get _workout => widget.kind == ProgramKind.workout;
  String get _viewPermission => _workout
      ? ProgramRepository.workoutView
      : ProgramRepository.nutritionView;
  String get _createPermission => _workout
      ? ProgramRepository.workoutCreate
      : ProgramRepository.nutritionCreate;
  String get _editPermission => _workout
      ? ProgramRepository.workoutEdit
      : ProgramRepository.nutritionEdit;
  String get _archivePermission => _workout
      ? ProgramRepository.workoutArchive
      : ProgramRepository.nutritionArchive;
  String get _deletePermission => _workout
      ? ProgramRepository.workoutDelete
      : ProgramRepository.nutritionDelete;
  String get _printPermission => _workout
      ? ProgramRepository.workoutPrint
      : ProgramRepository.nutritionPrint;

  String? _deletingPlanId;
  int? _handledAssistantRecordRequest;
  int _handledQuickCreateRequest = 0;

  bool _can(String permission) => widget.permissions.contains(permission);

  @override
  void initState() {
    super.initState();
    _makeRepository();
    _plans = _loadPlans();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openAssistantRecordIfRequested();
      _openAssistantQuickCreateIfRequested();
    });
  }

  @override
  void didUpdateWidget(covariant ProgramManagementScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.branchId != oldWidget.branchId ||
        widget.actorId != oldWidget.actorId ||
        widget.kind != oldWidget.kind) {
      _makeRepository();
      _reload();
    }
    if (widget.assistantRecordSelection?.requestId !=
        oldWidget.assistantRecordSelection?.requestId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openAssistantRecordIfRequested();
      });
    }
    if (widget.quickCreateRequestId != oldWidget.quickCreateRequestId ||
        (widget.isActive && !oldWidget.isActive)) {
      _openAssistantQuickCreateIfRequested();
    }
  }

  void _openAssistantQuickCreateIfRequested() {
    final expected = _workout
        ? 'workoutPlans.create.open'
        : 'nutritionPlans.create.open';
    if (!widget.isActive ||
        widget.quickCreateRequestId == 0 ||
        widget.quickCreateRequestId == _handledQuickCreateRequest ||
        widget.quickCreateActionId != expected ||
        !_can(_createPermission)) {
      return;
    }
    _handledQuickCreateRequest = widget.quickCreateRequestId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.isActive && _can(_createPermission)) _create();
    });
  }

  Future<void> _openAssistantRecordIfRequested() async {
    final selection = widget.assistantRecordSelection;
    final expectedType = _workout ? 'workoutPlan' : 'nutritionPlan';
    if (!mounted ||
        selection == null ||
        selection.entityType != expectedType ||
        selection.requestId == _handledAssistantRecordRequest ||
        !_can(_viewPermission)) {
      return;
    }
    _handledAssistantRecordRequest = selection.requestId;
    try {
      final item = _workout
          ? await _workoutItem(await _repository.loadWorkoutPlan(selection.id))
          : await _nutritionItem(
              await _repository.loadNutritionPlan(selection.id),
            );
      if (!mounted) return;
      await _showDetails(item);
    } on Object {
      if (!mounted) return;
      TopGymNotification.show(
        context,
        L10n.tr(context, 'programProgramNotFound'),
        type: TopGymNotificationType.info,
      );
    }
  }

  Future<_PlanIndexItem> _workoutItem(WorkoutProgramRecord record) async =>
      _PlanIndexItem(
        id: record.plan.id,
        title: record.plan.title,
        status: record.plan.status,
        updatedAt: record.plan.updatedAt,
        version: record.version.versionNumber,
        personName: record.person.displayName,
        personId: record.person.id,
        memberId: record.person.memberId,
        photoPath: _can(AppPermissionCatalog.membersView)
            ? await _repository.photoPathForPerson(record.person.id)
            : null,
        workout: record,
      );

  Future<_PlanIndexItem> _nutritionItem(NutritionProgramRecord record) async =>
      _PlanIndexItem(
        id: record.plan.id,
        title: record.plan.title,
        status: record.plan.status,
        updatedAt: record.plan.updatedAt,
        version: record.version.versionNumber,
        personName: record.person.displayName,
        personId: record.person.id,
        memberId: record.person.memberId,
        photoPath: _can(AppPermissionCatalog.membersView)
            ? await _repository.photoPathForPerson(record.person.id)
            : null,
        nutrition: record,
      );

  void _makeRepository() {
    _repository = ProgramRepository(
      ref.read(appDatabaseProvider),
      actorId: widget.actorId,
      branchId: widget.branchId,
    );
  }

  Future<List<_PlanIndexItem>> _loadPlans() async {
    if (_workout) {
      final roots = await _repository.listWorkoutPlans(
        query: _search.text,
        status: _status,
      );
      return Future.wait(
        roots.map((root) async {
          final record = await _repository.loadWorkoutPlan(root.id);
          final photoPath = _can(AppPermissionCatalog.membersView)
              ? await _repository.photoPathForPerson(record.person.id)
              : null;
          return _PlanIndexItem(
            id: root.id,
            title: root.title,
            status: root.status,
            updatedAt: root.updatedAt,
            version: root.currentVersion,
            personName: record.person.displayName,
            personId: root.personId,
            memberId: record.person.memberId,
            photoPath: photoPath,
            workout: record,
          );
        }),
      );
    }
    final roots = await _repository.listNutritionPlans(
      query: _search.text,
      status: _status,
    );
    return Future.wait(
      roots.map((root) async {
        final record = await _repository.loadNutritionPlan(root.id);
        final photoPath = _can(AppPermissionCatalog.membersView)
            ? await _repository.photoPathForPerson(record.person.id)
            : null;
        return _PlanIndexItem(
          id: root.id,
          title: root.title,
          status: root.status,
          updatedAt: root.updatedAt,
          version: root.currentVersion,
          personName: record.person.displayName,
          personId: root.personId,
          memberId: record.person.memberId,
          photoPath: photoPath,
          nutrition: record,
        );
      }),
    );
  }

  void _reload() {
    _plans = _loadPlans();
    _revision++;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!_can(_createPermission)) return;
    final workflowId = _workout
        ? 'workout.plan.create'
        : 'nutrition.plan.create';
    final workflowPrefix = _workout ? 'workout' : 'nutrition';
    if (AssistantWorkflowRuntime.session.workflow?.id == workflowId) {
      AssistantWorkflowRuntime.session.completeEvent(
        '$workflowPrefix.plan.create.opened',
      );
    }
    final saved = await showProgramEditorDialog(
      context,
      repository: _repository,
      kind: widget.kind,
      permissions: widget.permissions,
      pdfSettings: ref.read(systemSettingsProvider),
      coachName: widget.coachName,
    );
    if (!mounted) return;
    if (saved != true) {
      final workflow = AssistantWorkflowRuntime.session.workflow;
      if (workflow?.id == workflowId &&
          AssistantWorkflowRuntime.session.active) {
        AssistantWorkflowRuntime.session.cancel();
      }
      return;
    }
    setState(_reload);
    TopGymNotification.show(
      context,
      L10n.tr(context, 'programSaveSuccess'),
      type: TopGymNotificationType.success,
    );
  }

  Future<void> _edit(_PlanIndexItem item) async {
    if (!_can(_editPermission)) return;
    final prefix = _workout ? 'workout' : 'nutrition';
    final workflowId = '$prefix.plan.edit';
    final workflow = AssistantWorkflowRuntime.session;
    final guideIsSelectingThisPlan =
        workflow.active && workflow.workflow?.id == workflowId;
    final editor = showProgramEditorDialog(
      context,
      repository: _repository,
      kind: widget.kind,
      permissions: widget.permissions,
      pdfSettings: ref.read(systemSettingsProvider),
      coachName: widget.coachName,
      planId: item.id,
      initialPerson: _workout ? item.workout!.person : item.nutrition!.person,
      workoutDraft: item.workout?.draft,
      nutritionDraft: item.nutrition == null
          ? null
          : NutritionPlanDraft.fromJson(item.nutrition!.draftJson),
    );
    if (guideIsSelectingThisPlan) {
      workflow.completeEvent('$workflowId.selected');
    }
    final saved = await editor;
    if (!mounted) return;
    if (saved != true) {
      if (workflow.active && workflow.workflow?.id == workflowId) {
        workflow.cancel();
      }
      return;
    }
    setState(_reload);
    TopGymNotification.show(
      context,
      L10n.tr(context, 'programVersionCreated'),
      type: TopGymNotificationType.success,
    );
  }

  Future<void> _copy(_PlanIndexItem item) async {
    if (!_can(_createPermission)) return;
    final saved = await showProgramEditorDialog(
      context,
      repository: _repository,
      kind: widget.kind,
      permissions: widget.permissions,
      pdfSettings: ref.read(systemSettingsProvider),
      coachName: widget.coachName,
      initialPerson: _workout ? item.workout!.person : item.nutrition!.person,
      workoutDraft: item.workout?.draft.copyWith(
        title: '${item.title} - copy',
        status: 'draft',
      ),
      nutritionDraft: item.nutrition == null
          ? null
          : NutritionPlanDraft.fromJson(
              item.nutrition!.draftJson,
            ).copyWith(title: '${item.title} - copy', status: 'draft'),
    );
    if (!mounted || saved != true) return;
    setState(_reload);
    TopGymNotification.show(
      context,
      L10n.tr(context, 'programCopySuccessful'),
      type: TopGymNotificationType.success,
    );
  }

  Future<void> _changeStatus(_PlanIndexItem item, String status) async {
    if (!_can(_editPermission)) return;
    final prefix = _workout ? 'workout' : 'nutrition';
    final workflow = AssistantWorkflowRuntime.session;
    final guided =
        workflow.active && workflow.workflow?.id == '$prefix.plan.status';
    try {
      if (_workout) {
        await _repository.setWorkoutStatus(item.id, status);
      } else {
        await _repository.setNutritionStatus(item.id, status);
      }
      if (!mounted) return;
      if (guided) workflow.completeEvent('$prefix.plan.status.saved');
      setState(_reload);
      TopGymNotification.show(
        context,
        L10n.tr(context, 'programStatusChanged'),
        type: TopGymNotificationType.success,
      );
    } on Object catch (error) {
      _error(error);
    }
  }

  Future<void> _archive(_PlanIndexItem item) async {
    if (!_can(_archivePermission)) return;
    final prefix = _workout ? 'workout' : 'nutrition';
    final workflow = AssistantWorkflowRuntime.session;
    final workflowId = '$prefix.plan.archive';
    final guided = workflow.active && workflow.workflow?.id == workflowId;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(L10n.tr(context, 'programArchive')),
        content: Text(L10n.tr(context, 'programArchiveConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(L10n.tr(context, 'programCancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(L10n.tr(context, 'programArchive')),
          ),
        ],
      ),
    );
    if (accepted != true) {
      if (guided && workflow.active && workflow.workflow?.id == workflowId) {
        workflow.cancel();
      }
      return;
    }
    try {
      if (_workout) {
        await _repository.archiveWorkoutPlan(item.id);
      } else {
        await _repository.archiveNutritionPlan(item.id);
      }
      if (!mounted) return;
      if (guided) workflow.completeEvent('$workflowId.archived');
      setState(_reload);
      TopGymNotification.show(
        context,
        L10n.tr(context, 'programArchiveSuccess'),
        type: TopGymNotificationType.success,
      );
    } on Object catch (error) {
      _error(error);
    }
  }

  Future<void> _deletePermanently(_PlanIndexItem item) async {
    if (!_can(_deletePermission) || _deletingPlanId != null) return;
    setState(() => _deletingPlanId = item.id);
    try {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: Icon(
            Icons.delete_forever_outlined,
            color: Theme.of(dialogContext).colorScheme.error,
          ),
          title: Text(L10n.tr(dialogContext, 'programHardDelete')),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(L10n.tr(dialogContext, 'programHardDeleteConfirm')),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      dialogContext,
                    ).colorScheme.errorContainer.withValues(alpha: .38),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Theme.of(
                        dialogContext,
                      ).colorScheme.error.withValues(alpha: .25),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: Theme.of(dialogContext).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(item.personName),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(L10n.tr(dialogContext, 'programCancel')),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
                foregroundColor: Theme.of(dialogContext).colorScheme.onError,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.delete_forever_outlined),
              label: Text(L10n.tr(dialogContext, 'programHardDelete')),
            ),
          ],
        ),
      );
      if (!mounted || accepted != true) return;
      if (_workout) {
        await _repository.deleteWorkoutPlanPermanently(item.id);
      } else {
        await _repository.deleteNutritionPlanPermanently(item.id);
      }
      if (!mounted) return;
      setState(_reload);
      TopGymNotification.show(
        context,
        L10n.tr(context, 'programHardDeleteSuccess'),
        type: TopGymNotificationType.success,
      );
    } on Object catch (error) {
      if (mounted) _error(error);
    } finally {
      if (mounted) setState(() => _deletingPlanId = null);
    }
  }

  void _error(Object error) {
    TopGymNotification.show(
      context,
      L10n.of(context).error(error),
      type: TopGymNotificationType.error,
    );
  }

  Future<void> _print(_PlanIndexItem item) async {
    if (!_can(_printPermission)) {
      _error(StateError(L10n.tr(context, 'programPrintNotAllowed')));
      return;
    }
    final settings = ref.read(systemSettingsProvider);
    late final String branchName;
    try {
      branchName = await _repository.branchName();
    } on Object catch (error) {
      _error(error);
      return;
    }
    if (!mounted) return;
    final prefix = _workout ? 'workout' : 'nutrition';
    final workflow = AssistantWorkflowRuntime.session;
    final workflowId = '$prefix.plan.pdf';
    final guided = workflow.active && workflow.workflow?.id == workflowId;
    final version = _workout
        ? item.workout!.plan.currentVersion
        : item.nutrition!.plan.currentVersion;
    final profile = _workout
        ? item.workout!.draft.toJson()
        : item.nutrition!.draftJson;
    final person = _workout ? item.workout!.person : item.nutrition!.person;
    final sections = <ProgramPrintSection>[];
    if (_workout) {
      final draft = item.workout!.draft;
      final exerciseRows = <List<String>>[];
      final imagePairs = <ProgramPrintImagePair>[];
      for (final day in draft.days) {
        final dayName = day.title.isEmpty
            ? L10n.tr(context, 'programDayName')
            : day.title;
        final daySummary = day.isRestDay
            ? '$dayName\n${L10n.tr(context, 'programRestDay')}'
            : '$dayName\n${L10n.tr(context, 'programWarmupMinutes')}: '
                  '${day.warmupMinutes} min · '
                  '${L10n.tr(context, 'programCardioMinutes')}: '
                  '${day.cardioMinutes} min';
        final daySummaryWithNotes = day.notes?.trim().isNotEmpty == true
            ? '$daySummary\n${day.notes!.trim()}'
            : daySummary;
        if (day.isRestDay || day.exercises.isEmpty) {
          exerciseRows.add([
            daySummaryWithNotes,
            L10n.tr(
              context,
              day.isRestDay ? 'programRestDay' : 'programOptional',
            ),
            '—',
            '—',
            '—',
            day.notes?.trim().isNotEmpty == true ? day.notes! : '—',
          ]);
          continue;
        }
        for (
          var exerciseIndex = 0;
          exerciseIndex < day.exercises.length;
          exerciseIndex++
        ) {
          final exercise = day.exercises[exerciseIndex];
          final tempoAndNotes = [
            if (exercise.tempo?.trim().isNotEmpty == true)
              '${L10n.tr(context, 'programTempo')}: ${exercise.tempo}',
            if (exercise.instructions?.trim().isNotEmpty == true)
              exercise.instructions!,
            if (exercise.warnings?.trim().isNotEmpty == true)
              exercise.warnings!,
            if (exercise.notes?.trim().isNotEmpty == true) exercise.notes!,
          ].join('\n');
          exerciseRows.add([
            exerciseIndex == 0 ? daySummaryWithNotes : dayName,
            L10n.of(context).isEnglish
                ? (exercise.nameEn ?? exercise.nameAr)
                : exercise.nameAr,
            '${TopGymDisplayFormat.number(exercise.prescribedSetCount, isolate: false)} × ${exercise.reps ?? '—'}',
            exercise.weightKg == null
                ? '—'
                : '${TopGymDisplayFormat.number(exercise.weightKg, isolate: false)} kg',
            '${TopGymDisplayFormat.number(exercise.restSeconds, isolate: false)} / '
                '${TopGymDisplayFormat.number(exercise.durationSeconds, isolate: false)}',
            tempoAndNotes.isEmpty ? '—' : tempoAndNotes,
          ]);
          imagePairs.add(
            ProgramPrintImagePair.fromPaths(
              label: exercise.nameAr,
              startPath: exercise.startImagePath,
              endPath: exercise.endImagePath,
            ),
          );
        }
      }
      sections.add(
        ProgramPrintSection(
          title: L10n.tr(context, 'programWeeklySchedule'),
          description:
              '${TopGymDisplayFormat.number(draft.days.where((day) => !day.isRestDay).length, isolate: false)} / ${TopGymDisplayFormat.number(7, isolate: false)}',
          headers: [
            L10n.tr(context, 'programDayName'),
            L10n.tr(context, 'programExercises'),
            L10n.tr(context, 'programPdfSetsReps'),
            L10n.tr(context, 'programTargetWeight'),
            '${L10n.tr(context, 'programRestSeconds')} / '
                '${L10n.tr(context, 'programDurationSeconds')}',
            L10n.tr(context, 'programPdfTempoNotes'),
          ],
          rows: exerciseRows,
          images: imagePairs,
        ),
      );
      sections.add(
        ProgramPrintSection(
          title: L10n.tr(context, 'workoutPdfAnalytics'),
          description:
              '${TopGymDisplayFormat.number(draft.days.where((day) => !day.isRestDay).length, isolate: false)} ${L10n.tr(context, 'programTrainingDay')}',
          headers: [
            L10n.tr(context, 'programDayName'),
            L10n.tr(context, 'programTrainingDay'),
            L10n.tr(context, 'programExerciseCount'),
            L10n.tr(context, 'programSetCount'),
            L10n.tr(context, 'programTargetMuscles'),
            '${L10n.tr(context, 'programWarmupMinutes')} / ${L10n.tr(context, 'programCardioMinutes')}',
          ],
          rows: [
            for (final day in draft.days)
              [
                day.title,
                L10n.tr(
                  context,
                  day.isRestDay ? 'programRestDay' : 'programTrainingDay',
                ),
                TopGymDisplayFormat.number(day.exercises.length),
                TopGymDisplayFormat.number(
                  day.exercises.fold<int>(
                    0,
                    (sum, exercise) => sum + exercise.prescribedSetCount,
                  ),
                  isolate: false,
                ),
                day.muscleIds.join(', '),
                '${TopGymDisplayFormat.number(day.warmupMinutes, isolate: false)} / ${TopGymDisplayFormat.number(day.cardioMinutes, isolate: false)}',
              ],
          ],
          details: [
            (
              L10n.tr(context, 'programUnconfiguredDays'),
              TopGymDisplayFormat.number(7 - draft.days.length),
            ),
            (
              L10n.tr(context, 'programSetCount'),
              TopGymDisplayFormat.number(
                draft.days
                    .expand((day) => day.exercises)
                    .fold<int>(
                      0,
                      (sum, exercise) => sum + exercise.prescribedSetCount,
                    ),
                isolate: false,
              ),
            ),
          ],
          professionalOnly: true,
        ),
      );
      final detailedSets = [
        for (final day in draft.days)
          for (final exercise in day.exercises)
            for (var index = 0; index < exercise.setDetails.length; index++)
              (
                day: day,
                exercise: exercise,
                index: index,
                set: exercise.setDetails[index],
              ),
      ];
      if (detailedSets.isNotEmpty) {
        sections.add(
          ProgramPrintSection(
            title: L10n.tr(context, 'workoutAdvancedSets'),
            headers: [
              L10n.tr(context, 'programDayName'),
              L10n.tr(context, 'programExercises'),
              L10n.tr(context, 'workoutSetType'),
              L10n.tr(context, 'programReps'),
              L10n.tr(context, 'programTargetWeight'),
              L10n.tr(context, 'programRestSeconds'),
            ],
            rows: [
              for (final entry in detailedSets)
                [
                  entry.day.title,
                  L10n.of(context).isEnglish
                      ? entry.exercise.nameEn ?? entry.exercise.nameAr
                      : entry.exercise.nameAr,
                  L10n.tr(context, switch (entry.set.type) {
                    'warmup' => 'workoutWarmupSet',
                    'drop' => 'workoutDropSet',
                    _ => 'workoutWorkingSet',
                  }),
                  entry.set.reps ?? '',
                  entry.set.weightKg == null ? '' : '${entry.set.weightKg} kg',
                  '${entry.set.restSeconds ?? ''}',
                ],
            ],
            professionalOnly: true,
          ),
        );
      }
    } else {
      final draft = NutritionPlanDraft.fromJson(
        profile,
      ).copyWith(status: item.status);
      sections.addAll(
        buildNutritionPrintSections(
          draft: draft,
          isEnglish: L10n.of(context).isEnglish,
          translate: (key) => L10n.tr(context, key),
        ),
      );
    }
    if (guided) workflow.completeEvent('$workflowId.opened');
    await showProgramPdfDialog(
      context,
      settings: settings,
      title: item.title,
      subject: person.displayName,
      personPhone: person.phone,
      branchName: branchName,
      coachName: widget.coachName,
      version: version,
      startDate: _workout
          ? item.workout!.draft.startDate
          : DateTime.tryParse(item.nutrition!.plan.startDate),
      endDate: _workout
          ? item.workout!.draft.startDate.add(
              Duration(days: item.workout!.draft.durationDays - 1),
            )
          : item.nutrition!.draftJson['endDate'] == null
          ? null
          : DateTime.tryParse('${item.nutrition!.draftJson['endDate']}'),
      details: [
        (L10n.tr(context, 'programPerson'), person.displayName),
        if (_workout) ...[
          (
            L10n.tr(context, 'programGoal'),
            L10n.tr(context, _goalKey(item.workout!.draft.goalCode)),
          ),
          (
            L10n.tr(context, 'programLevel'),
            L10n.tr(context, switch (item.workout!.draft.level) {
              'intermediate' => 'programIntermediate',
              'advanced' => 'programAdvanced',
              _ => 'programBeginner',
            }),
          ),
          (
            L10n.tr(context, 'programDaysPerWeek'),
            '${item.workout!.draft.daysPerWeek}',
          ),
          if (item.workout!.draft.notes?.trim().isNotEmpty == true)
            (L10n.tr(context, 'programCoachNotes'), item.workout!.draft.notes!),
        ],
        (
          L10n.tr(context, 'programStatus'),
          L10n.tr(context, _statusKey(item.status)),
        ),
      ],
      sections: sections,
      initialLandscape: _workout,
      nutritionExportProfiles: !_workout,
      workoutExportProfiles: _workout,
      assistantWorkflowPrefix: guided ? prefix : null,
      onPdfOperationSucceeded: guided
          ? () => workflow.completeEvent('$workflowId.exported')
          : null,
    );
    if (guided && workflow.active && workflow.workflow?.id == workflowId) {
      workflow.cancel();
    }
  }

  String _statusKey(String status) => switch (status) {
    'active' => 'programActive',
    'completed' => 'programCompleted',
    'stopped' => 'programStopped',
    _ => 'programDraft',
  };

  @override
  Widget build(BuildContext context) {
    if (!_can(_viewPermission)) {
      return Center(child: Text(L10n.tr(context, 'programNoMemberPermission')));
    }
    final title = L10n.tr(
      context,
      _workout ? 'workoutPlansTitle' : 'nutritionPlansTitle',
    );
    final subtitle = L10n.tr(
      context,
      _workout ? 'workoutPlansSubtitle' : 'nutritionPlansSubtitle',
    );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(24, 14, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WorkspacePageHeading(
              title: title,
              subtitle: subtitle,
              actions: [
                if (_can(_createPermission))
                  GuideTarget(
                    id: _workout
                        ? 'program.workout.create'
                        : 'program.nutrition.create',
                    route: _workout
                        ? AppRouteId.workoutPlans
                        : AppRouteId.nutritionPlans,
                    explanationAr: _workout
                        ? 'يفتح محرر برنامج التدريب متعدد المراحل؛ لا تُحفظ الخطة قبل اختيار الحفظ.'
                        : 'يفتح محرر البرنامج الغذائي متعدد المراحل؛ لا تُحفظ الخطة قبل اختيار الحفظ.',
                    explanationEn: _workout
                        ? 'Opens the multi-stage workout editor; no plan is saved until a save action is chosen.'
                        : 'Opens the multi-stage nutrition editor; no plan is saved until a save action is chosen.',
                    child: WorkspaceAddButton(
                      key: ValueKey(
                        _workout
                            ? 'workout-plan-add-button'
                            : 'nutrition-plan-add-button',
                      ),
                      label: L10n.tr(
                        context,
                        _workout
                            ? 'workoutPlansCreate'
                            : 'nutritionPlansCreate',
                      ),
                      icon: _workout
                          ? Icons.fitness_center_rounded
                          : Icons.restaurant_menu_rounded,
                      onPressed: _create,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            _toolbar(context),
            const SizedBox(height: 12),
            Expanded(
              child: FutureBuilder<List<_PlanIndexItem>>(
                key: ValueKey(_revision),
                future: _plans,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            color: Theme.of(context).colorScheme.error,
                            size: 34,
                          ),
                          const SizedBox(height: 8),
                          Text(L10n.of(context).error(snapshot.error)),
                          TextButton.icon(
                            onPressed: () => setState(_reload),
                            icon: const Icon(Icons.refresh_rounded),
                            label: Text(
                              L10n.tr(context, 'refreshReport71ce0c'),
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  final items = snapshot.data ?? const <_PlanIndexItem>[];
                  if (items.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _workout
                                ? Icons.fitness_center_rounded
                                : Icons.restaurant_outlined,
                            size: 42,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            L10n.tr(context, 'programNoPlans'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(L10n.tr(context, 'programNoPlansHint')),
                        ],
                      ),
                    );
                  }
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      return _plansTable(items, constraints.maxWidth);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolbar(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 330,
            child: GuideTarget(
              id: 'program.${_workout ? 'workout' : 'nutrition'}.plans.search',
              route: _workout
                  ? AppRouteId.workoutPlans
                  : AppRouteId.nutritionPlans,
              explanationAr:
                  'ابحث عن الخطة المطلوبة باستخدام الاسم ومرشح الحالة، ثم استخدم الإجراء المناسب في صفها.',
              explanationEn:
                  'Find the intended plan by name or status, then choose the relevant action in its row.',
              child: TextField(
                key: ValueKey(
                  'program-${_workout ? 'workout' : 'nutrition'}-search',
                ),
                controller: _search,
                onChanged: (_) => setState(_reload),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: L10n.tr(context, 'programSearch'),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: L10n.tr(context, 'programClear'),
                          onPressed: () {
                            _search.clear();
                            setState(_reload);
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
            ),
          ),
          CompactFilterTabs<String>(
            selectedValue: _status,
            onChanged: (value) => setState(() {
              _status = value;
              _reload();
            }),
            options: [
              FilterTabOption(
                value: 'all',
                label: L10n.tr(context, 'programAll'),
              ),
              FilterTabOption(
                value: 'draft',
                label: L10n.tr(context, 'programDraft'),
              ),
              FilterTabOption(
                value: 'active',
                label: L10n.tr(context, 'programActive'),
              ),
              FilterTabOption(
                value: 'completed',
                label: L10n.tr(context, 'programCompleted'),
              ),
              FilterTabOption(
                value: 'stopped',
                label: L10n.tr(context, 'programStopped'),
              ),
            ],
          ),
          Tooltip(
            message: L10n.tr(context, 'refreshReport71ce0c'),
            child: IconButton.filledTonal(
              onPressed: () => setState(_reload),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ),
        ],
      ),
    );
  }

  Widget _plansTable(List<_PlanIndexItem> items, double availableWidth) {
    final colors = Theme.of(context).colorScheme;
    final headerStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w800,
      color: colors.onSurface,
    );
    final table = DataTable(
      key: const ValueKey('program-plan-table'),
      horizontalMargin: 12,
      columnSpacing: 18,
      headingRowHeight: 48,
      dataRowMinHeight: 66,
      dataRowMaxHeight: 74,
      dividerThickness: 0.7,
      headingRowColor: WidgetStatePropertyAll(
        colors.surfaceContainerHighest.withValues(alpha: .58),
      ),
      columns: [
        _column(L10n.tr(context, 'programTablePlan'), headerStyle),
        _column(L10n.tr(context, 'programTablePerson'), headerStyle),
        _column(L10n.tr(context, 'programTableOverview'), headerStyle),
        _column(L10n.tr(context, 'programVersion'), headerStyle),
        _column(L10n.tr(context, 'programUpdated'), headerStyle),
        _column(L10n.tr(context, 'programStatus'), headerStyle),
        _column(L10n.tr(context, 'programTableActions'), headerStyle),
      ],
      rows: [
        for (final item in items)
          DataRow(
            key: ValueKey('program-row-${item.id}'),
            color: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.hovered)) {
                return colors.primary.withValues(alpha: .045);
              }
              return null;
            }),
            cells: [
              _cell(
                SizedBox(
                  width: 190,
                  child: Text(
                    item.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                onTap: () => _showDetails(item),
              ),
              _cell(
                SizedBox(
                  width: 180,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      UserAvatar(photoPath: item.photoPath, size: 32),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          item.personName,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                onTap: () => _showDetails(item),
              ),
              _cell(
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 250),
                  child: _workout
                      ? _workoutSummary(item.workout!.draft)
                      : _nutritionSummary(item.nutrition!.draftJson),
                ),
                onTap: () => _showDetails(item),
              ),
              _cell(
                Text(
                  '${L10n.tr(context, 'programVersion')} ${item.version}',
                  textAlign: TextAlign.center,
                ),
                onTap: () => _showDetails(item),
              ),
              _cell(
                Text(
                  MaterialLocalizations.of(
                    context,
                  ).formatCompactDate(item.updatedAt),
                  textAlign: TextAlign.center,
                ),
                onTap: () => _showDetails(item),
              ),
              _cell(
                ProgramStatusBadge(
                  label: L10n.tr(context, _statusKey(item.status)),
                  status: item.status,
                ),
                onTap: () => _showDetails(item),
              ),
              DataCell(Center(child: _rowActions(item))),
            ],
          ),
      ],
    );
    return GuideTarget(
      id: 'program.${_workout ? 'workout' : 'nutrition'}.management.list',
      route: _workout ? AppRouteId.workoutPlans : AppRouteId.nutritionPlans,
      explanationAr:
          'قائمة الخطط وسجلاتها. تعرض إجراءات الصف المعاينة والتعديل والطباعة والحالة والأرشفة وفق الصلاحيات الفعلية.',
      explanationEn:
          'Plan records and row actions. Preview, edit, print, status, and archive controls appear only when the effective permissions allow them.',
      child: Container(
        key: const ValueKey('program-plan-index-table-surface'),
        width: availableWidth,
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(TopGymRadius.medium),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(TopGymRadius.medium),
          child: Scrollbar(
            child: SingleChildScrollView(
              child: Scrollbar(
                notificationPredicate: (notification) =>
                    notification.metrics.axis == Axis.horizontal,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: availableWidth),
                    child: table,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  DataColumn _column(String label, TextStyle? style) => DataColumn(
    label: Center(
      child: Text(label, textAlign: TextAlign.center, style: style),
    ),
  );

  DataCell _cell(Widget child, {required VoidCallback onTap}) => DataCell(
    SizedBox(
      height: 66,
      child: Center(
        child: Padding(padding: const EdgeInsets.all(4), child: child),
      ),
    ),
    onTap: onTap,
  );

  Widget _rowActions(_PlanIndexItem item) => SizedBox(
    width: 292,
    child: Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 0,
      runSpacing: 0,
      children: [
        _action(
          icon: Icons.visibility_outlined,
          tooltip: L10n.tr(context, 'programPreview'),
          onPressed: () => _showDetails(item),
        ),
        if (_can(_editPermission))
          _action(
            icon: Icons.edit_outlined,
            tooltip: L10n.tr(context, 'programEdit'),
            onPressed: () => _edit(item),
          ),
        if (_can(_createPermission))
          _action(
            icon: Icons.copy_rounded,
            tooltip: L10n.tr(context, 'programCopy'),
            onPressed: () => _copy(item),
          ),
        if (_can(_printPermission))
          _action(
            icon: Icons.picture_as_pdf_outlined,
            tooltip: L10n.tr(context, 'programPrint'),
            onPressed: () => _print(item),
          ),
        if (_can(_editPermission))
          PopupMenuButton<String>(
            tooltip: L10n.tr(context, 'programStatus'),
            onSelected: (value) => _changeStatus(item, value),
            itemBuilder: (context) => [
              for (final status in ['draft', 'active', 'completed', 'stopped'])
                PopupMenuItem(
                  value: status,
                  child: Text(L10n.tr(context, _statusKey(status))),
                ),
            ],
          ),
        if (_can(_archivePermission))
          _action(
            icon: Icons.archive_outlined,
            tooltip: L10n.tr(context, 'programArchive'),
            onPressed: () => _archive(item),
            danger: true,
          ),
        if (_can(_deletePermission))
          _action(
            icon: Icons.delete_forever_outlined,
            tooltip: L10n.tr(context, 'programHardDelete'),
            onPressed: () => _deletePermanently(item),
            danger: true,
            enabled: _deletingPlanId == null,
          ),
      ],
    ),
  );

  Widget _action({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool danger = false,
    bool enabled = true,
  }) => IconButton(
    tooltip: tooltip,
    visualDensity: VisualDensity.compact,
    onPressed: enabled ? onPressed : null,
    icon: Icon(
      icon,
      size: 19,
      color: danger ? Theme.of(context).colorScheme.error : null,
    ),
  );

  Widget _workoutSummary(WorkoutPlanDraft draft) {
    final trainingDays = draft.days.where((day) => !day.isRestDay).length;
    final exercises = draft.days.fold<int>(
      0,
      (sum, day) => sum + day.exercises.length,
    );
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        _summaryItem(
          Icons.calendar_month_outlined,
          '${TopGymDisplayFormat.number(trainingDays)} / ${TopGymDisplayFormat.number(7)}',
        ),
        _summaryItem(
          Icons.fitness_center_rounded,
          '${TopGymDisplayFormat.number(exercises)} ${L10n.tr(context, 'programExercises')}',
        ),
        _summaryItem(
          Icons.flag_outlined,
          L10n.tr(context, _goalKey(draft.goalCode)),
        ),
      ],
    );
  }

  Widget _nutritionSummary(Map<String, dynamic> draft) {
    final calc = Map<String, dynamic>.from(
      draft['calculation'] as Map? ?? const {},
    );
    final meals = draft['meals'] as List? ?? const [];
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        _summaryItem(
          Icons.local_fire_department_outlined,
          '${TopGymDisplayFormat.number(calc['targetCaloriesKcal'] as num?)} kcal/day',
        ),
        _summaryItem(
          Icons.restaurant_menu_outlined,
          '${TopGymDisplayFormat.number(meals.length)} ${L10n.tr(context, 'nutritionMealPlan')}',
        ),
        _summaryItem(
          Icons.flag_outlined,
          L10n.tr(context, _nutritionGoalKey('${draft['goal']}')),
        ),
      ],
    );
  }

  Widget _summaryItem(IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 17, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    ],
  );

  String _goalKey(String code) => switch (code) {
    'hypertrophy' => 'programGoalHypertrophy',
    'strength' => 'programGoalStrength',
    'fat_loss' => 'programGoalFatLoss',
    'endurance' => 'programGoalEndurance',
    'custom' => 'programGoalCustom',
    _ => 'programGoalFitness',
  };

  String _nutritionGoalKey(String code) => switch (code) {
    'fatLoss' => 'nutritionFatLoss',
    'weightGain' => 'nutritionWeightGain',
    'muscleGain' => 'nutritionMuscleGain',
    'custom' => 'nutritionGoalCustom',
    _ => 'nutritionMaintenance',
  };

  Future<void> _showDetails(_PlanIndexItem item) async {
    await showDialog<void>(
      context: context,
      builder: (context) => _ProgramDetailsDialog(
        item: item,
        kind: widget.kind,
        onEdit: _can(_editPermission) ? () => _edit(item) : null,
        onPrint: _can(_printPermission) ? () => _print(item) : null,
        repository: _repository,
      ),
    );
  }
}

class _PlanIndexItem {
  const _PlanIndexItem({
    required this.id,
    required this.title,
    required this.status,
    required this.updatedAt,
    required this.version,
    required this.personName,
    required this.personId,
    required this.memberId,
    required this.photoPath,
    this.workout,
    this.nutrition,
  });

  final String id;
  final String title;
  final String status;
  final DateTime updatedAt;
  final int version;
  final String personName;
  final String personId;
  final String? memberId;
  final String? photoPath;
  final WorkoutProgramRecord? workout;
  final NutritionProgramRecord? nutrition;
}

class _ProgramDetailsDialog extends StatelessWidget {
  const _ProgramDetailsDialog({
    required this.item,
    required this.kind,
    required this.repository,
    this.onEdit,
    this.onPrint,
  });

  final _PlanIndexItem item;
  final ProgramKind kind;
  final ProgramRepository repository;
  final VoidCallback? onEdit;
  final VoidCallback? onPrint;

  @override
  Widget build(BuildContext context) {
    final workout = kind == ProgramKind.workout;
    final snapshot = workout
        ? item.workout!.draft.toJson()
        : item.nutrition!.draftJson;
    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 860,
          maxHeight: MediaQuery.sizeOf(context).height * .86,
        ),
        child: DefaultTabController(
          length: 2,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(22, 18, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            '${item.personName} · ${L10n.tr(context, 'programVersion')} ${item.version}',
                          ),
                        ],
                      ),
                    ),
                    if (onPrint != null)
                      IconButton(
                        tooltip: L10n.tr(context, 'programPrint'),
                        onPressed: onPrint,
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                      ),
                    if (onEdit != null)
                      IconButton(
                        tooltip: L10n.tr(context, 'programEdit'),
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    IconButton(
                      tooltip: L10n.tr(context, 'programCancel'),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              TabBar(
                tabs: [
                  Tab(text: L10n.tr(context, 'programPlanDetails')),
                  Tab(text: L10n.tr(context, 'programHistory')),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _currentDetails(context, workout, snapshot),
                    _history(context, workout),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _currentDetails(
    BuildContext context,
    bool workout,
    Map<String, dynamic> snapshot,
  ) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      ProgramPanel(
        title: L10n.tr(context, 'programPerson'),
        child: Row(
          children: [
            const Icon(Icons.account_circle_outlined, size: 36),
            const SizedBox(width: 10),
            Expanded(child: Text(item.personName)),
            if (item.memberId != null)
              Text(L10n.tr(context, 'programMemberLink'))
            else
              Text(L10n.tr(context, 'programExternalOnly')),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (workout)
        for (final dayValue in (snapshot['days'] as List? ?? const []))
          _workoutDay(context, Map<String, dynamic>.from(dayValue as Map))
      else
        _nutritionDetails(context, snapshot),
    ],
  );

  Widget _workoutDay(BuildContext context, Map<String, dynamic> day) {
    final exercises = day['exercises'] as List? ?? const [];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ProgramPanel(
        title:
            '${day['title'] ?? ''}${day['isRestDay'] == true ? ' · ${L10n.tr(context, 'programRestDay')}' : ''}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final value in exercises)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  '${(value as Map)['nameAr']} · ${(value)['sets'] ?? '—'} × ${(value)['reps'] ?? '—'}',
                ),
              ),
            if (exercises.isEmpty) Text(L10n.tr(context, 'programNoExercises')),
          ],
        ),
      ),
    );
  }

  Widget _nutritionDetails(
    BuildContext context,
    Map<String, dynamic> snapshot,
  ) {
    final calc = Map<String, dynamic>.from(
      snapshot['calculation'] as Map? ?? const {},
    );
    return Column(
      children: [
        ProgramPanel(
          title: L10n.tr(context, 'nutritionEquations'),
          child: Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              for (final key in [
                'selectedMethod',
                'selectedBmrKcal',
                'activityFactor',
                'tdeeKcal',
                'targetCaloriesKcal',
              ])
                Text('$key: ${calc[key] ?? '—'}'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final value in (snapshot['meals'] as List? ?? const []))
          _workoutDay(context, {
            'title': (value as Map)['name'],
            'exercises': [
              for (final item in ((value)['items'] as List? ?? const []))
                {
                  'nameAr': (item as Map)['nameAr'],
                  'sets': (item)['quantity'],
                  'reps': (item)['quantityUnit'],
                },
            ],
          }),
      ],
    );
  }

  Widget _history(BuildContext context, bool workout) =>
      FutureBuilder<List<dynamic>>(
        future: workout
            ? repository.workoutHistory(item.id)
            : repository.nutritionHistory(item.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text(L10n.of(context).error(snapshot.error)));
          }
          final rows = snapshot.data ?? const [];
          return ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final row = rows[index];
              return ListTile(
                tileColor: Theme.of(context).colorScheme.surfaceContainerLow,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: CircleAvatar(child: Text('${row.versionNumber}')),
                title: Text(
                  '${L10n.tr(context, 'programVersion')} ${row.versionNumber}',
                ),
                subtitle: Text(row.createdAt.toLocal().toString()),
                trailing: const Icon(Icons.history_rounded),
              );
            },
          );
        },
      );
}
