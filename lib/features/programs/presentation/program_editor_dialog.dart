import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../app/widgets/user_avatar.dart';
import '../../../app/navigation/app_route_registry.dart';
import '../../../app/navigation/guided_workflow_engine.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';
import '../../../data/local/app_database.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../../../security/app_permission_catalog.dart';
import '../../../features/settings/domain/system_settings.dart';
import '../data/program_repository.dart';
import '../domain/nutrition_calculator.dart';
import '../domain/program_models.dart';
import 'program_library_widgets.dart';
import 'nutrition_meal_builder.dart';
import 'nutrition_pdf_factory.dart';
import 'program_pdf_dialog.dart';

Future<bool?> showProgramEditorDialog(
  BuildContext context, {
  required ProgramRepository repository,
  required ProgramKind kind,
  required Set<String> permissions,
  String? planId,
  ProgramPeopleData? initialPerson,
  WorkoutPlanDraft? workoutDraft,
  NutritionPlanDraft? nutritionDraft,
  SystemSettings? pdfSettings,
  String coachName = '',
}) => showDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (_) => ProgramEditorDialog(
    repository: repository,
    kind: kind,
    permissions: permissions,
    planId: planId,
    initialPerson: initialPerson,
    workoutDraft: workoutDraft,
    nutritionDraft: nutritionDraft,
    pdfSettings: pdfSettings,
    coachName: coachName,
  ),
);

class ProgramEditorDialog extends StatefulWidget {
  const ProgramEditorDialog({
    super.key,
    required this.repository,
    required this.kind,
    required this.permissions,
    this.planId,
    this.initialPerson,
    this.workoutDraft,
    this.nutritionDraft,
    this.pdfSettings,
    this.coachName = '',
  });

  final ProgramRepository repository;
  final ProgramKind kind;
  final Set<String> permissions;
  final String? planId;
  final ProgramPeopleData? initialPerson;
  final WorkoutPlanDraft? workoutDraft;
  final NutritionPlanDraft? nutritionDraft;
  final SystemSettings? pdfSettings;
  final String coachName;

  @override
  State<ProgramEditorDialog> createState() => _ProgramEditorDialogState();
}

class _ProgramEditorDialogState extends State<ProgramEditorDialog>
    with SingleTickerProviderStateMixin {
  static const _uuid = Uuid();
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _notes = TextEditingController();
  final _customGoal = TextEditingController();
  final _duration = TextEditingController();
  final _daysPerWeek = TextEditingController();
  final _memberSearch = TextEditingController();
  final _externalName = TextEditingController();
  final _externalPhone = TextEditingController();
  final _age = TextEditingController();
  final _weight = TextEditingController();
  final _height = TextEditingController();
  final _bodyFat = TextEditingController();
  final _leanMass = TextEditingController();
  final _activityFactor = TextEditingController();
  final _adjustment = TextEditingController(text: '0');
  final _macroProtein = TextEditingController();
  final _macroCarbs = TextEditingController();
  final _macroFat = TextEditingController();
  final _macroPercentProtein = TextEditingController();
  final _macroPercentCarbs = TextEditingController();
  final _macroPercentFat = TextEditingController();
  final _exerciseSearch = TextEditingController();
  final _exerciseLibraryKey = GlobalKey();

  late DateTime _startDate;
  DateTime? _endDate;
  DateTime? _birthDate;
  DateTime? _latestMeasurementDate;
  String? _personId;
  String? _personName;
  String? _personPhone;
  String? _memberId;
  String? _photoPath;
  String? _subscriptionName;
  String? _subscriptionEnd;
  BiologicalSex? _sex;
  String _workoutGoal = 'general_fitness';
  String _workoutLevel = 'beginner';
  NutritionGoal _nutritionGoal = NutritionGoal.maintenance;
  ActivityLevel _activity = ActivityLevel.sedentary;
  BmrMethod? _selectedMethod;
  MacroInputMode _macroMode = MacroInputMode.percentages;
  List<WorkoutDayPlan> _days = [];
  int _selectedWorkoutDayIndex = 0;
  List<NutritionMealPlan> _meals = [];
  int _selectedMealIndex = 0;
  List<ProgramMemberChoice> _memberResults = const [];
  List<TrainingMuscle> _muscles = const [];
  List<TrainingExercise> _exerciseCatalog = const [];
  List<ProgramTemplateRecord> _workoutTemplates = const [];
  final Map<String, Future<(String?, String?)>> _exerciseMediaCache = {};
  final Set<String> _favoriteExercises = {};
  final List<String> _recentExerciseIds = [];
  final List<List<WorkoutDayPlan>> _workoutUndo = [];
  final List<List<WorkoutDayPlan>> _workoutRedo = [];
  String _exerciseQuery = '';
  String _exerciseCategory = '';
  String _workoutViewMode = 'focus';
  bool _libraryCollapsed = false;
  double _workoutSchedulePanelFraction = .23;
  double _workoutLibraryPanelFraction = .31;
  Timer? _workspacePanelPreferenceTimer;
  bool _loadingExerciseCatalog = false;
  ({int dayIndex, int exerciseIndex})? _replaceExercisePosition;
  Timer? _searchTimer;
  String? _error;
  bool _searchingMembers = false;
  bool _saving = false;
  bool _dirty = false;
  bool _savingMeasurement = false;
  bool _loadingPerson = false;
  double? _activityFactorOverride;
  late final TabController _workflowController;
  int _currentStep = 0;
  bool _syncingAssistantGuide = false;

  bool get _workout => widget.kind == ProgramKind.workout;
  bool get _editing => widget.planId != null;
  AppRouteId get _guideRoute =>
      _workout ? AppRouteId.workoutPlans : AppRouteId.nutritionPlans;
  String get _guidePrefix => _workout ? 'workout' : 'nutrition';
  String get _guideWorkflowId =>
      '$_guidePrefix.plan.${_editing ? 'edit' : 'create'}';
  bool get _canMemberSearch =>
      widget.permissions.contains(AppPermissionCatalog.membersView);
  bool get _canCreate => widget.permissions.contains(
    _workout
        ? ProgramRepository.workoutCreate
        : ProgramRepository.nutritionCreate,
  );
  bool get _canEdit => widget.permissions.contains(
    _workout ? ProgramRepository.workoutEdit : ProgramRepository.nutritionEdit,
  );
  bool get _canSave => _editing ? _canEdit : _canCreate;

  @override
  void initState() {
    super.initState();
    if (_workout) _loadWorkoutPanelPreferences();
    _workflowController = TabController(length: _workout ? 4 : 6, vsync: this)
      ..addListener(_syncWorkflowStep);
    AssistantWorkflowRuntime.session.addListener(_assistantWorkflowChanged);
    _startDate = _workout
        ? widget.workoutDraft?.startDate ?? DateTime.now()
        : widget.nutritionDraft?.startDate ?? DateTime.now();
    _endDate = widget.nutritionDraft?.endDate;
    _personId =
        widget.initialPerson?.id ??
        (_workout
            ? widget.workoutDraft?.personId
            : widget.nutritionDraft?.personId);
    _personName = widget.initialPerson?.displayName;
    _personPhone = widget.initialPerson?.phone;
    _memberId = widget.initialPerson?.memberId;
    _sex = _parseSex(widget.initialPerson?.gender);
    _birthDate = widget.initialPerson?.birthDate == null
        ? null
        : DateTime.tryParse(widget.initialPerson!.birthDate!);
    _title.text = _workout
        ? widget.workoutDraft?.title ?? ''
        : widget.nutritionDraft?.title ?? '';
    _notes.text = _workout
        ? widget.workoutDraft?.notes ?? ''
        : widget.nutritionDraft?.notes ?? '';
    _customGoal.text = _workout
        ? widget.workoutDraft?.customGoal ?? ''
        : widget.nutritionDraft?.customGoal ?? '';
    if (_workout) {
      final draft = widget.workoutDraft;
      _workoutGoal = draft?.goalCode ?? 'general_fitness';
      _workoutLevel = draft?.level ?? 'beginner';
      _duration.text = '${draft?.durationDays ?? 56}';
      _daysPerWeek.text = '${draft?.daysPerWeek ?? 3}';
      _days = [
        for (final day in [...?draft?.days])
          day.copyWith(
            dayId: day.dayId ?? _uuid.v4(),
            exercises: [
              for (final exercise in day.exercises)
                exercise.copyWith(itemId: exercise.itemId ?? _uuid.v4()),
            ],
          ),
      ];
    } else {
      final draft = widget.nutritionDraft;
      _nutritionGoal = draft?.goal ?? NutritionGoal.maintenance;
      _selectedMethod = draft?.selectedMethod;
      _activity = draft?.activity ?? ActivityLevel.sedentary;
      _activityFactorOverride = draft?.activityFactorOverride;
      _activityFactor.text =
          (_activityFactorOverride ??
                  NutritionCalculator.activityFactors[_activity]!)
              .toString();
      _adjustment.text = '${draft?.goalAdjustmentKcal ?? 0}';
      _macroMode = draft?.macroMode ?? MacroInputMode.percentages;
      _meals = [
        for (final meal in [...?draft?.meals])
          meal.copyWith(
            id: meal.id ?? _uuid.v4(),
            items: [
              for (final item in meal.items)
                item.copyWith(itemId: item.itemId ?? _uuid.v4()),
            ],
          ),
      ];
      final inputs = draft?.inputs;
      if (inputs != null) {
        _age.text = inputs.ageYears?.toString() ?? '';
        _weight.text = inputs.weightKg?.toString() ?? '';
        _height.text = inputs.heightCm?.toString() ?? '';
        _bodyFat.text = inputs.bodyFatPercent?.toString() ?? '';
        _leanMass.text = inputs.leanMassKg?.toString() ?? '';
      } else {
        if (widget.nutritionDraft == null) {
          _macroPercentProtein.text = '30';
          _macroPercentCarbs.text = '40';
          _macroPercentFat.text = '30';
        }
        _age.text = _ageFromBirthDate(_birthDate)?.toString() ?? '';
      }
      final macros = draft?.macros;
      _macroProtein.text = macros?.proteinGrams.toStringAsFixed(1) ?? '';
      _macroCarbs.text = macros?.carbsGrams.toStringAsFixed(1) ?? '';
      _macroFat.text = macros?.fatGrams.toStringAsFixed(1) ?? '';
      if (draft != null &&
          draft.macroMode == MacroInputMode.percentages &&
          draft.targetCaloriesKcal != null &&
          draft.targetCaloriesKcal! > 0) {
        _macroPercentProtein.text =
            (macros!.proteinGrams * 4 / draft.targetCaloriesKcal! * 100)
                .toStringAsFixed(1);
        _macroPercentCarbs.text =
            (macros.carbsGrams * 4 / draft.targetCaloriesKcal! * 100)
                .toStringAsFixed(1);
        _macroPercentFat.text =
            (macros.fatGrams * 9 / draft.targetCaloriesKcal! * 100)
                .toStringAsFixed(1);
      }
    }
    _loadMuscles();
    if (_workout) {
      _loadWorkoutExerciseLibrary();
      _loadWorkoutTemplates();
    }
    if (_personId != null) {
      _loadPersonMeasurements();
      if (_memberId != null && _canMemberSearch) _loadMemberDecoration();
    }
  }

  @override
  void dispose() {
    AssistantWorkflowRuntime.session.removeListener(_assistantWorkflowChanged);
    _workflowController
      ..removeListener(_syncWorkflowStep)
      ..dispose();
    _searchTimer?.cancel();
    _workspacePanelPreferenceTimer?.cancel();
    for (final controller in [
      _title,
      _notes,
      _customGoal,
      _duration,
      _daysPerWeek,
      _memberSearch,
      _externalName,
      _externalPhone,
      _age,
      _weight,
      _height,
      _bodyFat,
      _leanMass,
      _activityFactor,
      _adjustment,
      _macroProtein,
      _macroCarbs,
      _macroFat,
      _macroPercentProtein,
      _macroPercentCarbs,
      _macroPercentFat,
      _exerciseSearch,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  static const _workoutSchedulePanelPreference =
      'programs.workout.schedulePanelWidth.v1';
  static const _workoutLibraryPanelPreference =
      'programs.workout.libraryPanelWidth.v1';

  Future<void> _loadWorkoutPanelPreferences() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _workoutSchedulePanelFraction =
            (preferences.getDouble(_workoutSchedulePanelPreference) ?? .23)
                .clamp(.15, .25);
        _workoutLibraryPanelFraction =
            (preferences.getDouble(_workoutLibraryPanelPreference) ?? .31)
                .clamp(.25, .45);
      });
    } on Object {
      // Defaults keep the workspace usable when preferences are unavailable.
    }
  }

  void _resizeWorkoutPanel({
    required bool libraryBoundary,
    required double delta,
    required double extent,
  }) {
    final logicalDelta = Directionality.of(context) == TextDirection.rtl
        ? -delta
        : delta;
    final change = logicalDelta / extent.clamp(1, double.infinity);
    setState(() {
      if (libraryBoundary) {
        _workoutLibraryPanelFraction = (_workoutLibraryPanelFraction - change)
            .clamp(.25, .45);
      } else {
        _workoutSchedulePanelFraction = (_workoutSchedulePanelFraction + change)
            .clamp(.15, .25);
      }
    });
    _workspacePanelPreferenceTimer?.cancel();
    _workspacePanelPreferenceTimer = Timer(
      const Duration(milliseconds: 180),
      () async {
        try {
          final preferences = await SharedPreferences.getInstance();
          await preferences.setDouble(
            _workoutSchedulePanelPreference,
            _workoutSchedulePanelFraction,
          );
          await preferences.setDouble(
            _workoutLibraryPanelPreference,
            _workoutLibraryPanelFraction,
          );
        } on Object {
          // The layout remains usable without persistent UI preferences.
        }
      },
    );
  }

  void _resetWorkoutPanelSizes() {
    setState(() {
      _workoutSchedulePanelFraction = .23;
      _workoutLibraryPanelFraction = .31;
    });
    _workspacePanelPreferenceTimer?.cancel();
    _workspacePanelPreferenceTimer = Timer(
      const Duration(milliseconds: 1),
      () async {
        try {
          final preferences = await SharedPreferences.getInstance();
          await preferences.setDouble(_workoutSchedulePanelPreference, .23);
          await preferences.setDouble(_workoutLibraryPanelPreference, .31);
        } on Object {
          // Defaults are retained in memory if persistence is unavailable.
        }
      },
    );
  }

  void _syncWorkflowStep() {
    if (!mounted || _workflowController.index == _currentStep) return;
    setState(() => _currentStep = _workflowController.index);
  }

  void _assistantWorkflowChanged() {
    if (!mounted || _syncingAssistantGuide) return;
    final session = AssistantWorkflowRuntime.session;
    if (!session.active || session.workflow?.id != _guideWorkflowId) return;
    final targetId = session.step?.targetId;
    if (targetId == null) return;
    final stagePrefix = 'program.$_guidePrefix.stage.';
    final targetIndex = targetId.startsWith(stagePrefix)
        ? int.tryParse(targetId.substring(stagePrefix.length))
        : targetId == 'program.$_guidePrefix.save'
        ? _workflowController.length - 1
        : _workout && targetId.startsWith('program.workout.exercise.')
        ? 2
        : !_workout &&
              (targetId.startsWith('program.nutrition.meal.') ||
                  targetId.startsWith('program.nutrition.food.'))
        ? 4
        : null;
    if (targetIndex == null || targetIndex == _workflowController.index) return;
    _syncingAssistantGuide = true;
    if (!_goToStep(targetIndex)) session.previous();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncingAssistantGuide = false;
    });
  }

  Widget _guideStageTarget(int index, Widget child) => GuideTarget(
    id: 'program.$_guidePrefix.stage.$index',
    route: _guideRoute,
    explanationEn: _workout
        ? 'Complete this workout step using the highlighted control.'
        : 'Complete this nutrition step using the highlighted control.',
    explanationAr: _workout
        ? 'أكمل خطوة التدريب باستخدام العنصر المحدد.'
        : 'أكمل خطوة التغذية باستخدام العنصر المحدد.',
    revealTargetInScrollView: false,
    child: child,
  );

  Widget _guideTarget(
    String id,
    Widget child, {
    Key? key,
    bool revealTargetInScrollView = true,
  }) => GuideTarget(
    key: key,
    id: id,
    route: _guideRoute,
    explanationEn: switch (id) {
      'program.workout.exercise.add' =>
        'Choose an exercise in the authorized library, then add it to the selected training day.',
      'program.workout.exercise.prescription' =>
        'Expand this exercise to edit sets, reps, weight, rest, duration, tempo, and instructions.',
      'program.workout.exercise.order' =>
        'Drag exercises to set their order within the training day.',
      _ => 'Use this control to edit the current program.',
    },
    explanationAr:
        'استخدم العنصر لإضافة التمارين أو تحريرها وترتيبها داخل اليوم التدريبي.',
    revealTargetInScrollView: revealTargetInScrollView,
    child: child,
  );

  void _goToNextStep() {
    if (_saving) return;
    _goToStep(_currentStep + 1);
  }

  bool _goToStep(int target) {
    if (_saving || target < 0 || target >= _workflowController.length) {
      return false;
    }
    if (target > 0 && _personId == null) {
      setState(() => _error = t('programPersonRequired'));
      return false;
    }
    if (target > 1 && _title.text.trim().isEmpty) {
      setState(() => _error = t('programTitleRequired'));
      return false;
    }
    if (!_workout && target > 2 && _selectedMethod == null) {
      setState(() => _error = t('nutritionSelectMethod'));
      return false;
    }
    setState(() => _error = null);
    _workflowController.animateTo(
      target,
      duration: MediaQuery.of(context).disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
    return true;
  }

  void _goToPreviousStep() {
    if (_saving || _currentStep == 0) return;
    setState(() => _error = null);
    _workflowController.animateTo(
      _currentStep - 1,
      duration: MediaQuery.of(context).disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  BiologicalSex? _parseSex(String? value) =>
      BiologicalSex.values.where((item) => item.name == value).firstOrNull;

  String t(String key) => L10n.tr(context, key);

  void _markDirty() => _dirty = true;

  void _pushWorkoutUndo() {
    if (!_workout) return;
    _workoutUndo.add(List<WorkoutDayPlan>.of(_days));
    if (_workoutUndo.length > 50) _workoutUndo.removeAt(0);
    _workoutRedo.clear();
  }

  void _undoWorkoutChange() {
    if (!_workout || _workoutUndo.isEmpty || _saving) return;
    setState(() {
      _workoutRedo.add(List<WorkoutDayPlan>.of(_days));
      _days = _workoutUndo.removeLast();
      _selectedWorkoutDayIndex = _days.isEmpty
          ? 0
          : _selectedWorkoutDayIndex.clamp(0, _days.length - 1).toInt();
      _markDirty();
    });
  }

  void _redoWorkoutChange() {
    if (!_workout || _workoutRedo.isEmpty || _saving) return;
    setState(() {
      _workoutUndo.add(List<WorkoutDayPlan>.of(_days));
      _days = _workoutRedo.removeLast();
      _selectedWorkoutDayIndex = _days.isEmpty
          ? 0
          : _selectedWorkoutDayIndex.clamp(0, _days.length - 1).toInt();
      _markDirty();
    });
  }

  Future<void> _requestClose() async {
    if (_saving) return;
    if (_dirty) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(t('programCancel')),
          content: Text(t('programDiscardChanges')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t('programBackToEditing')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(t('programDiscard')),
            ),
          ],
        ),
      );
      if (discard != true) return;
    }
    if (mounted) Navigator.pop(context, false);
  }

  Future<void> _loadMuscles() async {
    try {
      final values = await widget.repository.listMuscles();
      if (mounted) setState(() => _muscles = values);
    } on Object {
      _muscles = const [];
    }
  }

  Future<void> _loadWorkoutExerciseLibrary() async {
    if (!widget.permissions.contains(AppPermissionCatalog.exercisesView)) {
      return;
    }
    setState(() => _loadingExerciseCatalog = true);
    try {
      final values = await widget.repository.listExercises();
      if (mounted) setState(() => _exerciseCatalog = values);
    } on Object catch (error) {
      if (mounted) setState(() => _error = L10n.of(context).error(error));
    } finally {
      if (mounted) setState(() => _loadingExerciseCatalog = false);
    }
  }

  Future<void> _loadWorkoutTemplates() async {
    if (!_canCreate && !_canEdit) return;
    try {
      final values = await widget.repository.listTemplates('workout');
      if (mounted) setState(() => _workoutTemplates = values);
    } on Object {
      // Template browsing is optional; the plan editor remains available.
    }
  }

  Future<(String?, String?)> _exerciseMedia(TrainingExercise exercise) =>
      _exerciseMediaCache.putIfAbsent(exercise.id, () async {
        final values = await Future.wait([
          widget.repository.exerciseMediaPath(exercise.id, 'start'),
          widget.repository.exerciseMediaPath(exercise.id, 'end'),
        ]);
        return (values[0], values[1]);
      });

  void _focusExerciseLibrary() {
    setState(() {
      _libraryCollapsed = false;
      _workoutViewMode = 'focus';
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _exerciseLibraryKey.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: .5,
        );
      }
    });
  }

  void _requestReplaceExercise(int dayIndex, int exerciseIndex) {
    setState(() {
      _replaceExercisePosition = (
        dayIndex: dayIndex,
        exerciseIndex: exerciseIndex,
      );
      _libraryCollapsed = false;
      _workoutViewMode = 'focus';
    });
    _focusExerciseLibrary();
  }

  Future<void> _loadPersonMeasurements() async {
    final personId = _personId;
    if (personId == null) return;
    setState(() => _loadingPerson = true);
    try {
      final rows = await widget.repository.listMeasurements(personId);
      if (!mounted) return;
      if (rows.isNotEmpty && widget.nutritionDraft == null) {
        final latest = rows.first;
        _latestMeasurementDate = latest.measuredAt;
        if (widget.nutritionDraft == null) {
          _weight.text = (latest.weightGrams / 1000).toStringAsFixed(1);
          _height.text = (latest.heightMillimeters / 10).toStringAsFixed(1);
          _bodyFat.text = latest.bodyFatBasisPoints == null
              ? ''
              : (latest.bodyFatBasisPoints! / 100).toStringAsFixed(1);
          _leanMass.text = latest.leanMassGrams == null
              ? ''
              : (latest.leanMassGrams! / 1000).toStringAsFixed(1);
        }
      }
      _age.text = _age.text.isEmpty
          ? _ageFromBirthDate(_birthDate)?.toString() ?? ''
          : _age.text;
    } on Object catch (error) {
      _error = L10n.of(context).error(error);
    } finally {
      if (mounted) setState(() => _loadingPerson = false);
    }
  }

  Future<void> _loadMemberDecoration() async {
    final personId = _personId;
    if (personId == null) return;
    try {
      final path = await widget.repository.photoPathForPerson(personId);
      if (mounted) setState(() => _photoPath = path);
    } on Object {
      // An absent optional avatar does not prevent editing a plan.
    }
  }

  int? _ageFromBirthDate(DateTime? birthDate) {
    if (birthDate == null) return null;
    final now = DateTime.now();
    var age = now.year - birthDate.year;
    if (now.month < birthDate.month ||
        (now.month == birthDate.month && now.day < birthDate.day)) {
      age--;
    }
    return age;
  }

  void _searchMembers(String value) {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 250), () async {
      if (!mounted || !_canMemberSearch || value.trim().length < 2) {
        if (mounted) setState(() => _memberResults = const []);
        return;
      }
      setState(() => _searchingMembers = true);
      try {
        final result = await widget.repository.searchMembers(value);
        if (mounted && value == _memberSearch.text) {
          setState(() => _memberResults = result);
        }
      } on Object catch (error) {
        if (mounted) setState(() => _error = L10n.of(context).error(error));
      } finally {
        if (mounted) setState(() => _searchingMembers = false);
      }
    });
  }

  Future<void> _selectMember(ProgramMemberChoice choice) async {
    if (_editing) return;
    try {
      final personId = await widget.repository.linkMember(
        memberId: choice.member.id,
      );
      final person = await widget.repository.getPerson(
        personId,
        kind: widget.kind,
      );
      if (!mounted) return;
      setState(() {
        _personId = personId;
        _personName = person.displayName;
        _personPhone = person.phone;
        _memberId = person.memberId;
        _photoPath = choice.photoPath;
        _subscriptionName = choice.subscriptionName;
        _subscriptionEnd = choice.subscriptionEnd;
        _sex = _parseSex(person.gender);
        _birthDate = person.birthDate == null
            ? null
            : DateTime.tryParse(person.birthDate!);
        _memberResults = const [];
        _memberSearch.clear();
        _error = null;
        _dirty = true;
      });
      await _loadPersonMeasurements();
    } on Object catch (error) {
      if (mounted) setState(() => _error = L10n.of(context).error(error));
    }
  }

  Future<void> _createExternalPerson() async {
    if (_editing) return;
    final result = await showDialog<_ExternalProfile>(
      context: context,
      builder: (context) => const _ExternalPersonDialog(),
    );
    if (result == null) return;
    try {
      final personId = await widget.repository.createExternalPerson(
        kind: widget.kind,
        displayName: result.name,
        phone: result.phone,
        gender: result.sex,
        birthDate: result.birthDate,
      );
      final person = await widget.repository.getPerson(
        personId,
        kind: widget.kind,
      );
      if (!mounted) return;
      setState(() {
        _personId = personId;
        _personName = person.displayName;
        _personPhone = person.phone;
        _memberId = null;
        _photoPath = null;
        _sex = result.sex;
        _birthDate = result.birthDate;
        _memberResults = const [];
        _error = null;
        _dirty = true;
      });
      await _loadPersonMeasurements();
    } on Object catch (error) {
      if (mounted) setState(() => _error = L10n.of(context).error(error));
    }
  }

  Future<void> _saveProfileDemographics() async {
    final personId = _personId;
    if (personId == null) return;
    try {
      await widget.repository.updatePersonDemographics(
        personId: personId,
        kind: widget.kind,
        gender: _sex,
        birthDate: _birthDate,
      );
      if (!mounted) return;
      _toast(t('programProfileSaved'));
    } on Object catch (error) {
      if (mounted) setState(() => _error = L10n.of(context).error(error));
    }
  }

  Future<void> _saveMeasurement() async {
    final personId = _personId;
    if (personId == null) {
      setState(() => _error = t('programPersonRequired'));
      return;
    }
    final weight = _number(_weight.text);
    final height = _number(_height.text);
    if (weight == null || height == null) {
      setState(() => _error = t('programNoMeasurements'));
      return;
    }
    setState(() => _savingMeasurement = true);
    final measuredAt = DateTime.now();
    try {
      await widget.repository.addMeasurement(
        personId: personId,
        input: BodyMeasurementInput(
          measuredAt: measuredAt,
          weightKg: weight,
          heightCm: height,
          bodyFatPercent: _number(_bodyFat.text),
          leanMassKg: _number(_leanMass.text),
        ),
      );
      if (!mounted) return;
      _latestMeasurementDate = measuredAt;
      setState(() => _error = null);
      _toast(t('programMeasurementSaved'));
    } on Object catch (error) {
      if (mounted) setState(() => _error = L10n.of(context).error(error));
    } finally {
      if (mounted) setState(() => _savingMeasurement = false);
    }
  }

  Future<void> _save({required String status}) async {
    if (_saving) return;
    final personId = _personId;
    if (personId == null) {
      setState(() => _error = t('programPersonRequired'));
      return;
    }
    if (_title.text.trim().isEmpty) {
      setState(() => _error = t('programTitleRequired'));
      return;
    }
    if (_formKey.currentState?.validate() == false) {
      setState(() => _error = t('programValidationFailed'));
      return;
    }
    if (!_canSave) {
      setState(() => _error = t('programPrintNotAllowed'));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_workout) {
        await widget.repository.saveWorkout(
          planId: widget.planId,
          draft: _workoutDraft(status: status),
        );
      } else {
        final draft = _nutritionDraft(status: status);
        if (draft == null) {
          setState(() => _error = t('nutritionSelectMethod'));
          return;
        }
        final mealCalories = _totalMealCalories;
        final targetCalories = draft.targetCaloriesKcal;
        if (mealCalories != null &&
            targetCalories != null &&
            mealCalories > targetCalories + .01) {
          setState(() => _error = t('nutritionCaloriesWouldExceed'));
          return;
        }
        if (_macroMode == MacroInputMode.percentages &&
            !draft.macros.percentagesSumToHundred) {
          setState(() => _error = t('nutritionMacroPercentWarning'));
          return;
        }
        if (_macroMode == MacroInputMode.grams && !draft.macros.caloriesMatch) {
          final accepted = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(t('nutritionMacros')),
              content: Text(t('nutritionMacroMismatchConfirm')),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(t('programCancel')),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(t('programSave')),
                ),
              ],
            ),
          );
          if (accepted != true) return;
        }
        await widget.repository.saveNutrition(
          planId: widget.planId,
          draft: draft,
        );
      }
      if (!mounted) return;
      AssistantWorkflowRuntime.session.completeEvent('$_guideWorkflowId.saved');
      _dirty = false;
      Navigator.pop(context, true);
    } on Object catch (error) {
      if (mounted) setState(() => _error = L10n.of(context).error(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  WorkoutPlanDraft _workoutDraft({required String status}) => WorkoutPlanDraft(
    personId: _personId ?? '',
    title: _title.text.trim(),
    goalCode: _workoutGoal,
    customGoal: _customGoal.text.trim().isEmpty
        ? null
        : _customGoal.text.trim(),
    level: _workoutLevel,
    startDate: _startDate,
    durationDays: int.tryParse(_duration.text) ?? 0,
    daysPerWeek: int.tryParse(_daysPerWeek.text) ?? 0,
    notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    status: status,
    days: _days,
  );

  NutritionPlanDraft? _nutritionDraft({required String status}) {
    final method = _selectedMethod;
    final inputs = _nutritionInputs;
    if (method == null) return null;
    final results = NutritionCalculator.compare(inputs);
    final selected = results.where((r) => r.method == method).firstOrNull;
    final bmr = selected?.kcalPerDay;
    if (bmr == null) return null;
    final target = NutritionCalculator.targetCalories(
      tdeeKcal: NutritionCalculator.tdee(
        bmr,
        _activity,
        activityFactorOverride: _activityFactorValue,
      ),
      goal: _nutritionGoal,
      adjustmentKcal: _nutritionGoal == NutritionGoal.maintenance
          ? 0
          : (_number(_adjustment.text) ?? 0),
    );
    final macro = _calculateMacros(target);
    if (macro == null) return null;
    return NutritionPlanDraft(
      personId: _personId ?? '',
      title: _title.text.trim(),
      goal: _nutritionGoal,
      customGoal: _customGoal.text.trim().isEmpty
          ? null
          : _customGoal.text.trim(),
      startDate: _startDate,
      endDate: _endDate,
      inputs: inputs,
      selectedMethod: method,
      activity: _activity,
      activityFactorOverride: _activityFactorOverride,
      goalAdjustmentKcal: _nutritionGoal == NutritionGoal.maintenance
          ? 0
          : (_number(_adjustment.text) ?? 0),
      macros: macro,
      macroMode: _macroMode,
      meals: _meals,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      status: status,
    );
  }

  NutritionInputs get _nutritionInputs => NutritionInputs(
    sex: _sex,
    ageYears: int.tryParse(_age.text) ?? _ageFromBirthDate(_birthDate),
    weightKg: _number(_weight.text),
    heightCm: _number(_height.text),
    bodyFatPercent: _number(_bodyFat.text),
    leanMassKg: _number(_leanMass.text),
  );

  double? get _activityFactorValue {
    final entered = _number(_activityFactor.text);
    final standard = NutritionCalculator.activityFactors[_activity]!;
    if (entered == null || (entered - standard).abs() < .0001) return null;
    return entered;
  }

  MacroCalculation? _calculateMacros(double target) {
    try {
      if (_macroMode == MacroInputMode.percentages) {
        final p = _number(_macroPercentProtein.text);
        final c = _number(_macroPercentCarbs.text);
        final f = _number(_macroPercentFat.text);
        if (p == null || c == null || f == null) return null;
        return NutritionCalculator.macrosFromPercentages(
          targetCaloriesKcal: target,
          proteinPercent: p,
          carbsPercent: c,
          fatPercent: f,
        );
      }
      final p = _number(_macroProtein.text);
      final c = _number(_macroCarbs.text);
      final f = _number(_macroFat.text);
      if (p == null || c == null || f == null) return null;
      return NutritionCalculator.macrosFromGrams(
        targetCaloriesKcal: target,
        proteinGrams: p,
        carbsGrams: c,
        fatGrams: f,
      );
    } on ArgumentError {
      return null;
    }
  }

  double? _number(String raw) =>
      double.tryParse(raw.trim().replaceAll(',', '.'));

  void _toast(String message) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _workout
        ? [
            t('programPerson'),
            t('programPlanDetails'),
            t('programTabSchedule'),
            t('programTabPreview'),
          ]
        : [
            t('programPerson'),
            t('programPlanDetails'),
            t('programTabCalculator'),
            t('nutritionMacros'),
            t('programTabMeals'),
            t('programTabPreview'),
          ];
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _requestClose,
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
            _undoWorkoutChange,
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
          shift: true,
        ): _redoWorkoutChange,
        const SingleActivator(LogicalKeyboardKey.keyY, control: true):
            _redoWorkoutChange,
      },
      child: Dialog.fullscreen(
        backgroundColor: Theme.of(context).colorScheme.surface,
        child: SizedBox.expand(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(tabs),
                  const Divider(height: 1),
                  Expanded(
                    child: Form(
                      key: _formKey,
                      child: TabBarView(
                        key: const ValueKey('program-editor-tab-view'),
                        controller: _workflowController,
                        physics: const NeverScrollableScrollPhysics(),
                        children: _workout
                            ? [
                                _personSelectionTab(),
                                _workoutPlanDetailsTab(),
                                _workoutScheduleTab(),
                                _workoutPreviewTab(),
                              ]
                            : [
                                _personSelectionTab(),
                                _nutritionPlanDetailsTab(),
                                _nutritionCalculatorTab(),
                                _nutritionTargetsTab(),
                                _nutritionMealsTab(),
                                _nutritionPreviewTab(),
                              ],
                      ),
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        18,
                        0,
                        18,
                        6,
                      ),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const Divider(height: 1),
                  _footer(),
                ],
              ),
              GuidedCoachmarkOverlay(
                session: AssistantWorkflowRuntime.session,
                currentRoute: _guideRoute,
                onNavigate: (_) {},
                reducedMotion: MediaQuery.of(context).disableAnimations,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(List<String> tabs) {
    final title = _editing
        ? t('programEdit')
        : t(_workout ? 'workoutPlansCreate' : 'nutritionPlansCreate');
    final colors = Theme.of(context).colorScheme;
    return Column(
      key: const ValueKey('program-editor-header'),
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 12, 8),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _workout
                      ? Icons.fitness_center_rounded
                      : Icons.restaurant_menu_rounded,
                  color: colors.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      t(
                        _workout
                            ? 'workoutPlansSubtitle'
                            : 'nutritionPlansSubtitle',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (_canCreate && !_editing)
                IconButton(
                  tooltip: t('programApplyTemplate'),
                  onPressed: _applyTemplate,
                  icon: const Icon(Icons.dashboard_customize_outlined),
                ),
              IconButton(
                tooltip: t('programCancel'),
                onPressed: _requestClose,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 2),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final steps = [
                for (var index = 0; index < tabs.length; index++)
                  _workflowStep(index, tabs[index]),
              ];
              if (constraints.maxWidth < 720) {
                return SingleChildScrollView(
                  key: const ValueKey('program-workflow-steps-scroll'),
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var index = 0; index < steps.length; index++) ...[
                        if (index > 0) const SizedBox(width: 8),
                        steps[index],
                      ],
                    ],
                  ),
                );
              }
              return Wrap(spacing: 8, runSpacing: 8, children: steps);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 9, 20, 12),
          child: Row(
            children: [
              Text(
                L10n.tr(context, 'programWorkflowStep', [
                  '${_currentStep + 1}',
                  '${tabs.length}',
                ]),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: (_currentStep + 1) / tabs.length),
                  duration: MediaQuery.of(context).disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      minHeight: 4,
                      value: value,
                      backgroundColor: colors.surfaceContainerHighest,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${(((_currentStep + 1) / tabs.length) * 100).round()}%',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _workflowStep(int index, String label) {
    final colors = Theme.of(context).colorScheme;
    final active = index == _currentStep;
    final complete = index < _currentStep;
    return Semantics(
      button: true,
      selected: active,
      label: '${index + 1}. $label',
      child: InkWell(
        key: ValueKey('program-step-$index'),
        onTap: () => _goToStep(index),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 12, 6),
          decoration: BoxDecoration(
            color: active ? colors.primaryContainer : colors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? colors.primary : colors.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 10,
                backgroundColor: complete || active
                    ? colors.primary
                    : colors.surfaceContainerHighest,
                child: complete
                    ? Icon(
                        Icons.check_rounded,
                        size: 13,
                        color: colors.onPrimary,
                      )
                    : Text(
                        '${index + 1}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: active
                              ? colors.onPrimary
                              : colors.onSurfaceVariant,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: active ? colors.onPrimaryContainer : colors.onSurface,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _footer() => GuideTarget(
    key: const ValueKey('program-editor-footer'),
    id: 'program.$_guidePrefix.save',
    route: _guideRoute,
    explanationAr:
        'أزرار حفظ الخطة كمسودة أو نشطة؛ لا يُعلن النجاح إلا بعد اكتمال الحفظ الفعلي.',
    explanationEn:
        'Save the plan as a draft or active. Success is reported only after the actual save completes.',
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (_currentStep > 0)
            TextButton.icon(
              onPressed: _saving ? null : _goToPreviousStep,
              icon: Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_right_rounded
                    : Icons.chevron_left_rounded,
              ),
              label: Text(t('programPreviousStep')),
            ),
          if (_currentStep < _workflowController.length - 1)
            FilledButton.icon(
              onPressed: _saving ? null : _goToNextStep,
              icon: Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
              ),
              label: Text(t('programNextStep')),
            ),
          Tooltip(
            message: t('programSaveTemplate'),
            child: IconButton.filledTonal(
              key: const ValueKey('program-save-template'),
              onPressed: _saving || !_canCreate || _personId == null
                  ? null
                  : _saveAsTemplate,
              icon: const Icon(Icons.bookmark_add_outlined, size: 19),
            ),
          ),
          TextButton(
            onPressed: _saving ? null : _requestClose,
            child: Text(t('programCancel')),
          ),
          OutlinedButton.icon(
            onPressed: _saving || !_canSave
                ? null
                : () => _save(status: 'draft'),
            icon: _saving
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(t('programSaveDraft')),
          ),
          if (_currentStep == _workflowController.length - 1)
            FilledButton.icon(
              onPressed: _saving || !_canSave
                  ? null
                  : () => _save(status: 'active'),
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(t('programSaveActive')),
            ),
        ],
      ),
    ),
  );

  Widget _personSelectionTab() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      ProgramPanel(
        title: t('programPerson'),
        trailing: _personId == null && !_editing && _canCreate
            ? FilledButton.tonalIcon(
                onPressed: _createExternalPerson,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: Text(t('programCreateExternal')),
              )
            : null,
        child: _guideStageTarget(
          0,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_personId == null && !_editing) ...[
                if (_canMemberSearch) ...[
                  TextField(
                    controller: _memberSearch,
                    onChanged: _searchMembers,
                    decoration: InputDecoration(
                      labelText: t('programSearchMembers'),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchingMembers
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                  if (_memberResults.isNotEmpty)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 210),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _memberResults.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = _memberResults[index];
                          return ListTile(
                            leading: UserAvatar(
                              photoPath: item.photoPath,
                              size: 38,
                            ),
                            title: Text(item.member.name),
                            subtitle: Text(
                              '${item.member.memberCode} ? ${item.member.phone}',
                            ),
                            trailing: const Icon(
                              Icons.add_circle_outline_rounded,
                            ),
                            onTap: () => _selectMember(item),
                          );
                        },
                      ),
                    ),
                ] else
                  Text(t('programPersonSearchPermission')),
              ] else if (_personId != null)
                _selectedPersonCard(),
              if (_personId == null && !_editing && !_canCreate)
                Text(t('programNoMemberPermission')),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _workoutPlanDetailsTab() => ListView(
    key: const ValueKey('workout-plan-details-scroll'),
    padding: const EdgeInsets.all(20),
    children: [
      ProgramPanel(
        title: t('programGoal'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('programWorkoutGoalHint'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            _workoutGoalSelector(),
            if (_workoutGoal == 'custom') ...[
              const SizedBox(height: 12),
              _field(_customGoal, t('programCustomGoal')),
            ],
          ],
        ),
      ),
      const SizedBox(height: 14),
      ProgramPanel(
        title: t('programPlanDetails'),
        child: Column(
          children: [
            _guideStageTarget(
              1,
              _field(_title, t('programTitle'), requiredField: true),
            ),
            const SizedBox(height: 12),
            _responsiveFields([
              _dropdown<String>(
                label: t('programLevel'),
                value: _workoutLevel,
                items: {
                  'beginner': 'programBeginner',
                  'intermediate': 'programIntermediate',
                  'advanced': 'programAdvanced',
                },
                onChanged: (value) => setState(() {
                  _workoutLevel = value!;
                  _markDirty();
                }),
              ),
              _dateField(
                t('programStartDate'),
                _startDate,
                (value) => setState(() {
                  _startDate = value;
                  _markDirty();
                }),
              ),
              _field(
                _duration,
                t('programDurationDays'),
                keyboardType: TextInputType.number,
              ),
              _field(
                _daysPerWeek,
                t('programDaysPerWeek'),
                keyboardType: TextInputType.number,
                readOnly: true,
              ),
            ]),
            const SizedBox(height: 12),
            _field(_notes, t('programCoachNotes'), maxLines: 3),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                '${t('programDateRange')}: ${_dateLabel(_startDate)} \u2013 ${_dateLabel(_startDate.add(Duration(days: math.max(0, (int.tryParse(_duration.text) ?? 1) - 1))))}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _workoutGoalSelector() {
    const goals = <(String, String, IconData)>[
      ('hypertrophy', 'programGoalHypertrophy', Icons.fitness_center_rounded),
      ('strength', 'programGoalStrength', Icons.bolt_rounded),
      ('fat_loss', 'programGoalFatLoss', Icons.local_fire_department_outlined),
      ('general_fitness', 'programGoalFitness', Icons.directions_run_rounded),
      ('endurance', 'programGoalEndurance', Icons.favorite_border_rounded),
      ('custom', 'programGoalCustom', Icons.tune_rounded),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 850
            ? 3
            : constraints.maxWidth >= 500
            ? 2
            : 1;
        const spacing = 8.0;
        final cardWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        final colors = Theme.of(context).colorScheme;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final (code, label, icon) in goals)
              SizedBox(
                width: cardWidth,
                child: Semantics(
                  button: true,
                  selected: _workoutGoal == code,
                  label: t(label),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: ValueKey('workout-goal-$code'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() {
                        _workoutGoal = code;
                        _markDirty();
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        constraints: const BoxConstraints(minHeight: 54),
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          12,
                          8,
                          10,
                          8,
                        ),
                        decoration: BoxDecoration(
                          color: _workoutGoal == code
                              ? colors.primaryContainer.withValues(alpha: .55)
                              : colors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _workoutGoal == code
                                ? colors.primary
                                : colors.outlineVariant,
                            width: _workoutGoal == code ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              icon,
                              size: 19,
                              color: _workoutGoal == code
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                t(label),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      fontWeight: _workoutGoal == code
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                              ),
                            ),
                            if (_workoutGoal == code) ...[
                              const SizedBox(width: 4),
                              Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                                color: colors.primary,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _nutritionPlanDetailsTab() => ListView(
    key: const ValueKey('nutrition-plan-details-scroll'),
    padding: const EdgeInsets.all(20),
    children: [
      ProgramPanel(
        title: t('programPlanDetails'),
        child: Column(
          children: [
            _guideStageTarget(
              1,
              _field(_title, t('programTitle'), requiredField: true),
            ),
            const SizedBox(height: 12),
            _nutritionGoalCards(),
            const SizedBox(height: 12),
            _responsiveFields([
              if (_nutritionGoal == NutritionGoal.custom)
                _field(_customGoal, t('programCustomGoal')),
              _dateField(
                t('programStartDate'),
                _startDate,
                (value) => setState(() {
                  _startDate = value;
                  _markDirty();
                }),
              ),
              _dateField(
                t('nutritionPlanEndDate'),
                _endDate,
                (value) => setState(() {
                  _endDate = value;
                  _markDirty();
                }),
                optional: true,
              ),
            ]),
            const SizedBox(height: 12),
            _field(_notes, t('programCoachNotes'), maxLines: 3),
          ],
        ),
      ),
    ],
  );

  Widget _nutritionGoalCards() {
    final colors = Theme.of(context).colorScheme;
    const options = <(NutritionGoal, String, IconData)>[
      (
        NutritionGoal.fatLoss,
        'nutritionFatLoss',
        Icons.local_fire_department_outlined,
      ),
      (
        NutritionGoal.maintenance,
        'nutritionMaintenance',
        Icons.balance_rounded,
      ),
      (
        NutritionGoal.weightGain,
        'nutritionWeightGain',
        Icons.trending_up_rounded,
      ),
      (
        NutritionGoal.muscleGain,
        'nutritionMuscleGain',
        Icons.fitness_center_rounded,
      ),
      (NutritionGoal.custom, 'nutritionCustomGoal', Icons.tune_rounded),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 7),
          child: Text(
            t('nutritionGoal'),
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 980
                ? 5
                : constraints.maxWidth >= 620
                ? 3
                : 2;
            final gap = 8.0;
            final itemWidth =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final option in options)
                  SizedBox(
                    width: itemWidth,
                    child: InkWell(
                      key: ValueKey('nutrition-goal-${option.$1.name}'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() {
                        _nutritionGoal = option.$1;
                        if (_nutritionGoal == NutritionGoal.maintenance) {
                          _adjustment.text = '0';
                        }
                        _markDirty();
                      }),
                      child: AnimatedContainer(
                        duration: MediaQuery.of(context).disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                        constraints: const BoxConstraints(minHeight: 54),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _nutritionGoal == option.$1
                              ? colors.primaryContainer.withValues(alpha: .56)
                              : colors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _nutritionGoal == option.$1
                                ? colors.primary
                                : colors.outlineVariant,
                            width: _nutritionGoal == option.$1 ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              option.$3,
                              size: 18,
                              color: _nutritionGoal == option.$1
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                t(option.$2),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(
                                      fontWeight: _nutritionGoal == option.$1
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                              ),
                            ),
                            if (_nutritionGoal == option.$1)
                              Icon(
                                Icons.check_circle_rounded,
                                size: 16,
                                color: colors.primary,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _selectedPersonCard() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Row(
      children: [
        UserAvatar(photoPath: _photoPath, size: 56),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _personName ?? '',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                _memberId == null
                    ? t('programExternalOnly')
                    : t('programMemberLink'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (_personPhone?.isNotEmpty == true) Text(_personPhone!),
              if (_workout &&
                  (_age.text.isNotEmpty ||
                      _weight.text.isNotEmpty ||
                      _height.text.isNotEmpty))
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    if (_age.text.isNotEmpty)
                      Text('${t('nutritionAge')}: ${_age.text}'),
                    if (_weight.text.isNotEmpty)
                      Text('${t('programWeight')}: ${_weight.text} kg'),
                    if (_height.text.isNotEmpty)
                      Text('${t('programHeight')}: ${_height.text} cm'),
                  ],
                ),
              if (_workout && _latestMeasurementDate != null)
                Text(
                  '${t('programCurrentMeasurement')}: ${_dateLabel(_latestMeasurementDate!)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              if (_subscriptionName != null)
                Text(
                  '$_subscriptionName${_subscriptionEnd == null ? '' : ' • $_subscriptionEnd'}',
                ),
            ],
          ),
        ),
        if (!_editing)
          IconButton(
            tooltip: t('programChangePerson'),
            onPressed: () => setState(() {
              _personId = null;
              _personName = null;
              _memberId = null;
              _photoPath = null;
              _subscriptionName = null;
              _subscriptionEnd = null;
              _dirty = true;
            }),
            icon: const Icon(Icons.swap_horiz_rounded),
          ),
      ],
    ),
  );

  Widget _workoutScheduleTab() {
    final selectedIndex = _days.isEmpty
        ? 0
        : _selectedWorkoutDayIndex.clamp(0, _days.length - 1).toInt();
    return LayoutBuilder(
      builder: (context, constraints) {
        final hasSelectedDay = _days.isNotEmpty;
        final studio =
            constraints.maxWidth >= 1240 &&
            hasSelectedDay &&
            !_libraryCollapsed;
        final schedule = _workoutSchedulePanel(selectedIndex, expanded: studio);
        final selectedDay = hasSelectedDay
            ? _selectedWorkoutDayPanel(selectedIndex, expanded: studio)
            : null;
        final wide = constraints.maxWidth >= 740 && selectedDay != null;
        final workspaceWidth = (constraints.maxWidth - 48)
            .clamp(1, double.infinity)
            .toDouble();
        final scheduleWidth = (workspaceWidth * _workoutSchedulePanelFraction)
            .clamp(180.0, math.max(180.0, workspaceWidth * .25))
            .toDouble();
        final libraryWidth = (workspaceWidth * _workoutLibraryPanelFraction)
            .clamp(250.0, math.max(250.0, workspaceWidth * .45))
            .toDouble();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 0),
              child: _workoutScheduleSummary(),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 0),
              child: _workoutWorkspaceToolbar(),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: LayoutBuilder(
                builder: (context, bodyConstraints) {
                  final studioHeight = bodyConstraints.maxHeight.isFinite
                      ? bodyConstraints.maxHeight
                      : MediaQuery.sizeOf(context).height - 250;
                  return ListView(
                    key: const ValueKey('workout-schedule-scroll'),
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      16,
                      4,
                      16,
                      20,
                    ),
                    children: [
                      if (_workoutViewMode == 'weekly')
                        _weeklyScheduleView()
                      else if (_workoutViewMode == 'board')
                        _workoutBoardView()
                      else if (studio)
                        SizedBox(
                          height: studioHeight,
                          child: Row(
                            key: const ValueKey('workout-schedule-layout-wide'),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(width: scheduleWidth, child: schedule),
                              ProgramWorkspaceDivider(
                                key: const ValueKey('workout-schedule-resizer'),
                                onDrag: (delta) => _resizeWorkoutPanel(
                                  libraryBoundary: false,
                                  delta: delta,
                                  extent: workspaceWidth,
                                ),
                                onReset: _resetWorkoutPanelSizes,
                              ),
                              Expanded(child: selectedDay!),
                              ProgramWorkspaceDivider(
                                key: const ValueKey('workout-library-resizer'),
                                onDrag: (delta) => _resizeWorkoutPanel(
                                  libraryBoundary: true,
                                  delta: delta,
                                  extent: workspaceWidth,
                                ),
                                onReset: _resetWorkoutPanelSizes,
                              ),
                              SizedBox(
                                width: libraryWidth,
                                child: _exerciseLibraryPanel(
                                  selectedIndex,
                                  expanded: true,
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (wide)
                        Column(
                          key: const ValueKey('workout-schedule-layout-wide'),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 4, child: schedule),
                                const SizedBox(width: 12),
                                Expanded(flex: 8, child: selectedDay),
                              ],
                            ),
                            if (!_libraryCollapsed) ...[
                              const SizedBox(height: 10),
                              _exerciseLibraryPanel(selectedIndex),
                            ],
                          ],
                        )
                      else ...[
                        schedule,
                        if (selectedDay != null) ...[
                          const SizedBox(height: 12),
                          selectedDay,
                        ],
                        if (!_libraryCollapsed) ...[
                          const SizedBox(height: 12),
                          _exerciseLibraryPanel(selectedIndex),
                        ],
                      ],
                      if (_days.length < 7 && _days.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '${t('programUnconfiguredDays')}: ${TopGymDisplayFormat.number(7 - _days.length)}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ),
                      if (_hasMuscleOverlap) ...[
                        const SizedBox(height: 12),
                        _scheduleNotice(
                          Icons.warning_amber_rounded,
                          t('programTrainingOverlapWarning'),
                          Theme.of(context).colorScheme.tertiary,
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _workoutWorkspaceToolbar() => Wrap(
    spacing: 8,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      SegmentedButton<String>(
        key: const ValueKey('workout-view-modes'),
        segments: [
          ButtonSegment(
            value: 'focus',
            icon: const Icon(Icons.center_focus_strong_rounded),
            label: Text(t('workoutViewFocus')),
          ),
          ButtonSegment(
            value: 'board',
            icon: const Icon(Icons.dashboard_outlined),
            label: Text(t('workoutViewBoard')),
          ),
          ButtonSegment(
            value: 'weekly',
            icon: const Icon(Icons.calendar_view_week_rounded),
            label: Text(t('workoutViewWeekly')),
          ),
        ],
        selected: {_workoutViewMode},
        onSelectionChanged: (values) =>
            setState(() => _workoutViewMode = values.first),
      ),
      IconButton.filledTonal(
        key: const ValueKey('workout-undo'),
        tooltip: t('programUndo'),
        onPressed: _workoutUndo.isEmpty ? null : _undoWorkoutChange,
        icon: const Icon(Icons.undo_rounded),
      ),
      IconButton.filledTonal(
        key: const ValueKey('workout-redo'),
        tooltip: t('programRedo'),
        onPressed: _workoutRedo.isEmpty ? null : _redoWorkoutChange,
        icon: const Icon(Icons.redo_rounded),
      ),
      IconButton.filledTonal(
        tooltip: t(
          _libraryCollapsed ? 'workoutShowLibrary' : 'workoutHideLibrary',
        ),
        onPressed: () => setState(() => _libraryCollapsed = !_libraryCollapsed),
        icon: Icon(
          _libraryCollapsed ? Icons.menu_book_rounded : Icons.menu_open_rounded,
        ),
      ),
      OutlinedButton.icon(
        key: const ValueKey('workout-apply-template'),
        onPressed: _workoutTemplates.isEmpty ? null : _chooseWorkoutTemplate,
        icon: const Icon(Icons.dashboard_customize_outlined, size: 18),
        label: Text(t('programApplyTemplate')),
      ),
      IconButton(
        key: const ValueKey('workout-save-template'),
        tooltip: t('programSaveTemplate'),
        onPressed: _days.isEmpty ? null : _saveWorkoutTemplate,
        icon: const Icon(Icons.bookmark_add_outlined),
      ),
    ],
  );

  Future<void> _saveWorkoutTemplate({
    List<WorkoutDayPlan>? days,
    bool singleDay = false,
  }) async {
    final controller = TextEditingController(
      text: singleDay ? days?.firstOrNull?.title ?? '' : _title.text.trim(),
    );
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('programSaveTemplate')),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: t('programTemplateName')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t('programCancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: Text(t('programSave')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    try {
      await widget.repository.saveTemplate(
        kind: 'workout',
        title: name,
        payload: {
          'scope': singleDay ? 'day' : 'week',
          'days': (days ?? _days).map((day) => day.toJson()).toList(),
        },
      );
      await _loadWorkoutTemplates();
      if (mounted) _toast(t('workoutTemplateSaved'));
    } on Object catch (error) {
      if (mounted) setState(() => _error = L10n.of(context).error(error));
    }
  }

  Future<void> _chooseWorkoutTemplate() async {
    if (_workoutTemplates.isEmpty) return;
    final selected = await showDialog<ProgramTemplateRecord>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('programApplyTemplate')),
        content: SizedBox(
          width: 460,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _workoutTemplates.length,
            itemBuilder: (context, index) {
              final template = _workoutTemplates[index];
              final count =
                  (template.payload['days'] as List? ?? const []).length;
              return ListTile(
                leading: const Icon(Icons.view_week_rounded),
                title: Text(template.row.title),
                subtitle: Text(
                  '${TopGymDisplayFormat.number(count)} ${t('programConfiguredDays')}',
                ),
                onTap: () => Navigator.pop(context, template),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t('programCancel')),
          ),
        ],
      ),
    );
    if (selected == null || !mounted) return;
    final isDayTemplate = selected.payload['scope'] == 'day';
    if (!isDayTemplate && _days.isNotEmpty) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(t('workoutReplaceScheduleTitle')),
          content: Text(t('workoutReplaceScheduleBody')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t('programCancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(t('programApplyTemplate')),
            ),
          ],
        ),
      );
      if (replace != true || !mounted) return;
    }
    final rawDays = selected.payload['days'] as List? ?? const [];
    if (rawDays.length > 7 || (isDayTemplate && _days.length >= 7)) {
      setState(() => _error = t('programWeekFull'));
      return;
    }
    final parsedDays = [
      for (final raw in rawDays)
        WorkoutDayPlan.fromJson(Map<String, dynamic>.from(raw as Map)),
    ];
    _pushWorkoutUndo();
    setState(() {
      if (isDayTemplate) {
        final used = _days.map((day) => day.weekday).toSet();
        final weekday = List<int>.generate(
          7,
          (i) => i + 1,
        ).firstWhere((day) => !used.contains(day));
        final templateDay = parsedDays.single;
        _days.add(
          templateDay.copyWith(
            dayId: _uuid.v4(),
            weekday: weekday,
            title: _weekday(weekday),
            exercises: [
              for (final exercise in templateDay.exercises)
                _cloneWorkoutExercise(exercise),
            ],
          ),
        );
        _selectedWorkoutDayIndex = _days.length - 1;
      } else {
        _days = [
          for (var index = 0; index < parsedDays.length; index++)
            parsedDays[index].copyWith(
              dayId: _uuid.v4(),
              weekday: index + 1,
              exercises: [
                for (final exercise in parsedDays[index].exercises)
                  _cloneWorkoutExercise(exercise),
              ],
            ),
        ];
        _selectedWorkoutDayIndex = 0;
      }
      _markDirty();
    });
  }

  Widget _exerciseLibraryPanel(int dayIndex, {bool expanded = false}) {
    final query = _exerciseQuery.trim().toLowerCase();
    final visible = _exerciseCatalog.where((exercise) {
      final name = '${exercise.nameAr} ${exercise.nameEn ?? ''}'.toLowerCase();
      final category = exercise.category ?? '';
      final queryMatches = query.isEmpty || name.contains(query);
      final categoryMatches =
          _exerciseCategory.isEmpty || category == _exerciseCategory;
      final usageMatches = switch (_exerciseLibraryFilter) {
        'favorites' => _favoriteExercises.contains(exercise.id),
        'recent' => _recentExerciseIds.contains(exercise.id),
        _ => true,
      };
      return queryMatches && categoryMatches && usageMatches;
    }).toList();
    final categories =
        _exerciseCatalog
            .map((exercise) => exercise.category)
            .whereType<String>()
            .where((category) => category.trim().isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    return ProgramPanel(
      key: _exerciseLibraryKey,
      title: t('workoutExerciseLibrary'),
      expandChild: expanded,
      trailing: IconButton(
        tooltip: t('workoutRefreshLibrary'),
        onPressed: _loadingExerciseCatalog ? null : _loadWorkoutExerciseLibrary,
        icon: const Icon(Icons.refresh_rounded),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey('workout-exercise-search'),
            controller: _exerciseSearch,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: t('programSearchExercises'),
              suffixIcon: _exerciseQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: t('programClearSearch'),
                      onPressed: () {
                        _exerciseSearch.clear();
                        setState(() => _exerciseQuery = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
            onChanged: (value) => setState(() => _exerciseQuery = value),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            runSpacing: 2,
            children: [
              for (final entry in [
                ('all', t('workoutLibraryAll')),
                ('favorites', t('workoutLibraryFavorites')),
                ('recent', t('workoutLibraryRecent')),
              ])
                ChoiceChip(
                  label: Text(entry.$2),
                  selected: _exerciseLibraryFilter == entry.$1,
                  onSelected: (_) =>
                      setState(() => _exerciseLibraryFilter = entry.$1),
                ),
              if (categories.isNotEmpty)
                PopupMenuButton<String>(
                  tooltip: t('workoutFilterCategory'),
                  onSelected: (value) =>
                      setState(() => _exerciseCategory = value),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: '',
                      child: Text(t('workoutLibraryAll')),
                    ),
                    for (final category in categories)
                      PopupMenuItem(value: category, child: Text(category)),
                  ],
                  child: Chip(
                    avatar: const Icon(Icons.filter_list_rounded, size: 17),
                    label: Text(
                      _exerciseCategory.isEmpty
                          ? t('workoutFilterCategory')
                          : _exerciseCategory,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (!widget.permissions.contains(AppPermissionCatalog.exercisesView))
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(t('programNoCatalogPermission')),
            )
          else if (_loadingExerciseCatalog)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (visible.isEmpty)
            Padding(
              padding: EdgeInsets.all(expanded ? 4 : 12),
              child: Text(
                _exerciseCatalog.isEmpty
                    ? t('workoutLibraryEmpty')
                    : t('programNoExercises'),
                maxLines: expanded ? 2 : null,
                overflow: expanded ? TextOverflow.ellipsis : null,
              ),
            )
          else if (expanded)
            Expanded(
              child: ListView.separated(
                key: const ValueKey('workout-exercise-library-list'),
                itemCount: visible.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) =>
                    _exerciseLibraryListItem(context, visible, index, dayIndex),
              ),
            )
          else
            SizedBox(
              height: 410,
              child: ListView.separated(
                key: const ValueKey('workout-exercise-library-list'),
                itemCount: visible.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) =>
                    _exerciseLibraryListItem(context, visible, index, dayIndex),
              ),
            ),
        ],
      ),
    );
  }

  Widget _exerciseLibraryListItem(
    BuildContext context,
    List<TrainingExercise> visible,
    int index,
    int dayIndex,
  ) {
    final colors = Theme.of(context).colorScheme;
    final exercise = visible[index];
    final name = L10n.of(context).isEnglish
        ? exercise.nameEn ?? exercise.nameAr
        : exercise.nameAr;
    final summary = [
      exercise.category,
      exercise.equipment,
      exercise.setsRange,
      exercise.repsRange,
    ].whereType<String>().where((value) => value.isNotEmpty).join(' · ');
    return FutureBuilder<(String?, String?)>(
      future: _exerciseMedia(exercise),
      builder: (context, snapshot) {
        final paths = snapshot.data;
        final addButton = IconButton(
          key: ValueKey('workout-add-exercise-${exercise.id}'),
          tooltip: t('programAddExercise'),
          visualDensity: VisualDensity.compact,
          onPressed:
              dayIndex >= 0 &&
                  dayIndex < _days.length &&
                  !_days[dayIndex].isRestDay
              ? () => _appendCatalogExercise(exercise, dayIndex)
              : null,
          icon: const Icon(Icons.add_circle_outline_rounded),
        );
        return LongPressDraggable<TrainingExercise>(
          data: exercise,
          feedback: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 250,
              child: ListTile(
                leading: const Icon(Icons.fitness_center_rounded),
                title: Text(name, maxLines: 1),
              ),
            ),
          ),
          child: Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              dense: true,
              leading: TrainingLibraryImage(
                path: paths?.$1 ?? paths?.$2,
                width: 52,
                height: 48,
              ),
              title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                summary.isEmpty ? t('workoutExercise') : summary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Wrap(
                spacing: 0,
                children: [
                  IconButton(
                    tooltip: t('workoutFavorite'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() {
                      if (!_favoriteExercises.add(exercise.id)) {
                        _favoriteExercises.remove(exercise.id);
                      }
                    }),
                    icon: Icon(
                      _favoriteExercises.contains(exercise.id)
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: _favoriteExercises.contains(exercise.id)
                          ? colors.error
                          : null,
                      size: 18,
                    ),
                  ),
                  if (index == 0)
                    _guideTarget(
                      'program.workout.exercise.add',
                      addButton,
                      revealTargetInScrollView: false,
                    )
                  else
                    addButton,
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _exerciseLibraryFilter = 'all';

  Widget _weeklyScheduleView() => Wrap(
    key: const ValueKey('workout-weekly-view'),
    spacing: 8,
    runSpacing: 8,
    children: [
      for (var weekday = 1; weekday <= 7; weekday++) _weeklyDayCard(weekday),
    ],
  );

  Widget _workoutBoardView() => Wrap(
    key: const ValueKey('workout-board-view'),
    spacing: 10,
    runSpacing: 10,
    children: [
      for (var index = 0; index < _days.length; index++)
        SizedBox(width: 290, child: _boardDayCard(index)),
      if (_days.isEmpty) _workoutSchedulePanel(0),
    ],
  );

  Widget _weeklyDayCard(int weekday) {
    final day = _days.where((item) => item.weekday == weekday).firstOrNull;
    final colors = Theme.of(context).colorScheme;
    return DragTarget<TrainingExercise>(
      onAcceptWithDetails: day == null || day.isRestDay
          ? null
          : (details) =>
                _appendCatalogExercise(details.data, _days.indexOf(day)),
      builder: (context, candidates, _) => SizedBox(
        width: 180,
        child: Card(
          color: candidates.isNotEmpty
              ? colors.primaryContainer
              : colors.surface,
          child: InkWell(
            onTap: () {
              if (day == null) {
                _addDayAtWeekday(weekday);
              } else {
                setState(() {
                  _selectedWorkoutDayIndex = _days.indexOf(day);
                  _workoutViewMode = 'focus';
                });
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _weekday(weekday),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    day == null
                        ? t('workoutDayUnconfigured')
                        : day.isRestDay
                        ? t('programRestDay')
                        : '${TopGymDisplayFormat.number(day.exercises.length)} ${t('programExercises')}',
                  ),
                  if (day == null)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: IconButton(
                        tooltip: t('programAddDay'),
                        onPressed: () => _addDayAtWeekday(weekday),
                        icon: const Icon(Icons.add_rounded),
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

  Widget _boardDayCard(int index) {
    final day = _days[index];
    return DragTarget<TrainingExercise>(
      onAcceptWithDetails: day.isRestDay
          ? null
          : (details) => _appendCatalogExercise(details.data, index),
      builder: (context, candidates, _) => Card(
        color: candidates.isEmpty
            ? null
            : Theme.of(context).colorScheme.primaryContainer,
        child: InkWell(
          onTap: () => setState(() {
            _selectedWorkoutDayIndex = index;
            _workoutViewMode = 'focus';
          }),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(day.title, style: Theme.of(context).textTheme.titleSmall),
                Text(
                  day.isRestDay
                      ? t('programRestDay')
                      : '${TopGymDisplayFormat.number(day.exercises.length)} ${t('programExercises')}',
                ),
                for (final exercise in day.exercises.take(4))
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.fitness_center_rounded, size: 17),
                    title: Text(
                      L10n.of(context).isEnglish
                          ? exercise.nameEn ?? exercise.nameAr
                          : exercise.nameAr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${exercise.prescribedSetCount} × ${exercise.reps ?? '—'}',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _workoutSchedulePanel(
    int selectedIndex, {
    bool expanded = false,
  }) => ProgramPanel(
    key: const ValueKey('workout-schedule-panel'),
    title: t('programWeeklySchedule'),
    expandChild: expanded,
    trailing: Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Tooltip(
          message: t('programAddDay'),
          child: _guideStageTarget(
            2,
            FilledButton.icon(
              key: const ValueKey('workout-add-training-day'),
              onPressed: _days.length >= 7 ? null : () => _addDay(),
              icon: const Icon(Icons.add_rounded),
              label: Text(t('programAddDay')),
            ),
          ),
        ),
        OutlinedButton.icon(
          key: const ValueKey('workout-add-rest-day'),
          onPressed: _days.length >= 7 ? null : () => _addDay(isRestDay: true),
          icon: const Icon(Icons.hotel_rounded, size: 18),
          label: Text(t('programAddRestDay')),
        ),
        IconButton(
          tooltip: t('programCopySelectedDay'),
          onPressed: _days.isEmpty || _days.length >= 7
              ? null
              : () => _copyDayAt(selectedIndex),
          icon: const Icon(Icons.copy_all_outlined),
        ),
      ],
    ),
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_days.isEmpty)
            Container(
              key: const ValueKey('workout-schedule-empty'),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  Text(t('programScheduleEmptyHint')),
                  FilledButton.icon(
                    onPressed: () => _addDay(),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(t('programAddDay')),
                  ),
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 620;
                final medium = constraints.maxWidth < 880;
                return Container(
                  key: const ValueKey('workout-weekly-schedule-table'),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      _workoutScheduleHeader(compact: compact, medium: medium),
                      ReorderableListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _days.length,
                        onReorderItem: (oldIndex, newIndex) {
                          _pushWorkoutUndo();
                          setState(() {
                            var selected = _selectedWorkoutDayIndex;
                            if (selected == oldIndex) {
                              selected = newIndex;
                            } else if (oldIndex < selected &&
                                selected <= newIndex) {
                              selected--;
                            } else if (newIndex <= selected &&
                                selected < oldIndex) {
                              selected++;
                            }
                            final item = _days.removeAt(oldIndex);
                            _days.insert(newIndex, item);
                            for (var index = 0; index < _days.length; index++) {
                              final day = _days[index];
                              _days[index] = day.copyWith(
                                weekday: index + 1,
                                title: day.title == _weekday(day.weekday)
                                    ? _weekday(index + 1)
                                    : day.title,
                              );
                            }
                            _selectedWorkoutDayIndex = selected
                                .clamp(0, _days.length - 1)
                                .toInt();
                            _markDirty();
                          });
                        },
                        itemBuilder: (context, index) =>
                            DragTarget<TrainingExercise>(
                              key: ValueKey(
                                'workout-day-drop-target-${_days[index].dayId}',
                              ),
                              onAcceptWithDetails: _days[index].isRestDay
                                  ? null
                                  : (details) => _appendCatalogExercise(
                                      details.data,
                                      index,
                                    ),
                              builder: (context, candidates, _) =>
                                  _workoutScheduleRow(
                                    _days[index],
                                    index,
                                    selected: index == selectedIndex,
                                    compact: compact,
                                    medium: medium,
                                    highlighted: candidates.isNotEmpty,
                                  ),
                            ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    ),
  );

  Widget _selectedWorkoutDayPanel(int selectedIndex, {bool expanded = false}) {
    final day = _days[selectedIndex];
    final sets = day.exercises.fold<int>(
      0,
      (sum, exercise) => sum + exercise.prescribedSetCount,
    );
    return ProgramPanel(
      key: const ValueKey('workout-selected-day-panel'),
      title: '${t('programDayName')}: ${day.title}',
      trailing: Wrap(
        spacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Chip(
            avatar: Icon(
              day.isRestDay
                  ? Icons.hotel_rounded
                  : Icons.fitness_center_rounded,
              size: 16,
            ),
            label: Text(
              day.isRestDay ? t('programRestDay') : t('programTrainingDay'),
            ),
          ),
          IconButton(
            key: ValueKey('workout-save-day-template-${day.dayId}'),
            tooltip: t('programSaveTemplate'),
            onPressed: () => _saveWorkoutTemplate(days: [day], singleDay: true),
            icon: const Icon(Icons.bookmark_add_outlined),
          ),
          PopupMenuButton<String>(
            tooltip: t('programDayActions'),
            onSelected: (value) {
              if (value == 'copy') _copyDayAt(selectedIndex);
              if (value == 'clear') _clearDayContents(selectedIndex);
              if (value == 'rest') _toggleRestDay(selectedIndex);
              if (value == 'delete') _removeDayAt(selectedIndex);
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'copy', child: Text(t('programCopyDay'))),
              PopupMenuItem(value: 'clear', child: Text(t('workoutClearDay'))),
              PopupMenuItem(
                value: 'rest',
                child: Text(
                  day.isRestDay ? t('programTrainingDay') : t('programRestDay'),
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Text(t('programDeleteDay')),
              ),
            ],
          ),
        ],
      ),
      expandChild: expanded,
      child: SingleChildScrollView(
        key: const ValueKey('workout-selected-day-scroll'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _selectedDayIndicators(day, sets),
            const SizedBox(height: 12),
            _dayEditor(day, selectedIndex),
          ],
        ),
      ),
    );
  }

  void _clearDayContents(int index) {
    if (index < 0 || index >= _days.length) return;
    final day = _days[index];
    _updateDay(
      index,
      day.copyWith(
        muscleIds: const [],
        warmupMinutes: 0,
        cardioMinutes: 0,
        exercises: const [],
        notes: '',
      ),
    );
  }

  Widget _workoutScheduleSummary() {
    final trainingDays = _days.where((day) => !day.isRestDay).length;
    final restDays = _days.where((day) => day.isRestDay).length;
    final plannedDays = int.tryParse(_daysPerWeek.text) ?? trainingDays;
    final exerciseCount = _days.fold<int>(
      0,
      (sum, day) => sum + day.exercises.length,
    );
    final setCount = _days
        .expand((day) => day.exercises)
        .fold<int>(0, (sum, exercise) => sum + exercise.prescribedSetCount);
    final colors = Theme.of(context).colorScheme;
    const gap = 8.0;
    const width = 150.0;
    return SingleChildScrollView(
      key: const ValueKey('workout-summary-horizontal-scroll'),
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: width * 7 + gap * 6,
        child: Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            _workoutMetricCard(
              key: const ValueKey('workout-summary-training-days'),
              width: width,
              icon: Icons.fitness_center_rounded,
              label: t('programTrainingDay'),
              value:
                  '${TopGymDisplayFormat.number(trainingDays)} / ${TopGymDisplayFormat.number(7)}',
              color: colors.primary,
              progress: trainingDays / 7,
            ),
            _workoutMetricCard(
              key: const ValueKey('workout-summary-planned-days'),
              width: width,
              icon: Icons.event_repeat_rounded,
              label: t('workoutPlannedDays'),
              value: TopGymDisplayFormat.number(plannedDays),
              color: colors.secondary,
            ),
            _workoutMetricCard(
              key: const ValueKey('workout-summary-rest-days'),
              width: width,
              icon: Icons.hotel_rounded,
              label: t('programRestDay'),
              value: TopGymDisplayFormat.number(restDays),
              color: colors.tertiary,
            ),
            _workoutMetricCard(
              key: const ValueKey('workout-summary-unconfigured-days'),
              width: width,
              icon: Icons.pending_actions_rounded,
              label: t('workoutUnconfiguredDays'),
              value: TopGymDisplayFormat.number(7 - _days.length),
              color: colors.tertiary,
            ),
            _workoutMetricCard(
              key: const ValueKey('workout-summary-exercises'),
              width: width,
              icon: Icons.list_alt_rounded,
              label: t('programExerciseCount'),
              value: TopGymDisplayFormat.number(exerciseCount),
              color: colors.secondary,
            ),
            _workoutMetricCard(
              key: const ValueKey('workout-summary-sets'),
              width: width,
              icon: Icons.checklist_rounded,
              label: t('programSetCount'),
              value: TopGymDisplayFormat.number(setCount),
              color: colors.primary,
            ),
            _workoutMetricCard(
              key: const ValueKey('workout-summary-preparation'),
              width: width,
              icon: Icons.timer_outlined,
              label:
                  '${t('programWarmupMinutes')} / ${t('programCardioMinutes')}',
              value:
                  '${TopGymDisplayFormat.number(_days.fold<int>(0, (sum, day) => sum + day.warmupMinutes))} / ${TopGymDisplayFormat.number(_days.fold<int>(0, (sum, day) => sum + day.cardioMinutes))}',
              color: colors.secondary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _selectedDayIndicators(WorkoutDayPlan day, int sets) {
    final colors = Theme.of(context).colorScheme;
    final muscles = _dayMuscleCount(day);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 500 ? 2 : 4;
        const gap = 8.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            _workoutMetricCard(
              width: width,
              icon: Icons.accessibility_new_rounded,
              label: t('programTargetMuscles'),
              value: TopGymDisplayFormat.number(muscles),
              color: colors.tertiary,
            ),
            _workoutMetricCard(
              width: width,
              icon: Icons.list_alt_rounded,
              label: t('programExerciseCount'),
              value: TopGymDisplayFormat.number(day.exercises.length),
              color: colors.secondary,
            ),
            _workoutMetricCard(
              width: width,
              icon: Icons.checklist_rounded,
              label: t('programSetCount'),
              value: TopGymDisplayFormat.number(sets),
              color: colors.primary,
            ),
            _workoutMetricCard(
              width: width,
              icon: Icons.timer_outlined,
              label:
                  '${t('programWarmupMinutes')} / ${t('programCardioMinutes')}',
              value:
                  '${TopGymDisplayFormat.number(day.warmupMinutes)} / ${TopGymDisplayFormat.number(day.cardioMinutes)}',
              color: colors.tertiary,
            ),
          ],
        );
      },
    );
  }

  Widget _workoutMetricCard({
    Key? key,
    required double width,
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    double? progress,
  }) => Container(
    key: key,
    width: width,
    constraints: const BoxConstraints(minHeight: 64),
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border.all(color: color.withValues(alpha: .3)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: .08),
                  border: Border.all(color: color.withValues(alpha: .2)),
                ),
              ),
              if (progress != null)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  builder: (context, animated, _) => SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: animated,
                      strokeWidth: 3,
                      color: color,
                      backgroundColor: color.withValues(alpha: .14),
                    ),
                  ),
                ),
              Center(child: _workoutMetricValue(value, color)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Icon(icon, size: 15, color: color),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _workoutMetricValue(String value, Color color) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      value,
      maxLines: 1,
      textDirection: TextDirection.ltr,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: color,
        fontWeight: FontWeight.w900,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );

  Widget _scheduleNotice(IconData icon, String message, Color color) =>
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .1),
          border: Border.all(color: color.withValues(alpha: .35)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
      );

  Widget _workoutScheduleHeader({required bool compact, required bool medium}) {
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w800,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    Widget heading(String key, {int flex = 1}) => Expanded(
      flex: flex,
      child: Center(
        child: Text(
          t(key),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    );
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 8,
        vertical: 11,
      ),
      child: Row(
        children: [
          const SizedBox(width: 36),
          if (compact) ...[
            heading('programDayName', flex: 5),
            heading('programTrainingDay', flex: 2),
          ] else if (medium) ...[
            heading('programDayName', flex: 4),
            heading('programExercises', flex: 3),
            heading('programTrainingDay', flex: 2),
          ] else ...[
            heading('programDayName', flex: 4),
            heading('programTrainingDay', flex: 2),
            heading('programTargetMuscles', flex: 2),
            heading('programExercises', flex: 2),
            heading('programSetCount', flex: 2),
          ],
          const SizedBox(width: 44),
        ],
      ),
    );
  }

  Widget _workoutScheduleRow(
    WorkoutDayPlan day,
    int index, {
    required bool selected,
    required bool compact,
    required bool medium,
    bool highlighted = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    final sets = day.exercises.fold<int>(
      0,
      (sum, exercise) => sum + exercise.prescribedSetCount,
    );
    final summary =
        '${TopGymDisplayFormat.number(day.exercises.length)} ${t('programExercises')}  \u2022  '
        '${TopGymDisplayFormat.number(sets)} ${t('programSetCount')}';
    Widget cell(String text, {int flex = 1}) => Expanded(
      flex: flex,
      child: Center(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
    return Container(
      key: ValueKey('workout-day-row-${day.weekday}-$index'),
      decoration: BoxDecoration(
        color: highlighted
            ? colors.primaryContainer
            : selected
            ? colors.primaryContainer.withValues(alpha: .34)
            : null,
        border: Border(
          bottom: BorderSide(
            color: colors.outlineVariant.withValues(alpha: .6),
          ),
        ),
      ),
      child: InkWell(
        onTap: () => setState(() => _selectedWorkoutDayIndex = index),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 8,
            vertical: 4,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 36,
                child: ReorderableDragStartListener(
                  index: index,
                  child: Icon(
                    Icons.drag_indicator_rounded,
                    color: colors.onSurfaceVariant,
                    size: 20,
                  ),
                ),
              ),
              if (compact) ...[
                Expanded(
                  flex: 5,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          day.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          day.isRestDay ? t('programRestDay') : summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
                cell(
                  day.isRestDay ? t('programRestDay') : t('programTrainingDay'),
                  flex: 2,
                ),
              ] else if (medium) ...[
                cell(day.title, flex: 4),
                cell(day.isRestDay ? t('programRestDay') : summary, flex: 3),
                cell(
                  day.isRestDay ? t('programRestDay') : t('programTrainingDay'),
                  flex: 2,
                ),
              ] else ...[
                cell(day.title, flex: 4),
                cell(
                  day.isRestDay ? t('programRestDay') : t('programTrainingDay'),
                  flex: 2,
                ),
                cell(
                  day.isRestDay ? '\u2014' : '${_dayMuscleCount(day)}',
                  flex: 2,
                ),
                cell(
                  day.isRestDay
                      ? '\u2014'
                      : TopGymDisplayFormat.number(day.exercises.length),
                  flex: 2,
                ),
                cell(
                  day.isRestDay ? '\u2014' : TopGymDisplayFormat.number(sets),
                  flex: 2,
                ),
              ],
              SizedBox(
                width: 88,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    PopupMenuButton<String>(
                      tooltip: t('programDayActions'),
                      onSelected: (value) {
                        if (value == 'rest') {
                          _toggleRestDay(index);
                        } else if (value == 'copy') {
                          _copyDayAt(index);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'rest',
                          child: Text(
                            day.isRestDay
                                ? t('programTrainingDay')
                                : t('programRestDay'),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'copy',
                          child: Text(t('programCopyDay')),
                        ),
                      ],
                      child: const Icon(Icons.more_horiz_rounded),
                    ),
                    IconButton(
                      key: ValueKey('workout-delete-day-$index'),
                      tooltip: t('programDeleteDay'),
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints.tightFor(
                        width: 40,
                        height: 40,
                      ),
                      padding: EdgeInsets.zero,
                      color: colors.error,
                      onPressed: () => _removeDayAt(index),
                      icon: const Icon(Icons.delete_outline_rounded, size: 19),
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

  int _dayMuscleCount(WorkoutDayPlan day) => {
    ...day.muscleIds,
    for (final exercise in day.exercises)
      if (exercise.primaryMuscle != null) exercise.primaryMuscle!,
  }.length;

  bool get _hasMuscleOverlap {
    final counts = <String, int>{};
    for (final day in _days.where((item) => !item.isRestDay)) {
      for (final muscle in day.muscleIds) {
        counts.update(muscle, (value) => value + 1, ifAbsent: () => 1);
      }
      for (final exercise in day.exercises) {
        final muscle = exercise.primaryMuscle;
        if (muscle != null) {
          counts.update(muscle, (value) => value + 1, ifAbsent: () => 1);
        }
      }
    }
    return counts.values.any((value) => value > 2);
  }

  void _addDay({bool isRestDay = false}) {
    final used = _days.map((day) => day.weekday).toSet();
    final weekday = List<int>.generate(
      7,
      (index) => index + 1,
    ).firstWhere((day) => !used.contains(day), orElse: () => 0);
    if (weekday == 0) {
      setState(() => _error = t('programWeekFull'));
      return;
    }
    _pushWorkoutUndo();
    setState(() {
      _days.add(
        WorkoutDayPlan(
          dayId: _uuid.v4(),
          weekday: weekday,
          title: _weekday(weekday),
          isRestDay: isRestDay,
        ),
      );
      _selectedWorkoutDayIndex = _days.length - 1;
      _markDirty();
    });
  }

  void _addDayAtWeekday(int weekday, {bool isRestDay = false}) {
    if (_days.length >= 7 || _days.any((day) => day.weekday == weekday)) {
      setState(() => _error = t('programWeekFull'));
      return;
    }
    _pushWorkoutUndo();
    setState(() {
      final item = WorkoutDayPlan(
        dayId: _uuid.v4(),
        weekday: weekday,
        title: _weekday(weekday),
        isRestDay: isRestDay,
      );
      _days.add(item);
      _selectedWorkoutDayIndex = _days.length - 1;
      _days.sort((a, b) => a.weekday.compareTo(b.weekday));
      _selectedWorkoutDayIndex = _days.indexOf(item);
      _markDirty();
    });
  }

  Future<void> _toggleRestDay(int index) async {
    if (index < 0 || index >= _days.length) return;
    final day = _days[index];
    if (!day.isRestDay && day.exercises.isNotEmpty) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(t('programConvertRestConfirmTitle')),
          content: Text(t('programConvertRestConfirmBody')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t('programCancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(t('programRestDay')),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
    }
    _updateDay(
      index,
      day.copyWith(
        isRestDay: !day.isRestDay,
        exercises: day.isRestDay ? day.exercises : const [],
      ),
    );
  }

  void _removeDayAt(int index) {
    if (index < 0 || index >= _days.length) return;
    _pushWorkoutUndo();
    setState(() {
      _days.removeAt(index);
      _selectedWorkoutDayIndex = _days.isEmpty
          ? 0
          : math.min(index, _days.length - 1).toInt();
      _markDirty();
    });
  }

  String _weekday(int day) => t(
    [
      '',
      'programMonday',
      'programTuesday',
      'programWednesday',
      'programThursday',
      'programFriday',
      'programSaturday',
      'programSunday',
    ][day],
  );

  Widget _dayEditor(WorkoutDayPlan day, int index) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextFormField(
        key: ValueKey('day-title-$index'),
        initialValue: day.title,
        decoration: InputDecoration(labelText: t('programDayName')),
        onChanged: (value) => _updateDay(index, day.copyWith(title: value)),
      ),
      const SizedBox(height: 8),
      TextFormField(
        key: ValueKey('workout-day-notes-${day.dayId ?? index}'),
        initialValue: day.notes ?? '',
        decoration: InputDecoration(
          labelText: t('workoutDayInstructions'),
          isDense: true,
        ),
        maxLines: 2,
        onChanged: (value) => _updateDay(index, day.copyWith(notes: value)),
      ),
      if (day.isRestDay)
        Container(
          margin: const EdgeInsetsDirectional.only(top: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              const Icon(Icons.hotel_rounded),
              const SizedBox(width: 8),
              Expanded(child: Text(t('programRestDayHint'))),
            ],
          ),
        )
      else ...[
        const SizedBox(height: 12),
        _targetMuscleSelector(day, index),
        _responsiveFields([
          _numberForDay(day, index, warmup: true),
          _numberForDay(day, index, warmup: false),
        ]),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.tonalIcon(
            key: ValueKey('workout-open-library-$index'),
            onPressed: _focusExerciseLibrary,
            icon: const Icon(Icons.add_rounded),
            label: Text(t('workoutOpenExerciseLibrary')),
          ),
        ),
        if (day.exercises.isEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(t('programNoExercises')),
          )
        else
          _guideTarget(
            'program.workout.exercise.order',
            ReorderableListView.builder(
              key: ValueKey('workout-exercise-order-list-$index'),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: day.exercises.length,
              onReorderItem: (oldIndex, newIndex) {
                final items = [...day.exercises];
                final item = items.removeAt(oldIndex);
                items.insert(newIndex, item);
                _updateDay(index, day.copyWith(exercises: items));
              },
              itemBuilder: (context, exerciseIndex) =>
                  _exerciseTile(day, index, exerciseIndex),
            ),
          ),
      ],
    ],
  );

  Widget _targetMuscleSelector(WorkoutDayPlan day, int index) {
    final isEnglish = L10n.of(context).isEnglish;
    final selectedMuscles = _muscles
        .where((muscle) => day.muscleIds.contains(muscle.id))
        .toList();
    final visibleNames = selectedMuscles
        .take(2)
        .map(
          (muscle) => isEnglish && muscle.nameEn != null
              ? muscle.nameEn!
              : muscle.nameAr,
        )
        .toList();
    final hiddenCount = selectedMuscles.length - visibleNames.length;
    final summary = selectedMuscles.isEmpty
        ? t('programNoTargetMuscles')
        : '${visibleNames.join(' • ')}${hiddenCount > 0 ? '  +${TopGymDisplayFormat.number(hiddenCount)}' : ''}';

    return Container(
      key: ValueKey('target-muscles-summary-$index'),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.accessibility_new_rounded,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('programTargetMuscles'),
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: t('programChooseMuscles'),
            child: OutlinedButton.icon(
              key: ValueKey('day-target-muscles-button-$index'),
              onPressed: () => _selectTargetMuscles(day, index),
              icon: const Icon(Icons.tune_rounded, size: 18),
              label: Text(
                '${t('programChooseMuscles')} (${TopGymDisplayFormat.number(day.muscleIds.length)})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _selectTargetMuscles(WorkoutDayPlan day, int index) async {
    final selectedIds = await showDialog<Set<String>>(
      context: context,
      builder: (_) => _MuscleSelectionDialog(
        muscles: _muscles,
        selectedIds: day.muscleIds.toSet(),
        isEnglish: L10n.of(context).isEnglish,
        translate: t,
      ),
    );
    if (selectedIds == null || !mounted) return;
    _updateDay(index, day.copyWith(muscleIds: selectedIds.toList()));
  }

  Widget _numberForDay(
    WorkoutDayPlan day,
    int index, {
    required bool warmup,
  }) => TextFormField(
    initialValue: '${warmup ? day.warmupMinutes : day.cardioMinutes}',
    keyboardType: TextInputType.number,
    decoration: InputDecoration(
      labelText: warmup ? t('programWarmupMinutes') : t('programCardioMinutes'),
    ),
    onChanged: (value) => _updateDay(
      index,
      day.copyWith(
        warmupMinutes: warmup ? int.tryParse(value) ?? 0 : day.warmupMinutes,
        cardioMinutes: warmup ? day.cardioMinutes : int.tryParse(value) ?? 0,
      ),
    ),
  );

  void _updateDay(int index, WorkoutDayPlan day) {
    if (index < 0 || index >= _days.length) return;
    _pushWorkoutUndo();
    setState(() {
      _days[index] = day;
      _markDirty();
    });
  }

  void _copyDayAt(int index) {
    final used = _days.map((day) => day.weekday).toSet();
    final weekday = List<int>.generate(
      7,
      (i) => i + 1,
    ).firstWhere((day) => !used.contains(day), orElse: () => 0);
    if (weekday == 0) {
      setState(() => _error = t('programWeekFull'));
      return;
    }
    _pushWorkoutUndo();
    setState(() {
      final original = _days[index];
      _days.add(
        original.copyWith(
          dayId: _uuid.v4(),
          weekday: weekday,
          title: _weekday(weekday),
          exercises: [
            for (final exercise in original.exercises)
              _cloneWorkoutExercise(exercise),
          ],
        ),
      );
      _selectedWorkoutDayIndex = _days.length - 1;
      _markDirty();
    });
  }

  WorkoutExercisePlan _cloneWorkoutExercise(WorkoutExercisePlan exercise) =>
      exercise.copyWith(
        itemId: _uuid.v4(),
        setDetails: [
          for (final set in exercise.setDetails)
            set.copyWith(setId: _uuid.v4()),
        ],
      );

  Future<void> _appendCatalogExercise(
    TrainingExercise exercise,
    int dayIndex,
  ) async {
    if (dayIndex < 0 || dayIndex >= _days.length || _days[dayIndex].isRestDay) {
      return;
    }
    try {
      final (start, end) = await _exerciseMedia(exercise);
      final isEnglish = L10n.of(context).isEnglish;
      final primary = _muscles
          .where((item) => item.id == exercise.targetMuscleId)
          .firstOrNull;
      final secondary = _decodeList(exercise.secondaryMusclesJson);
      final selected = WorkoutExercisePlan(
        itemId: _uuid.v4(),
        exerciseId: exercise.id,
        nameAr: exercise.nameAr,
        nameEn: exercise.nameEn,
        primaryMuscle: primary == null
            ? null
            : (isEnglish ? primary.nameEn ?? primary.nameAr : primary.nameAr),
        secondaryMuscles: secondary,
        startImagePath: start,
        endImagePath: end,
        equipment: exercise.equipment,
        instructions: _decodeText(
          exercise.instructionsArJson,
          exercise.instructionsEnJson,
        ),
        warnings: _decodeText(
          exercise.commonMistakesArJson,
          exercise.commonMistakesEnJson,
        ),
        sets:
            int.tryParse(exercise.setsRange?.split('-').first.trim() ?? '') ??
            3,
        reps: exercise.repsRange ?? '8-12',
        restSeconds: exercise.restSeconds ?? 90,
        tempo: exercise.tempo,
      );
      if (!mounted) return;
      final day = _days[dayIndex];
      _recentExerciseIds.remove(exercise.id);
      _recentExerciseIds.insert(0, exercise.id);
      if (_recentExerciseIds.length > 12) _recentExerciseIds.removeLast();
      final replace = _replaceExercisePosition;
      if (replace != null &&
          replace.dayIndex == dayIndex &&
          replace.exerciseIndex < day.exercises.length) {
        final old = day.exercises[replace.exerciseIndex];
        final replacement = selected.copyWith(
          itemId: old.itemId ?? _uuid.v4(),
          sets: old.sets,
          clearSets: old.sets == null,
          reps: old.reps,
          weightKg: old.weightKg,
          clearWeightKg: old.weightKg == null,
          restSeconds: old.restSeconds,
          clearRestSeconds: old.restSeconds == null,
          tempo: old.tempo,
          durationSeconds: old.durationSeconds,
          clearDurationSeconds: old.durationSeconds == null,
          notes: old.notes,
          setDetails: old.setDetails,
        );
        final items = [...day.exercises];
        items[replace.exerciseIndex] = replacement;
        _replaceExercisePosition = null;
        _updateDay(dayIndex, day.copyWith(exercises: items));
      } else {
        _replaceExercisePosition = null;
        _updateDay(
          dayIndex,
          day.copyWith(exercises: [...day.exercises, selected]),
        );
      }
      AssistantWorkflowRuntime.session.completeEvent(
        'workout.plan.create.exercise.added',
      );
    } on Object catch (error) {
      if (mounted) setState(() => _error = L10n.of(context).error(error));
    }
  }

  List<String> _decodeList(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      return decoded is List
          ? decoded.map((value) => '$value').toList()
          : const [];
    } on Object {
      return [raw];
    }
  }

  String? _decodeText(String? ar, String? en) {
    final raw = L10n.of(context).isEnglish ? en ?? ar : ar ?? en;
    if (raw == null) return null;
    return _decodeList(raw).join('\n');
  }

  Widget _exerciseTile(WorkoutDayPlan day, int dayIndex, int exerciseIndex) {
    final exercise = day.exercises[exerciseIndex];
    final itemKey = ValueKey(
      'workout-exercise-${exercise.itemId ?? exerciseIndex}',
    );
    final card = Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ExpansionTile(
        leading: ReorderableDragStartListener(
          index: exerciseIndex,
          child: const Icon(Icons.drag_indicator_rounded),
        ),
        title: Text(
          L10n.of(context).isEnglish
              ? exercise.nameEn ?? exercise.nameAr
              : exercise.nameAr,
        ),
        subtitle: Text(
          '${exercise.primaryMuscle ?? ''}${exercise.equipment == null ? '' : ' • ${exercise.equipment}'}',
        ),
        trailing: PopupMenuButton<String>(
          tooltip: t('programExerciseActions'),
          onSelected: (value) async {
            if (value == 'remove') {
              final copy = [...day.exercises]..removeAt(exerciseIndex);
              _updateDay(dayIndex, day.copyWith(exercises: copy));
            } else if (value == 'duplicate') {
              final copy = [...day.exercises];
              copy.insert(exerciseIndex + 1, _cloneWorkoutExercise(exercise));
              _updateDay(dayIndex, day.copyWith(exercises: copy));
            } else if (value.startsWith('move:')) {
              final targetIndex = int.tryParse(value.substring(5));
              if (targetIndex != null) {
                _moveExerciseToDay(dayIndex, exerciseIndex, targetIndex);
              }
            } else if (value == 'replace') {
              _requestReplaceExercise(dayIndex, exerciseIndex);
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'duplicate',
              child: Text(t('programDuplicateExercise')),
            ),
            for (var target = 0; target < _days.length; target++)
              if (target != dayIndex && !_days[target].isRestDay)
                PopupMenuItem(
                  value: 'move:$target',
                  child: Text('${t('programMoveTo')} ${_days[target].title}'),
                ),
            PopupMenuItem(value: 'replace', child: Text(t('programReplace'))),
            PopupMenuItem(value: 'remove', child: Text(t('programRemove'))),
          ],
          child: const Icon(Icons.more_vert_rounded),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TrainingLibraryImage(
                      path: exercise.startImagePath,
                      width: 120,
                      height: 86,
                    ),
                    TrainingLibraryImage(
                      path: exercise.endImagePath,
                      width: 120,
                      height: 86,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _exerciseFields([
                  _exerciseNumber(
                    exerciseIndex,
                    dayIndex,
                    day,
                    exercise,
                    'sets',
                    t('programSets'),
                    exercise.sets?.toString() ?? '',
                    integer: true,
                  ),
                  _exerciseNumber(
                    exerciseIndex,
                    dayIndex,
                    day,
                    exercise,
                    'reps',
                    t('programReps'),
                    exercise.reps ?? '',
                  ),
                  _exerciseNumber(
                    exerciseIndex,
                    dayIndex,
                    day,
                    exercise,
                    'weight',
                    t('programTargetWeight'),
                    exercise.weightKg?.toString() ?? '',
                  ),
                  _exerciseNumber(
                    exerciseIndex,
                    dayIndex,
                    day,
                    exercise,
                    'rest',
                    t('programRestSeconds'),
                    exercise.restSeconds?.toString() ?? '',
                    integer: true,
                  ),
                  _exerciseNumber(
                    exerciseIndex,
                    dayIndex,
                    day,
                    exercise,
                    'tempo',
                    t('programTempo'),
                    exercise.tempo ?? '',
                  ),
                  _exerciseNumber(
                    exerciseIndex,
                    dayIndex,
                    day,
                    exercise,
                    'duration',
                    t('programDurationSeconds'),
                    exercise.durationSeconds?.toString() ?? '',
                    integer: true,
                  ),
                ]),
                const SizedBox(height: 8),
                if (exercise.setDetails.isEmpty)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      key: ValueKey('workout-advanced-sets-${exercise.itemId}'),
                      onPressed: () => _enableAdvancedSets(
                        dayIndex,
                        exerciseIndex,
                        exercise,
                      ),
                      icon: const Icon(Icons.tune_rounded, size: 18),
                      label: Text(t('workoutAdvancedSets')),
                    ),
                  )
                else
                  _advancedSetEditor(dayIndex, exerciseIndex, exercise),
                const SizedBox(height: 8),
                TextFormField(
                  key: ValueKey('workout-exercise-notes-${exercise.itemId}'),
                  initialValue: exercise.notes ?? '',
                  decoration: InputDecoration(
                    labelText: t('programCoachNotes'),
                    isDense: true,
                  ),
                  maxLines: 2,
                  onChanged: (value) {
                    final items = [...day.exercises];
                    items[exerciseIndex] = exercise.copyWith(notes: value);
                    _updateDay(dayIndex, day.copyWith(exercises: items));
                  },
                ),
                if (exercise.instructions?.isNotEmpty == true)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      '${t('programInstructions')}: ${exercise.instructions}',
                    ),
                  ),
                if (exercise.warnings?.isNotEmpty == true)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      '${t('programWarnings')}: ${exercise.warnings}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.tertiary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    return exerciseIndex == 0
        ? _guideTarget(
            'program.workout.exercise.prescription',
            card,
            key: itemKey,
          )
        : KeyedSubtree(key: itemKey, child: card);
  }

  void _enableAdvancedSets(
    int dayIndex,
    int exerciseIndex,
    WorkoutExercisePlan exercise,
  ) {
    final count = (exercise.sets ?? 3).clamp(1, 20);
    final details = [
      for (var index = 0; index < count; index++)
        WorkoutSetPrescription(
          setId: _uuid.v4(),
          reps: exercise.reps,
          weightKg: exercise.weightKg,
          restSeconds: exercise.restSeconds,
        ),
    ];
    final day = _days[dayIndex];
    final items = [...day.exercises];
    items[exerciseIndex] = exercise.copyWith(
      setDetails: details,
      sets: details.length,
    );
    _updateDay(dayIndex, day.copyWith(exercises: items));
  }

  Widget _advancedSetEditor(
    int dayIndex,
    int exerciseIndex,
    WorkoutExercisePlan exercise,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              t('workoutAdvancedSets'),
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          Tooltip(
            message: t('workoutAddSet'),
            child: IconButton(
              key: ValueKey('workout-add-set-${exercise.itemId}'),
              onPressed: () {
                final values = [
                  ...exercise.setDetails,
                  WorkoutSetPrescription(
                    setId: _uuid.v4(),
                    reps: exercise.reps,
                    weightKg: exercise.weightKg,
                    restSeconds: exercise.restSeconds,
                  ),
                ];
                final day = _days[dayIndex];
                final items = [...day.exercises];
                items[exerciseIndex] = exercise.copyWith(
                  setDetails: values,
                  sets: values.length,
                );
                _updateDay(dayIndex, day.copyWith(exercises: items));
              },
              icon: const Icon(Icons.add_rounded),
            ),
          ),
        ],
      ),
      ReorderableListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: exercise.setDetails.length,
        onReorderItem: (oldIndex, newIndex) {
          final values = [...exercise.setDetails];
          final item = values.removeAt(oldIndex);
          values.insert(newIndex, item);
          final day = _days[dayIndex];
          final items = [...day.exercises];
          items[exerciseIndex] = exercise.copyWith(setDetails: values);
          _updateDay(dayIndex, day.copyWith(exercises: items));
        },
        itemBuilder: (context, setIndex) {
          final set = exercise.setDetails[setIndex];
          return Container(
            key: ValueKey('workout-set-${set.setId}'),
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 32,
                  child: ReorderableDragStartListener(
                    index: setIndex,
                    child: const Icon(Icons.drag_indicator_rounded, size: 18),
                  ),
                ),
                SizedBox(
                  width: 116,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('workout-set-type-${set.setId}'),
                    initialValue: set.type,
                    isDense: true,
                    decoration: InputDecoration(
                      labelText: t('workoutSetType'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 9,
                      ),
                    ),
                    items: [
                      for (final entry in [
                        ('warmup', t('workoutWarmupSet')),
                        ('working', t('workoutWorkingSet')),
                        ('drop', t('workoutDropSet')),
                      ])
                        DropdownMenuItem(
                          value: entry.$1,
                          child: Text(entry.$2),
                        ),
                    ],
                    onChanged: (value) => _updateSetDetail(
                      dayIndex,
                      exerciseIndex,
                      setIndex,
                      set.copyWith(type: value ?? set.type),
                    ),
                  ),
                ),
                _setInput(
                  set,
                  'reps',
                  t('programReps'),
                  set.reps ?? '',
                  92,
                  (value) => set.copyWith(reps: value),
                ),
                _setInput(
                  set,
                  'weight',
                  t('programTargetWeight'),
                  set.weightKg?.toString() ?? '',
                  105,
                  (value) => set.copyWith(
                    weightKg: _number(value),
                    clearWeightKg: value.trim().isEmpty,
                  ),
                ),
                _setInput(
                  set,
                  'rest',
                  t('programRestSeconds'),
                  set.restSeconds?.toString() ?? '',
                  95,
                  (value) => set.copyWith(
                    restSeconds: int.tryParse(value),
                    clearRestSeconds: value.trim().isEmpty,
                  ),
                ),
                _setInput(
                  set,
                  'rpe',
                  'RPE',
                  set.rpe?.toString() ?? '',
                  72,
                  (value) => set.copyWith(
                    rpe: _number(value),
                    clearRpe: value.trim().isEmpty,
                  ),
                ),
                _setInput(
                  set,
                  'rir',
                  'RIR',
                  set.rir?.toString() ?? '',
                  72,
                  (value) => set.copyWith(
                    rir: _number(value),
                    clearRir: value.trim().isEmpty,
                  ),
                ),
                IconButton(
                  key: ValueKey('workout-remove-set-${set.setId}'),
                  tooltip: t('programRemove'),
                  onPressed: exercise.setDetails.length <= 1
                      ? null
                      : () {
                          final values = [...exercise.setDetails]
                            ..removeAt(setIndex);
                          final day = _days[dayIndex];
                          final items = [...day.exercises];
                          items[exerciseIndex] = exercise.copyWith(
                            setDetails: values,
                            sets: values.length,
                          );
                          _updateDay(dayIndex, day.copyWith(exercises: items));
                        },
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
          );
        },
      ),
    ],
  );

  Widget _setInput(
    WorkoutSetPrescription set,
    String field,
    String label,
    String initial,
    double width,
    WorkoutSetPrescription Function(String value) update,
  ) => SizedBox(
    width: width,
    child: TextFormField(
      key: ValueKey('workout-set-$field-${set.setId}'),
      initialValue: initial,
      keyboardType: TextInputType.numberWithOptions(
        decimal: field == 'weight' || field == 'rpe' || field == 'rir',
      ),
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      ),
      onChanged: (value) => _updateSetDetailById(set.setId, update(value)),
    ),
  );

  void _updateSetDetailById(String setId, WorkoutSetPrescription update) {
    for (var dayIndex = 0; dayIndex < _days.length; dayIndex++) {
      final day = _days[dayIndex];
      for (
        var exerciseIndex = 0;
        exerciseIndex < day.exercises.length;
        exerciseIndex++
      ) {
        final exercise = day.exercises[exerciseIndex];
        final setIndex = exercise.setDetails.indexWhere(
          (set) => set.setId == setId,
        );
        if (setIndex >= 0) {
          _updateSetDetail(dayIndex, exerciseIndex, setIndex, update);
          return;
        }
      }
    }
  }

  void _updateSetDetail(
    int dayIndex,
    int exerciseIndex,
    int setIndex,
    WorkoutSetPrescription updated,
  ) {
    final day = _days[dayIndex];
    final exercise = day.exercises[exerciseIndex];
    final sets = [...exercise.setDetails];
    sets[setIndex] = updated;
    final exercises = [...day.exercises];
    exercises[exerciseIndex] = exercise.copyWith(
      setDetails: sets,
      sets: sets.length,
    );
    _updateDay(dayIndex, day.copyWith(exercises: exercises));
  }

  void _moveExerciseToDay(int sourceDay, int exerciseIndex, int targetDay) {
    if (sourceDay == targetDay ||
        sourceDay < 0 ||
        targetDay < 0 ||
        sourceDay >= _days.length ||
        targetDay >= _days.length ||
        exerciseIndex < 0 ||
        exerciseIndex >= _days[sourceDay].exercises.length ||
        _days[targetDay].isRestDay) {
      return;
    }
    _pushWorkoutUndo();
    setState(() {
      final exercise = _days[sourceDay].exercises[exerciseIndex];
      final source = [..._days[sourceDay].exercises]..removeAt(exerciseIndex);
      final target = [..._days[targetDay].exercises, exercise];
      _days[sourceDay] = _days[sourceDay].copyWith(exercises: source);
      _days[targetDay] = _days[targetDay].copyWith(exercises: target);
      _markDirty();
    });
  }

  Widget _exerciseNumber(
    int exerciseIndex,
    int dayIndex,
    WorkoutDayPlan day,
    WorkoutExercisePlan exercise,
    String field,
    String label,
    String initial, {
    bool integer = false,
  }) => TextFormField(
    key: ValueKey('ex-$dayIndex-$exerciseIndex-$field'),
    initialValue: initial,
    keyboardType: TextInputType.numberWithOptions(decimal: !integer),
    decoration: InputDecoration(
      labelText: label,
      isDense: true,
      contentPadding: const EdgeInsetsDirectional.fromSTEB(12, 14, 12, 14),
    ),
    onChanged: (value) {
      final num = integer ? int.tryParse(value) : _number(value);
      final updated = switch (field) {
        'sets' => exercise.copyWith(
          sets: num as int?,
          clearSets: value.trim().isEmpty,
        ),
        'reps' => exercise.copyWith(reps: value),
        'weight' => exercise.copyWith(
          weightKg: num as double?,
          clearWeightKg: value.trim().isEmpty,
        ),
        'rest' => exercise.copyWith(
          restSeconds: num as int?,
          clearRestSeconds: value.trim().isEmpty,
        ),
        'tempo' => exercise.copyWith(tempo: value),
        'duration' => exercise.copyWith(
          durationSeconds: num as int?,
          clearDurationSeconds: value.trim().isEmpty,
        ),
        _ => exercise,
      };
      final list = [...day.exercises];
      list[exerciseIndex] = updated;
      _updateDay(dayIndex, day.copyWith(exercises: list));
      final valid =
          value.trim().isNotEmpty &&
          switch (field) {
            'sets' || 'rest' || 'duration' => num is int,
            'weight' => num is double,
            'reps' || 'tempo' => true,
            _ => false,
          };
      if (valid) {
        AssistantWorkflowRuntime.session.completeEvent(
          'workout.plan.create.exercise.prescriptionChanged',
        );
      }
    },
  );

  Widget _exerciseFields(List<Widget> fields) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 560 ? 2 : 1;
      const gap = 10.0;
      final width = columns == 1
          ? constraints.maxWidth
          : (constraints.maxWidth - gap) / 2;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final field in fields) SizedBox(width: width, child: field),
        ],
      );
    },
  );

  Widget _nutritionCalculatorTab() => _nutritionMeasurementsTab();

  Widget _nutritionMeasurementsTab() => ListView(
    key: const ValueKey('nutrition-measurements-scroll'),
    padding: const EdgeInsets.all(16),
    children: [
      LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final profileAndMeasurements = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ProgramPanel(
                padding: const EdgeInsets.all(14),
                title: t('nutritionPersonalDetails'),
                trailing: TextButton.icon(
                  onPressed: _personId == null || _saving
                      ? null
                      : _saveProfileDemographics,
                  icon: const Icon(Icons.person_outline_rounded, size: 18),
                  label: Text(t('programSaveProfile')),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_loadingPerson) const LinearProgressIndicator(),
                    Text(
                      t('nutritionPersonalDetailsHint'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _responsiveFields([
                      _dropdown<BiologicalSex>(
                        label: t('programGender'),
                        value: _sex,
                        items: {
                          BiologicalSex.male: 'programMale',
                          BiologicalSex.female: 'programFemale',
                        },
                        allowNull: true,
                        onChanged: (value) => setState(() {
                          _sex = value;
                          _markDirty();
                        }),
                      ),
                      _field(
                        _age,
                        t('nutritionAge'),
                        keyboardType: TextInputType.number,
                      ),
                      _dateField(
                        t('programBirthDate'),
                        _birthDate,
                        (value) => setState(() {
                          _birthDate = value;
                          _age.text =
                              _ageFromBirthDate(value)?.toString() ?? _age.text;
                          _markDirty();
                        }),
                        optional: true,
                      ),
                    ]),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ProgramPanel(
                padding: const EdgeInsets.all(14),
                title: t('nutritionBodyMeasurements'),
                trailing: TextButton.icon(
                  onPressed: _personId == null || _savingMeasurement
                      ? null
                      : _saveMeasurement,
                  icon: _savingMeasurement
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.monitor_weight_outlined, size: 18),
                  label: Text(t('programAddMeasurement')),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          t('nutritionBodyMeasurementsHint'),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                        if (_latestMeasurementDate != null)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            avatar: const Icon(Icons.history_rounded, size: 16),
                            label: Text(
                              '${t('programCurrentMeasurement')}: ${_dateLabel(_latestMeasurementDate!)}',
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _responsiveFields([
                      _field(
                        _weight,
                        t('programWeight'),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      _field(
                        _height,
                        t('programHeight'),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      _field(
                        _bodyFat,
                        t('programBodyFat'),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      _field(
                        _leanMass,
                        t('programLeanMass'),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Text(
                      t('nutritionMethodSnapshotNotice'),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
          final comparison = ProgramPanel(
            key: const ValueKey('nutrition-equation-comparison-panel'),
            padding: const EdgeInsets.all(14),
            title: t('nutritionCompare'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  t('nutritionCompareHint'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                _guideStageTarget(2, _bmrCards()),
              ],
            ),
          );
          if (!wide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                profileAndMeasurements,
                const SizedBox(height: 10),
                comparison,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: profileAndMeasurements),
              const SizedBox(width: 12),
              Expanded(flex: 6, child: comparison),
            ],
          );
        },
      ),
    ],
  );

  Widget _nutritionTargetsTab() => ListView(
    key: const ValueKey('nutrition-targets-scroll'),
    padding: const EdgeInsets.all(16),
    children: [
      LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final calculationPanel = ProgramPanel(
            key: const ValueKey('nutrition-tdee-panel'),
            padding: const EdgeInsets.all(14),
            title: t('nutritionTdee'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.calculate_outlined, size: 16),
                      label: Text(
                        '${t('nutritionMethod')}: ${_selectedMethod == null ? t('nutritionSelectMethod') : t(_methodLabel(_selectedMethod!))}',
                      ),
                    ),
                    Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(Icons.flag_outlined, size: 16),
                      label: Text(
                        '${t('nutritionGoal')}: ${t(_nutritionGoalLabel(_nutritionGoal))}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _responsiveFields([
                  _dropdown<ActivityLevel>(
                    label: t('nutritionActivity'),
                    value: _activity,
                    items: {
                      ActivityLevel.sedentary: 'nutritionActivitySedentary',
                      ActivityLevel.light: 'nutritionActivityLight',
                      ActivityLevel.moderate: 'nutritionActivityModerate',
                      ActivityLevel.high: 'nutritionActivityHigh',
                      ActivityLevel.veryHigh: 'nutritionActivityVeryHigh',
                    },
                    onChanged: (value) => setState(() {
                      _activity = value!;
                      _activityFactor.text = NutritionCalculator
                          .activityFactors[value]!
                          .toString();
                      _markDirty();
                    }),
                  ),
                  _field(
                    _activityFactor,
                    t('nutritionActivityFactorCustom'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  _field(
                    _adjustment,
                    t('nutritionAdjustment'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    readOnly: _nutritionGoal == NutritionGoal.maintenance,
                  ),
                ]),
                if (_nutritionGoal != NutritionGoal.maintenance)
                  Row(
                    children: [
                      Expanded(
                        child: Slider(
                          key: const ValueKey('nutrition-adjustment-slider'),
                          min: -1000,
                          max: 1000,
                          divisions: 80,
                          value: (_number(_adjustment.text) ?? 0)
                              .clamp(-1000, 1000)
                              .toDouble(),
                          onChanged: (value) {
                            _adjustment.text = value.round().toString();
                            _markDirty();
                            setState(() {});
                          },
                        ),
                      ),
                      Text(
                        '${TopGymDisplayFormat.number(_number(_adjustment.text)?.round() ?? 0)} kcal',
                      ),
                    ],
                  ),
                const SizedBox(height: 10),
                _nutritionCalculationSummary(),
                if ((_number(_adjustment.text) ?? 0).abs() > 1000)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        t('nutritionExtremeAdjustment'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.tertiary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
          final macroPanel = ProgramPanel(
            key: const ValueKey('nutrition-macros-panel'),
            padding: const EdgeInsets.all(14),
            title: t('nutritionMacros'),
            child: _guideStageTarget(3, _macroEditor()),
          );
          if (!wide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                calculationPanel,
                const SizedBox(height: 10),
                macroPanel,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: calculationPanel),
              const SizedBox(width: 12),
              Expanded(flex: 6, child: macroPanel),
            ],
          );
        },
      ),
    ],
  );

  Widget _bmrCards() {
    final results = NutritionCalculator.compare(_nutritionInputs);
    final labels = <BmrMethod, String>{
      BmrMethod.mifflinStJeor: 'nutritionMifflin',
      BmrMethod.revisedHarrisBenedict: 'nutritionHarris',
      BmrMethod.katchMcArdle: 'nutritionKatch',
      BmrMethod.cunningham: 'nutritionCunningham',
    };
    if (results.isEmpty) return Text(t('programNoMeasurements'));
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth >= 420
            ? (constraints.maxWidth - 12) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final result in results)
              SizedBox(
                width: width,
                child: Container(
                  key: ValueKey('nutrition-equation-${result.method.name}'),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _selectedMethod == result.method
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.outlineVariant,
                      width: _selectedMethod == result.method ? 1.5 : 1,
                    ),
                    color: _selectedMethod == result.method
                        ? Theme.of(
                            context,
                          ).colorScheme.primaryContainer.withValues(alpha: .3)
                        : Theme.of(context).colorScheme.surface,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InkWell(
                        onTap: result.isAvailable
                            ? () => setState(() {
                                _selectedMethod = result.method;
                                _markDirty();
                              })
                            : null,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            12,
                            10,
                            12,
                            8,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                result.isAvailable
                                    ? Icons.local_fire_department_outlined
                                    : Icons.lock_outline_rounded,
                                color: result.isAvailable
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t(labels[result.method]!),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      t(
                                        result.method == BmrMethod.cunningham
                                            ? 'nutritionRmr'
                                            : 'nutritionBmr',
                                      ),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: Theme.of(
                                              context,
                                            ).colorScheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                result.isAvailable
                                    ? _selectedMethod == result.method
                                          ? Icons.radio_button_checked_rounded
                                          : Icons.radio_button_unchecked_rounded
                                    : Icons.remove_circle_outline_rounded,
                                color:
                                    result.isAvailable &&
                                        _selectedMethod == result.method
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          12,
                          0,
                          12,
                          8,
                        ),
                        child: result.isAvailable
                            ? Directionality(
                                textDirection: TextDirection.ltr,
                                child: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.end,
                                  spacing: 6,
                                  children: [
                                    Text(
                                      TopGymDisplayFormat.number(
                                        result.kcalPerDay!.round(),
                                        isolate: false,
                                      ),
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 3),
                                      child: Text(
                                        'kcal/day',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              color: Theme.of(
                                                context,
                                              ).colorScheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : Text(
                                '${t('nutritionRequires')}: ${_equationMissingInputs(result.method)}',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                      ),
                      const Divider(height: 1),
                      Material(
                        color: _selectedMethod == result.method
                            ? Theme.of(context).colorScheme.primaryContainer
                                  .withValues(alpha: .3)
                            : Theme.of(context).colorScheme.surface,
                        child: ExpansionTile(
                          key: ValueKey(
                            'nutrition-equation-details-${result.method.name}',
                          ),
                          tilePadding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 12,
                          ),
                          childrenPadding: const EdgeInsetsDirectional.fromSTEB(
                            12,
                            0,
                            12,
                            12,
                          ),
                          visualDensity: VisualDensity.compact,
                          title: Text(
                            t('nutritionEquationDetails'),
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          children: [
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                t('nutritionEquationFormula'),
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  _equationFormulaText(result),
                                  textAlign: TextAlign.left,
                                  softWrap: true,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (result.isAvailable)
                              _equationSubstitutionText(result)
                            else
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  '${t('nutritionRequires')}: ${_equationMissingInputs(result.method)}',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                ),
                              ),
                            if (result.method == BmrMethod.cunningham) ...[
                              const SizedBox(height: 4),
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  t('nutritionRmr'),
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  String _equationFormulaText(BmrCalculation result) {
    if (result.method == BmrMethod.mifflinStJeor && _sex == null) {
      return '10 \u00d7 weight + 6.25 \u00d7 height \u2212 5 \u00d7 age + 5 (male) / \u2212 161 (female)';
    }
    if (result.method == BmrMethod.revisedHarrisBenedict && _sex == null) {
      return '88.362 + 13.397 \u00d7 weight + 4.799 \u00d7 height \u2212 5.677 \u00d7 age (male) / 447.593 + 9.247 \u00d7 weight + 3.098 \u00d7 height \u2212 4.330 \u00d7 age (female)';
    }
    return result.formula;
  }

  String _methodLabel(BmrMethod method) => switch (method) {
    BmrMethod.mifflinStJeor => 'nutritionMifflin',
    BmrMethod.revisedHarrisBenedict => 'nutritionHarris',
    BmrMethod.katchMcArdle => 'nutritionKatch',
    BmrMethod.cunningham => 'nutritionCunningham',
  };

  String _nutritionGoalLabel(NutritionGoal goal) => switch (goal) {
    NutritionGoal.fatLoss => 'nutritionFatLoss',
    NutritionGoal.maintenance => 'nutritionMaintenance',
    NutritionGoal.weightGain => 'nutritionWeightGain',
    NutritionGoal.muscleGain => 'nutritionMuscleGain',
    NutritionGoal.custom => 'nutritionCustomGoal',
  };

  String? _equationSubstitution(BmrCalculation result) {
    final inputs = _nutritionInputs;
    final weight = inputs.weightKg;
    final height = inputs.heightCm;
    final age = inputs.ageYears;
    final lean = inputs.effectiveLeanMassKg;
    final sex = inputs.sex;
    String n(double value) => value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);
    return switch (result.method) {
      BmrMethod.mifflinStJeor =>
        weight == null || height == null || age == null || sex == null
            ? null
            : '10 \u00d7 ${n(weight)} + 6.25 \u00d7 ${n(height)} \u2212 5 \u00d7 $age ${sex == BiologicalSex.male ? '+ 5' : '\u2212 161'}',
      BmrMethod.revisedHarrisBenedict =>
        weight == null || height == null || age == null || sex == null
            ? null
            : sex == BiologicalSex.male
            ? '88.362 + 13.397 \u00d7 ${n(weight)} + 4.799 \u00d7 ${n(height)} \u2212 5.677 \u00d7 $age'
            : '447.593 + 9.247 \u00d7 ${n(weight)} + 3.098 \u00d7 ${n(height)} \u2212 4.330 \u00d7 $age',
      BmrMethod.katchMcArdle =>
        lean == null ? null : '370 + 21.6 \u00d7 ${n(lean)}',
      BmrMethod.cunningham =>
        lean == null ? null : '500 + 22 \u00d7 ${n(lean)}',
    };
  }

  String _equationMissingInputs(BmrMethod method) {
    final inputs = _nutritionInputs;
    if (method == BmrMethod.katchMcArdle || method == BmrMethod.cunningham) {
      return inputs.effectiveLeanMassKg == null
          ? t('nutritionLeanMassRequirement')
          : '';
    }
    final missing = [
      if (inputs.sex == null) t('programGender'),
      if (inputs.ageYears == null) t('nutritionAge'),
      if (inputs.weightKg == null) t('programWeight'),
      if (inputs.heightCm == null) t('programHeight'),
    ];
    return missing.join(L10n.of(context).isEnglish ? ', ' : '، ');
  }

  Widget _equationSubstitutionText(BmrCalculation result) {
    final substitution = _equationSubstitution(result);
    final lean = _nutritionInputs.effectiveLeanMassKg;
    final usesLeanMass =
        result.method == BmrMethod.katchMcArdle ||
        result.method == BmrMethod.cunningham;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t('nutritionValueSubstitution'),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            substitution == null
                ? '\u2014'
                : '$substitution = ${TopGymDisplayFormat.number(result.kcalPerDay!.round(), isolate: false)} kcal/day',
            textAlign: TextAlign.left,
            softWrap: true,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (usesLeanMass && lean != null) ...[
          const SizedBox(height: 4),
          Text(
            t(
              _number(_leanMass.text) == null
                  ? 'nutritionLeanMassDerived'
                  : 'programLeanMass',
            ),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              _number(_leanMass.text) == null &&
                      _number(_weight.text) != null &&
                      _number(_bodyFat.text) != null
                  ? '${_number(_weight.text)} \u00d7 (1 \u2212 ${_number(_bodyFat.text)}%) = ${lean.toStringAsFixed(1)} kg'
                  : '${lean.toStringAsFixed(1)} kg',
              textAlign: TextAlign.left,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _nutritionCalculationSummary() {
    final method = _selectedMethod;
    if (method == null) return Text(t('nutritionSelectMethod'));
    final selected = NutritionCalculator.compare(
      _nutritionInputs,
    ).where((item) => item.method == method && item.isAvailable).firstOrNull;
    if (selected == null) return Text(t('nutritionCalculatorUnavailable'));
    try {
      final factor =
          _number(_activityFactor.text) ??
          NutritionCalculator.activityFactors[_activity]!;
      final tdee = NutritionCalculator.tdee(
        selected.kcalPerDay!,
        _activity,
        activityFactorOverride: factor,
      );
      final delta = _nutritionGoal == NutritionGoal.maintenance
          ? 0.0
          : (_number(_adjustment.text) ?? 0);
      final target = NutritionCalculator.targetCalories(
        tdeeKcal: tdee,
        goal: _nutritionGoal,
        adjustmentKcal: delta,
      );
      final pct = NutritionCalculator.adjustmentPercent(
        tdeeKcal: tdee,
        adjustmentKcal: delta,
      );
      final colors = Theme.of(context).colorScheme;
      return Container(
        key: const ValueKey('nutrition-target-summary'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.primaryContainer.withValues(alpha: .32),
          border: Border.all(color: colors.primary.withValues(alpha: .2)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  Icons.local_fire_department_rounded,
                  color: colors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t('nutritionTargetCalories'),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${TopGymDisplayFormat.number(target.round())} kcal',
                  key: const ValueKey('nutrition-target-calories-value'),
                  textDirection: TextDirection.ltr,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w900,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _compactNutritionValue(
                  t('nutritionBmr'),
                  '${TopGymDisplayFormat.number(selected.kcalPerDay!.round())} kcal',
                ),
                _compactNutritionValue(
                  t('nutritionFactor'),
                  factor.toStringAsFixed(2),
                ),
                _compactNutritionValue(
                  t('nutritionTdee'),
                  '${TopGymDisplayFormat.number(tdee.round())} kcal',
                ),
                _compactNutritionValue(
                  t('nutritionAdjustmentPercent'),
                  '${pct.toStringAsFixed(1)}%',
                ),
              ],
            ),
          ],
        ),
      );
    } on ArgumentError {
      return Text(t('nutritionFactorInvalid'));
    }
  }

  Widget _metric(String label, String value) => SizedBox(
    width: 145,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );

  Widget _compactNutritionValue(String label, String value) => SizedBox(
    width: 150,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );

  Widget _macroEditor() {
    final selected = _selectedMethod == null
        ? null
        : NutritionCalculator.compare(_nutritionInputs)
              .where(
                (item) => item.method == _selectedMethod && item.isAvailable,
              )
              .firstOrNull;
    double? target;
    if (selected != null) {
      try {
        target = NutritionCalculator.targetCalories(
          tdeeKcal: NutritionCalculator.tdee(
            selected.kcalPerDay!,
            _activity,
            activityFactorOverride: _number(_activityFactor.text),
          ),
          goal: _nutritionGoal,
          adjustmentKcal: _nutritionGoal == NutritionGoal.maintenance
              ? 0
              : (_number(_adjustment.text) ?? 0),
        );
      } on ArgumentError {
        target = null;
      }
    }
    final macro = target == null ? null : _calculateMacros(target);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              key: const ValueKey('nutrition-macro-mode-percentages'),
              selected: _macroMode == MacroInputMode.percentages,
              avatar: const Icon(Icons.pie_chart_outline_rounded, size: 18),
              label: Text(t('nutritionMacroModePercent')),
              onSelected: (selected) {
                if (!selected) return;
                setState(() {
                  _macroMode = MacroInputMode.percentages;
                  _markDirty();
                });
              },
            ),
            ChoiceChip(
              key: const ValueKey('nutrition-macro-mode-grams'),
              selected: _macroMode == MacroInputMode.grams,
              avatar: const Icon(Icons.scale_outlined, size: 18),
              label: Text(t('nutritionMacroModeGrams')),
              onSelected: (selected) {
                if (!selected) return;
                setState(() {
                  _macroMode = MacroInputMode.grams;
                  _markDirty();
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          t('nutritionMacroEnergyHint'),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        if (macro != null && target != null) ...[
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final colors = Theme.of(context).colorScheme;
              final chart = _MacroDonutChart(
                proteinCalories: macro.proteinGrams * 4,
                carbsCalories: macro.carbsGrams * 4,
                fatCalories: macro.fatGrams * 9,
                proteinColor: colors.primary,
                carbsColor: colors.secondary,
                fatColor: colors.tertiary,
                reducedMotion: MediaQuery.of(context).disableAnimations,
                semanticsLabel:
                    '${t('nutritionProtein')} ${TopGymDisplayFormat.number(macro.proteinGrams.round())} g, ${t('nutritionCarbs')} ${TopGymDisplayFormat.number(macro.carbsGrams.round())} g, ${t('nutritionFat')} ${TopGymDisplayFormat.number(macro.fatGrams.round())} g',
              );
              final explanation = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t('nutritionTargetCalories'),
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  Text(
                    '${TopGymDisplayFormat.number(target!.round())} kcal/day',
                    textDirection: TextDirection.ltr,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _macroLegend(t('nutritionProtein'), colors.primary),
                      _macroLegend(t('nutritionCarbs'), colors.secondary),
                      _macroLegend(t('nutritionFat'), colors.tertiary),
                    ],
                  ),
                ],
              );
              return constraints.maxWidth >= 500
                  ? Row(
                      children: [
                        chart,
                        const SizedBox(width: 18),
                        Expanded(child: explanation),
                      ],
                    )
                  : Column(
                      children: [
                        chart,
                        const SizedBox(height: 10),
                        explanation,
                      ],
                    );
            },
          ),
        ],
        const SizedBox(height: 10),
        _responsiveFields(
          _macroMode == MacroInputMode.percentages
              ? [
                  _field(
                    _macroPercentProtein,
                    t('nutritionMacroPercentProtein'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  _field(
                    _macroPercentCarbs,
                    t('nutritionMacroPercentCarbs'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  _field(
                    _macroPercentFat,
                    t('nutritionMacroPercentFat'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ]
              : [
                  _field(
                    _macroProtein,
                    t('nutritionMacroGramsProtein'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  _field(
                    _macroCarbs,
                    t('nutritionMacroGramsCarbs'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  _field(
                    _macroFat,
                    t('nutritionMacroGramsFat'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ],
        ),
        if (macro != null) ...[
          const SizedBox(height: 4),
          for (final control in _macroControls())
            _macroSlider(control.$1, control.$2, control.$3, control.$4),
        ],
        const SizedBox(height: 10),
        if (macro == null)
          Text(t('nutritionMacroFieldsRequired'))
        else ...[
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 480 ? 3 : 1;
              const gap = 8.0;
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              final colors = Theme.of(context).colorScheme;
              final values = [
                (
                  'nutritionProtein',
                  macro.proteinGrams,
                  4.0,
                  colors.primary,
                  Icons.egg_alt_outlined,
                ),
                (
                  'nutritionCarbs',
                  macro.carbsGrams,
                  4.0,
                  colors.secondary,
                  Icons.grain_rounded,
                ),
                (
                  'nutritionFat',
                  macro.fatGrams,
                  9.0,
                  colors.tertiary,
                  Icons.water_drop_outlined,
                ),
              ];
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final item in values)
                    Container(
                      width: width,
                      constraints: const BoxConstraints(minHeight: 68),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: item.$4.withValues(alpha: .08),
                        border: Border.all(
                          color: item.$4.withValues(alpha: .2),
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Row(
                        children: [
                          Icon(item.$5, color: item.$4, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  t(item.$1),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                                Text(
                                  '${TopGymDisplayFormat.number(item.$2.round())} g · ${TopGymDisplayFormat.number((item.$2 * item.$3).round())} kcal',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textDirection: TextDirection.ltr,
                                  style: Theme.of(context).textTheme.labelLarge
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Container(
            key: const ValueKey('nutrition-macro-energy-summary'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _compactNutritionValue(
                  t('nutritionMacroActual'),
                  '${TopGymDisplayFormat.number(macro.calculatedCaloriesKcal.round())} kcal',
                ),
                _compactNutritionValue(
                  t('nutritionCaloriesTarget'),
                  '${TopGymDisplayFormat.number(target!.round())} kcal',
                ),
                _compactNutritionValue(
                  t('nutritionMacroDifference'),
                  '${TopGymDisplayFormat.number(macro.calorieDifferenceKcal.round())} kcal',
                ),
              ],
            ),
          ),
          if (_macroMode == MacroInputMode.percentages &&
              !macro.percentagesSumToHundred)
            Text(
              t('nutritionMacroPercentWarning'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (_macroMode == MacroInputMode.grams && !macro.caloriesMatch)
            Text(
              t('nutritionMacroCalorieWarning'),
              style: TextStyle(color: Theme.of(context).colorScheme.tertiary),
            ),
        ],
      ],
    );
  }

  List<(String, TextEditingController, double, Color)> _macroControls() {
    final colors = Theme.of(context).colorScheme;
    if (_macroMode == MacroInputMode.percentages) {
      return [
        (t('nutritionProtein'), _macroPercentProtein, 100, colors.primary),
        (t('nutritionCarbs'), _macroPercentCarbs, 100, colors.secondary),
        (t('nutritionFat'), _macroPercentFat, 100, colors.tertiary),
      ];
    }
    return [
      (t('nutritionProtein'), _macroProtein, 400, colors.primary),
      (t('nutritionCarbs'), _macroCarbs, 700, colors.secondary),
      (t('nutritionFat'), _macroFat, 250, colors.tertiary),
    ];
  }

  Widget _macroLegend(String label, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(label, style: Theme.of(context).textTheme.labelSmall),
    ],
  );

  Widget _macroSlider(
    String label,
    TextEditingController controller,
    double max,
    Color color,
  ) {
    final entered = _number(controller.text) ?? 0;
    final displayed = entered.clamp(0, max).toDouble();
    final suffix = _macroMode == MacroInputMode.percentages ? '%' : ' g';
    return Row(
      children: [
        SizedBox(
          width: 94,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(
              context,
            ).copyWith(activeTrackColor: color, thumbColor: color),
            child: Slider(
              key: ValueKey('nutrition-macro-slider-$label'),
              min: 0,
              max: max,
              value: displayed,
              onChanged: (value) {
                controller.text = value.toStringAsFixed(1);
                _markDirty();
                setState(() {});
              },
            ),
          ),
        ),
        SizedBox(
          width: 56,
          child: Text(
            '${displayed.toStringAsFixed(0)}$suffix',
            textAlign: TextAlign.end,
            textDirection: TextDirection.ltr,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }

  Widget _nutritionMealsTab() {
    final draft = _nutritionDraft(status: 'draft');
    return NutritionMealBuilder(
      key: const ValueKey('nutrition-meals-tab'),
      repository: widget.repository,
      meals: _meals,
      selectedMealIndex: _selectedMealIndex,
      targetCalories: draft?.targetCaloriesKcal,
      targetProtein: draft?.macros.proteinGrams,
      targetCarbs: draft?.macros.carbsGrams,
      targetFat: draft?.macros.fatGrams,
      canViewFoods: widget.permissions.contains(AppPermissionCatalog.foodsView),
      canViewTemplates: widget.permissions.contains(
        ProgramRepository.nutritionView,
      ),
      canSaveTemplates: _canCreate,
      guideRoute: _guideRoute,
      isEnglish: L10n.of(context).isEnglish,
      translate: t,
      onSelectionChanged: (index) => setState(() => _selectedMealIndex = index),
      onChanged: (meals, index) => setState(() {
        _meals = meals;
        _selectedMealIndex = index;
        _markDirty();
      }),
    );
  }

  double? _mealCalories(NutritionMealPlan meal) {
    final values = meal.items.map((item) => item.nutrition.calories).toList();
    if (values.every((value) => value == null)) return null;
    return values.whereType<double>().fold<double>(
      0.0,
      (double sum, double value) => sum + value,
    );
  }

  double? get _totalMealCalories {
    final items = _meals.expand((meal) => meal.items).toList();
    if (items.any((item) => item.nutrition.calories == null)) return null;
    return items.fold<double>(0, (sum, item) => sum + item.nutrition.calories!);
  }

  Widget _nutritionCircleMetric({
    required String id,
    required double width,
    required String label,
    required IconData icon,
    required double? actual,
    required double? target,
    required String unit,
    required Color normalColor,
  }) {
    final colors = Theme.of(context).colorScheme;
    final color = _progressColor(actual, target, normalColor);
    final progress = actual == null || target == null || target <= 0
        ? 0.0
        : (actual / target).clamp(0.0, 1.0);
    final value = TopGymDisplayFormat.number(actual?.round());
    final targetValue = TopGymDisplayFormat.number(target?.round());
    return Semantics(
      key: ValueKey('nutrition-progress-$id'),
      label: '$label: $value / $targetValue $unit',
      child: Container(
        width: width,
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          border: Border.all(color: color.withValues(alpha: .2)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox.square(
              dimension: 44,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 6,
                    color: color,
                    backgroundColor: color.withValues(alpha: .14),
                    semanticsLabel: label,
                    semanticsValue: target == null
                        ? null
                        : '${(progress * 100).round()}%',
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: color,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                        Text(
                          unit,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '$value / $targetValue $unit',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.ltr,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _progressColor(double? actual, double? target, Color normal) {
    if (actual != null && target != null && actual > target) {
      return Theme.of(context).colorScheme.error;
    }
    return normal;
  }

  Widget _workoutPreviewTab() => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      _workoutReviewChecklist(),
      const SizedBox(height: 10),
      ProgramPanel(
        title: t('programPlanDetails'),
        child: Wrap(
          spacing: 18,
          runSpacing: 8,
          children: [
            _metric(t('programPerson'), _personName ?? '?'),
            _metric(
              t('programTitle'),
              _title.text.isEmpty ? '\u2014' : _title.text,
            ),
            _metric(t('programGoal'), t(_goalLabel(_workoutGoal))),
            _metric(t('programLevel'), t(_levelLabel(_workoutLevel))),
            _metric(t('programStartDate'), _dateLabel(_startDate)),
            _metric(
              t('programEndDate'),
              _dateLabel(
                _startDate.add(
                  Duration(days: (_number(_duration.text) ?? 1).round() - 1),
                ),
              ),
            ),
            _metric(t('programDurationDays'), _duration.text),
            _metric(
              t('programDaysPerWeek'),
              TopGymDisplayFormat.number(
                _days.where((day) => !day.isRestDay).length,
              ),
            ),
            _metric(
              t('programExerciseCount'),
              TopGymDisplayFormat.number(
                _days.fold<int>(0, (sum, day) => sum + day.exercises.length),
              ),
            ),
            _metric(
              t('programSetCount'),
              TopGymDisplayFormat.number(
                _days.fold<int>(
                  0,
                  (sum, day) =>
                      sum +
                      day.exercises.fold<int>(
                        0,
                        (sets, exercise) => sets + exercise.prescribedSetCount,
                      ),
                ),
              ),
            ),
          ],
        ),
      ),
      for (final day in _days) ...[
        const SizedBox(height: 10),
        ProgramPanel(
          key: ValueKey('workout-preview-${day.title}'),
          title: day.title,
          trailing: day.isRestDay
              ? Chip(label: Text(t('programRestDay')))
              : Text(
                  '${TopGymDisplayFormat.number(day.exercises.length)}  \u2022  ${TopGymDisplayFormat.number(day.exercises.fold<int>(0, (sum, exercise) => sum + exercise.prescribedSetCount))}',
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
          child: day.isRestDay
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(t('programRestDay')),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _selectedDayIndicators(
                      day,
                      day.exercises.fold<int>(
                        0,
                        (sum, exercise) => sum + exercise.prescribedSetCount,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final exercise in day.exercises)
                      Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              Tooltip(
                                message: t('programPdfStartPosition'),
                                child: TrainingLibraryImage(
                                  path: exercise.startImagePath,
                                  width: 52,
                                  height: 52,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Tooltip(
                                message: t('programPdfEndPosition'),
                                child: TrainingLibraryImage(
                                  path: exercise.endImagePath,
                                  width: 52,
                                  height: 52,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      L10n.of(context).isEnglish
                                          ? exercise.nameEn ?? exercise.nameAr
                                          : exercise.nameAr,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 3,
                                      children: [
                                        if (exercise.sets != null)
                                          Text(
                                            '${t('programSetCount')}: ${exercise.sets}',
                                          ),
                                        if (exercise.reps != null)
                                          Text(
                                            '${t('programReps')}: ${exercise.reps}',
                                          ),
                                        if (exercise.weightKg != null)
                                          Text('${exercise.weightKg} kg'),
                                        if (exercise.restSeconds != null)
                                          Text('${exercise.restSeconds} s'),
                                        if (exercise.tempo?.isNotEmpty == true)
                                          Text(
                                            '${t('programTempo')}: ${exercise.tempo}',
                                          ),
                                        if (exercise.durationSeconds != null)
                                          Text('${exercise.durationSeconds} s'),
                                      ],
                                    ),
                                    if (exercise.primaryMuscle?.isNotEmpty ==
                                            true ||
                                        exercise.equipment?.isNotEmpty == true)
                                      Text(
                                        [
                                          if (exercise
                                                  .primaryMuscle
                                                  ?.isNotEmpty ==
                                              true)
                                            exercise.primaryMuscle!,
                                          if (exercise.equipment?.isNotEmpty ==
                                              true)
                                            exercise.equipment!,
                                        ].join(' \u2022 '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    if (exercise.instructions?.isNotEmpty ==
                                        true)
                                      Text(
                                        exercise.instructions!,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    ],
  );

  Widget _workoutReviewChecklist() {
    final planned = int.tryParse(_daysPerWeek.text) ?? 0;
    final configuredTrainingDays = _days.where((day) => !day.isRestDay).length;
    final emptyTrainingDays = _days
        .where((day) => !day.isRestDay && day.exercises.isEmpty)
        .length;
    final issues = <(String, bool, int)>[
      (t('programPerson'), _personId != null, 0),
      (t('programTitle'), _title.text.trim().isNotEmpty, 1),
      if (_days.isEmpty) (t('programWeeklySchedule'), false, 2),
      if (_days.isNotEmpty && configuredTrainingDays != planned)
        (t('workoutFrequencyMismatch'), false, 2),
      if (emptyTrainingDays > 0)
        (
          '${t('workoutEmptyTrainingDays')}: ${TopGymDisplayFormat.number(emptyTrainingDays)}',
          false,
          2,
        ),
      if (_days.length < 7)
        (
          '${t('workoutUnconfiguredDays')}: ${TopGymDisplayFormat.number(7 - _days.length)}',
          false,
          2,
        ),
    ];
    return ProgramPanel(
      key: const ValueKey('workout-review-checklist'),
      title: t('workoutReviewChecklist'),
      trailing: _guideStageTarget(
        3,
        Text(
          t('workoutWarningsDoNotBlock'),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final issue in issues)
            Container(
              width: 300,
              padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 6, 8),
              decoration: BoxDecoration(
                color: issue.$2
                    ? Theme.of(
                        context,
                      ).colorScheme.tertiaryContainer.withValues(alpha: .35)
                    : Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    issue.$2
                        ? Icons.check_circle_rounded
                        : Icons.info_outline_rounded,
                    color: issue.$2
                        ? Theme.of(context).colorScheme.tertiary
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      issue.$1,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: () => _goToStep(issue.$3),
                    child: Text(t('workoutEditStep')),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _nutritionPreviewTab() {
    final draft = _nutritionDraft(status: 'draft');
    final foods = _meals.expand((meal) => meal.items).toList(growable: false);
    double? total(double? Function(NutritionFoodItemPlan item) value) {
      if (foods.isEmpty) return 0;
      if (foods.any((item) => value(item) == null)) return null;
      return foods.fold<double>(0, (sum, item) => sum + value(item)!);
    }

    final mealCalories = total((item) => item.nutrition.calories);
    final protein = total((item) => item.nutrition.proteinGrams);
    final carbs = total((item) => item.nutrition.carbsGrams);
    final fat = total((item) => item.nutrition.fatGrams);
    final hasFoods = foods.isNotEmpty;
    final colors = Theme.of(context).colorScheme;
    final checklist = <(String, bool)>[
      (t('nutritionChecklistPerson'), _personId != null),
      (t('nutritionChecklistDetails'), _title.text.trim().isNotEmpty),
      (t('nutritionChecklistCalculation'), draft != null),
      (t('nutritionChecklistMeals'), hasFoods),
    ];
    return ListView(
      key: const ValueKey('nutrition-review-center'),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      children: [
        ProgramPanel(
          title: t('nutritionPlanReview'),
          trailing: FilledButton.tonalIcon(
            key: const ValueKey('nutrition-pdf-preview'),
            onPressed:
                widget.permissions.contains(ProgramRepository.nutritionPrint) &&
                    widget.pdfSettings != null
                ? _previewNutritionPdf
                : null,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: Text(t('nutritionPdfPreview')),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 760;
              final summary = Wrap(
                spacing: 18,
                runSpacing: 12,
                children: [
                  _metric(t('programPerson'), _personName ?? '?'),
                  _metric(
                    t('programTitle'),
                    _title.text.trim().isEmpty ? '\u2014' : _title.text.trim(),
                  ),
                  _metric(
                    t('nutritionGoal'),
                    t(_nutritionGoalLabel(_nutritionGoal)),
                  ),
                  _metric(t('programStartDate'), _dateLabel(_startDate)),
                  _metric(
                    t('nutritionPlanEndDate'),
                    _endDate == null
                        ? t('programOptional')
                        : _dateLabel(_endDate!),
                  ),
                ],
              );
              final checks = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _guideStageTarget(
                    5,
                    Text(
                      t('nutritionReviewChecklist'),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final item in checklist)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Icon(
                            item.$2
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 18,
                            color: item.$2
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item.$1,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [summary, const Divider(height: 24), checks],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: summary),
                  const SizedBox(width: 24),
                  Expanded(flex: 4, child: checks),
                ],
              );
            },
          ),
        ),
        if (!hasFoods) ...[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey('nutrition-review-incomplete-warning'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.tertiaryContainer.withValues(alpha: .48),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.tertiary.withValues(alpha: .25)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, color: colors.tertiary),
                const SizedBox(width: 10),
                Expanded(child: Text(t('nutritionIncompleteDraft'))),
              ],
            ),
          ),
        ],
        if (draft != null) ...[
          const SizedBox(height: 10),
          ProgramPanel(
            title: t('nutritionTargetVersusActual'),
            trailing: Text(
              '${TopGymDisplayFormat.number(draft.targetCaloriesKcal?.round())} kcal ${t('nutritionTargetCalories')}',
              textDirection: TextDirection.ltr,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: colors.primary,
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final gap = 8.0;
                final width = (constraints.maxWidth - gap * 3) / 4;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    _nutritionCircleMetric(
                      id: 'review-calories',
                      width: width,
                      label: t('nutritionTargetCalories'),
                      icon: Icons.local_fire_department_rounded,
                      actual: hasFoods ? mealCalories : 0,
                      target: draft.targetCaloriesKcal,
                      unit: 'kcal',
                      normalColor: colors.primary,
                    ),
                    _nutritionCircleMetric(
                      id: 'review-protein',
                      width: width,
                      label: t('nutritionProtein'),
                      icon: Icons.egg_alt_outlined,
                      actual: hasFoods ? protein : 0,
                      target: draft.macros.proteinGrams,
                      unit: 'g',
                      normalColor: colors.secondary,
                    ),
                    _nutritionCircleMetric(
                      id: 'review-carbs',
                      width: width,
                      label: t('nutritionCarbs'),
                      icon: Icons.grain_rounded,
                      actual: hasFoods ? carbs : 0,
                      target: draft.macros.carbsGrams,
                      unit: 'g',
                      normalColor: colors.tertiary,
                    ),
                    _nutritionCircleMetric(
                      id: 'review-fat',
                      width: width,
                      label: t('nutritionFat'),
                      icon: Icons.water_drop_outlined,
                      actual: hasFoods ? fat : 0,
                      target: draft.macros.fatGrams,
                      unit: 'g',
                      normalColor: colors.error,
                    ),
                  ],
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 10),
        ProgramPanel(
          title: t('nutritionMealPlan'),
          trailing: Text(
            '${TopGymDisplayFormat.number(_meals.length)} ${t('nutritionMealCount')}',
          ),
          child: Column(
            children: [
              for (
                var mealIndex = 0;
                mealIndex < _meals.length;
                mealIndex++
              ) ...[
                if (mealIndex > 0) const Divider(height: 18),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: colors.primaryContainer,
                      child: Text(
                        '${mealIndex + 1}',
                        style: TextStyle(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _meals[mealIndex].name,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          if (_meals[mealIndex].time?.isNotEmpty == true)
                            Text(
                              _meals[mealIndex].time!,
                              textDirection: TextDirection.ltr,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    Text(
                      '${TopGymDisplayFormat.number(_meals[mealIndex].items.length)} ${t('programFoodCount')} · ${TopGymDisplayFormat.number(_mealCalories(_meals[mealIndex])?.round())} kcal',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: t('nutritionEditStep'),
                      onPressed: () => _goToStep(4),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ],
                ),
                if (_meals[mealIndex].items.isNotEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 44,
                      top: 8,
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final food in _meals[mealIndex].items)
                          Chip(
                            avatar: TrainingLibraryImage(
                              path: food.imagePath,
                              width: 24,
                              height: 24,
                            ),
                            label: Text(
                              '${L10n.of(context).isEnglish ? food.nameEn ?? food.nameAr : food.nameAr} · ${food.quantity} ${food.quantityUnit}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 44,
                      top: 6,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        t('nutritionNoMealItems'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
        if (draft?.notes?.isNotEmpty == true) ...[
          const SizedBox(height: 10),
          ProgramPanel(
            title: t('programCoachNotes'),
            child: Text(draft!.notes!),
          ),
        ],
        const SizedBox(height: 14),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in [
                (0, 'programPerson'),
                (1, 'programPlanDetails'),
                (2, 'programTabCalculator'),
                (3, 'nutritionMacros'),
                (4, 'programTabMeals'),
              ])
                OutlinedButton.icon(
                  onPressed: () => _goToStep(entry.$1),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: Text('${t('nutritionEditStep')}: ${t(entry.$2)}'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _previewNutritionPdf() async {
    if (!widget.permissions.contains(ProgramRepository.nutritionPrint) ||
        widget.pdfSettings == null) {
      return;
    }
    final draft = _nutritionDraft(status: 'draft');
    if (draft == null) {
      setState(() => _error = t('nutritionSelectMethod'));
      return;
    }
    setState(() => _saving = true);
    try {
      final branchName = await widget.repository.branchName();
      final version = _editing
          ? (await widget.repository.loadNutritionPlan(
                  widget.planId!,
                )).plan.currentVersion +
                1
          : 1;
      if (!mounted) return;
      await showProgramPdfDialog(
        context,
        settings: widget.pdfSettings!,
        title: draft.title,
        subject: _personName ?? '',
        personPhone: _personPhone,
        branchName: branchName,
        coachName: widget.coachName,
        version: version,
        startDate: draft.startDate,
        endDate: draft.endDate,
        details: [
          (t('programPerson'), _personName ?? ''),
          (t('programStatus'), t('programDraft')),
          (t('nutritionGoal'), t(_nutritionGoalLabel(draft.goal))),
        ],
        sections: buildNutritionPrintSections(
          draft: draft,
          isEnglish: L10n.of(context).isEnglish,
          translate: t,
        ),
        nutritionExportProfiles: true,
      );
    } on Object catch (error) {
      if (mounted) setState(() => _error = L10n.of(context).error(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _goalLabel(String value) => switch (value) {
    'hypertrophy' => 'programGoalHypertrophy',
    'strength' => 'programGoalStrength',
    'fat_loss' => 'programGoalFatLoss',
    'endurance' => 'programGoalEndurance',
    'custom' => 'programGoalCustom',
    _ => 'programGoalFitness',
  };
  String _levelLabel(String value) => switch (value) {
    'intermediate' => 'programIntermediate',
    'advanced' => 'programAdvanced',
    _ => 'programBeginner',
  };

  Future<void> _saveAsTemplate() async {
    if (!_canCreate || _personId == null) {
      setState(() => _error = t('programPersonRequired'));
      return;
    }
    final name = TextEditingController(text: _title.text.trim());
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('programTemplateName')),
        content: TextField(
          controller: name,
          autofocus: true,
          decoration: InputDecoration(labelText: t('programTemplateName')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t('programCancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t('programSave')),
          ),
        ],
      ),
    );
    if (accepted != true) {
      name.dispose();
      return;
    }
    try {
      final payload = _workout
          ? _workoutDraft(status: 'draft').toJson()
          : _nutritionDraft(status: 'draft')?.toJson();
      if (payload == null) throw StateError(t('nutritionSelectMethod'));
      await widget.repository.saveTemplate(
        kind: _workout ? 'workout' : 'nutrition',
        title: name.text.trim(),
        payload: payload,
      );
      name.dispose();
      if (mounted) _toast(t('programTemplateSaved'));
    } on Object catch (error) {
      name.dispose();
      if (mounted) setState(() => _error = L10n.of(context).error(error));
    }
  }

  Future<void> _applyTemplate() async {
    if (!_canCreate) return;
    try {
      final templates = await widget.repository.listTemplates(
        _workout ? 'workout' : 'nutrition',
      );
      if (!mounted) return;
      final selected = await showDialog<ProgramTemplateRecord>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(t('programApplyTemplatePrompt')),
          content: SizedBox(
            width: 420,
            child: templates.isEmpty
                ? Text(t('programNoTemplates'))
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final item in templates)
                        ListTile(
                          title: Text(item.row.title),
                          onTap: () => Navigator.pop(context, item),
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('programCancel')),
            ),
          ],
        ),
      );
      if (selected == null) return;
      final payload = selected.payload;
      setState(() {
        if (_workout) {
          final draft = WorkoutPlanDraft.fromJson(payload);
          _title.text = draft.title;
          _customGoal.text = draft.customGoal ?? '';
          _workoutGoal = draft.goalCode;
          _workoutLevel = draft.level;
          _startDate = draft.startDate;
          _duration.text = '${draft.durationDays}';
          _days = [...draft.days];
        } else {
          final draft = NutritionPlanDraft.fromJson(payload);
          _title.text = draft.title;
          _customGoal.text = draft.customGoal ?? '';
          _nutritionGoal = draft.goal;
          _startDate = draft.startDate;
          _endDate = draft.endDate;
          _selectedMethod = draft.selectedMethod;
          _activity = draft.activity;
          _activityFactor.text =
              (draft.activityFactorOverride ??
                      NutritionCalculator.activityFactors[draft.activity]!)
                  .toString();
          _activityFactorOverride = draft.activityFactorOverride;
          _adjustment.text = '${draft.goalAdjustmentKcal}';
          _macroMode = draft.macroMode;
          _meals = [...draft.meals];
          _age.text = draft.inputs.ageYears?.toString() ?? '';
          _weight.text = draft.inputs.weightKg?.toString() ?? '';
          _height.text = draft.inputs.heightCm?.toString() ?? '';
          _bodyFat.text = draft.inputs.bodyFatPercent?.toString() ?? '';
          _leanMass.text = draft.inputs.leanMassKg?.toString() ?? '';
        }
        _markDirty();
      });
    } on Object catch (error) {
      if (mounted) setState(() => _error = L10n.of(context).error(error));
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool requiredField = false,
    int maxLines = 1,
    TextInputType? keyboardType,
    bool readOnly = false,
  }) => TextFormField(
    controller: controller,
    maxLines: maxLines,
    keyboardType: keyboardType,
    readOnly: readOnly,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    validator: requiredField
        ? (value) => (value == null || value.trim().isEmpty)
              ? t('programTitleRequired')
              : null
        : null,
    onChanged: (_) {
      _markDirty();
      if (mounted) setState(() {});
    },
  );

  Widget _dropdown<T>({
    required String label,
    required T? value,
    required Map<T, String> items,
    required ValueChanged<T?> onChanged,
    bool allowNull = false,
  }) => DropdownButtonFormField<T>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    items: [
      if (allowNull)
        DropdownMenuItem<T>(value: null, child: Text(t('programSelectValue'))),
      for (final entry in items.entries)
        DropdownMenuItem(value: entry.key, child: Text(t(entry.value))),
    ],
    onChanged: onChanged,
  );

  Widget _responsiveFields(List<Widget> fields) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 850
          ? 3
          : constraints.maxWidth >= 560
          ? 2
          : 1;
      final width = columns == 1
          ? constraints.maxWidth
          : (constraints.maxWidth - 12 * (columns - 1)) / columns;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final field in fields) SizedBox(width: width, child: field),
        ],
      );
    },
  );

  Widget _dateField(
    String label,
    DateTime? value,
    ValueChanged<DateTime> onChanged, {
    bool optional = false,
  }) => OutlinedButton.icon(
    onPressed: () async {
      final date = await showDatePicker(
        context: context,
        initialDate: value ?? DateTime.now(),
        firstDate: DateTime(1950),
        lastDate: DateTime(2200),
      );
      if (date != null) onChanged(date);
    },
    icon: const Icon(Icons.calendar_month_outlined),
    label: Text(
      '$label: ${value == null ? t('programOptional') : _dateLabel(value)}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );

  String _dateLabel(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}

class _ExternalProfile {
  const _ExternalProfile(this.name, this.phone, this.sex, this.birthDate);
  final String name;
  final String? phone;
  final BiologicalSex? sex;
  final DateTime? birthDate;
}

class _ExternalPersonDialog extends StatefulWidget {
  const _ExternalPersonDialog();
  @override
  State<_ExternalPersonDialog> createState() => _ExternalPersonDialogState();
}

class _ExternalPersonDialogState extends State<_ExternalPersonDialog> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  BiologicalSex? _sex;
  DateTime? _birthDate;
  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  String t(String key) => L10n.tr(context, key);
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(t('programCreateExternal')),
    content: SizedBox(
      width: 460,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            decoration: InputDecoration(labelText: t('programExternalName')),
          ),
          TextField(
            controller: _phone,
            decoration: InputDecoration(labelText: t('programPhone')),
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<BiologicalSex?>(
            initialValue: _sex,
            decoration: InputDecoration(labelText: t('programGender')),
            items: [
              DropdownMenuItem(value: null, child: Text(t('programOptional'))),
              DropdownMenuItem(
                value: BiologicalSex.male,
                child: Text(t('programMale')),
              ),
              DropdownMenuItem(
                value: BiologicalSex.female,
                child: Text(t('programFemale')),
              ),
            ],
            onChanged: (value) => setState(() => _sex = value),
          ),
          TextButton.icon(
            onPressed: () async {
              final value = await showDatePicker(
                context: context,
                initialDate: DateTime(2000),
                firstDate: DateTime(1900),
                lastDate: DateTime.now(),
              );
              if (value != null) setState(() => _birthDate = value);
            },
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(
              _birthDate == null
                  ? t('programBirthDate')
                  : '${_birthDate!.year}-${_birthDate!.month}-${_birthDate!.day}',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(t('programCancel')),
      ),
      FilledButton(
        onPressed: _name.text.trim().isEmpty
            ? null
            : () => Navigator.pop(
                context,
                _ExternalProfile(
                  _name.text.trim(),
                  _phone.text.trim().isEmpty ? null : _phone.text.trim(),
                  _sex,
                  _birthDate,
                ),
              ),
        child: Text(t('programSave')),
      ),
    ],
  );
}

class _MacroDonutChart extends StatefulWidget {
  const _MacroDonutChart({
    required this.proteinCalories,
    required this.carbsCalories,
    required this.fatCalories,
    required this.proteinColor,
    required this.carbsColor,
    required this.fatColor,
    required this.reducedMotion,
    required this.semanticsLabel,
  });

  final double proteinCalories;
  final double carbsCalories;
  final double fatCalories;
  final Color proteinColor;
  final Color carbsColor;
  final Color fatColor;
  final bool reducedMotion;
  final String semanticsLabel;

  List<double> get _values => [
    proteinCalories.clamp(0, double.infinity).toDouble(),
    carbsCalories.clamp(0, double.infinity).toDouble(),
    fatCalories.clamp(0, double.infinity).toDouble(),
  ];

  @override
  State<_MacroDonutChart> createState() => _MacroDonutChartState();
}

class _MacroDonutChartState extends State<_MacroDonutChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late List<double> _from;
  late List<double> _to;

  @override
  void initState() {
    super.initState();
    _from = widget._values;
    _to = widget._values;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: 1,
    );
  }

  @override
  void didUpdateWidget(covariant _MacroDonutChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_same(oldWidget._values, widget._values)) {
      _from = _currentValues;
      _to = widget._values;
      if (widget.reducedMotion) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  bool _same(List<double> a, List<double> b) =>
      a.length == b.length &&
      List.generate(
        a.length,
        (index) => (a[index] - b[index]).abs() < .001,
      ).every((value) => value);

  List<double> get _currentValues => List.generate(
    _from.length,
    (index) => _from[index] + (_to[index] - _from[index]) * _controller.value,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = [widget.proteinColor, widget.carbsColor, widget.fatColor];
    return Semantics(
      label: widget.semanticsLabel,
      child: SizedBox.square(
        dimension: 126,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: _MacroDonutPainter(
              values: _currentValues,
              colors: colors,
              trackColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    TopGymDisplayFormat.number(
                      _currentValues
                          .fold<double>(0, (sum, value) => sum + value)
                          .round(),
                    ),
                    textDirection: TextDirection.ltr,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text('kcal', style: Theme.of(context).textTheme.labelSmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MacroDonutPainter extends CustomPainter {
  const _MacroDonutPainter({
    required this.values,
    required this.colors,
    required this.trackColor,
  });

  final List<double> values;
  final List<Color> colors;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 13.0;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final track = Paint()
      ..color = trackColor.withValues(alpha: .65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    final total = values.fold<double>(0, (sum, value) => sum + value);
    if (total <= 0) return;
    var start = -math.pi / 2;
    for (var index = 0; index < values.length; index++) {
      if (values[index] <= 0) continue;
      final sweep = math.pi * 2 * values[index] / total;
      final paint = Paint()
        ..color = colors[index]
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        rect,
        start + .025,
        math.max(0, sweep - .05),
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _MacroDonutPainter oldDelegate) =>
      oldDelegate.trackColor != trackColor ||
      oldDelegate.colors != colors ||
      !_MacroDonutChartStateProxy.sameValues(oldDelegate.values, values);
}

abstract final class _MacroDonutChartStateProxy {
  static bool sameValues(List<double> a, List<double> b) =>
      a.length == b.length &&
      List.generate(
        a.length,
        (index) => (a[index] - b[index]).abs() < .001,
      ).every((value) => value);
}

class _MuscleSelectionDialog extends StatefulWidget {
  const _MuscleSelectionDialog({
    required this.muscles,
    required this.selectedIds,
    required this.isEnglish,
    required this.translate,
  });

  final List<TrainingMuscle> muscles;
  final Set<String> selectedIds;
  final bool isEnglish;
  final String Function(String) translate;

  @override
  State<_MuscleSelectionDialog> createState() => _MuscleSelectionDialogState();
}

class _MuscleSelectionDialogState extends State<_MuscleSelectionDialog> {
  late final TextEditingController _search = TextEditingController();
  late final Set<String> _selected = {...widget.selectedIds};

  String _name(TrainingMuscle muscle) =>
      widget.isEnglish && muscle.nameEn != null && muscle.nameEn!.isNotEmpty
      ? muscle.nameEn!
      : muscle.nameAr;

  List<TrainingMuscle> get _filteredMuscles {
    final query = _search.text.trim().toLowerCase();
    final values = widget.muscles.where((muscle) {
      if (query.isEmpty) return true;
      return muscle.nameAr.toLowerCase().contains(query) ||
          (muscle.nameEn?.toLowerCase().contains(query) ?? false);
    }).toList();
    values.sort((left, right) => _name(left).compareTo(_name(right)));
    return values;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final t = widget.translate;
    final muscles = _filteredMuscles;
    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(t('programChooseMuscles'))),
          Chip(
            visualDensity: VisualDensity.compact,
            avatar: const Icon(Icons.check_rounded, size: 16),
            label: Text(
              '${TopGymDisplayFormat.number(_selected.length)} ${t('programMusclesSelected')}',
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: math.min(520, size.width - 48),
        height: math.min(560, size.height - 220),
        child: Column(
          children: [
            TextField(
              key: const ValueKey('muscle-selection-search'),
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                labelText: t('programSearchMuscles'),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: t('programClearSearch'),
                        onPressed: () {
                          _search.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: muscles.isEmpty
                  ? Center(child: Text(t('programNoMuscleResults')))
                  : ListView.separated(
                      key: const ValueKey('muscle-selection-list'),
                      itemCount: muscles.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final muscle = muscles[index];
                        final selected = _selected.contains(muscle.id);
                        return CheckboxListTile(
                          key: ValueKey('muscle-option-${muscle.id}'),
                          dense: true,
                          value: selected,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(_name(muscle)),
                          onChanged: (value) => setState(() {
                            if (value ?? false) {
                              _selected.add(muscle.id);
                            } else {
                              _selected.remove(muscle.id);
                            }
                          }),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('programCancel')),
        ),
        FilledButton.icon(
          key: const ValueKey('muscle-selection-apply'),
          onPressed: () => Navigator.pop(context, _selected),
          icon: const Icon(Icons.check_rounded),
          label: Text(t('programApplySelection')),
        ),
      ],
    );
  }
}

class _FoodQuantity {
  const _FoodQuantity(this.amount, this.unit);
  final double amount;
  final String unit;
}

class _FoodQuantityDialog extends StatefulWidget {
  const _FoodQuantityDialog({
    required this.translate,
    required this.initial,
    required this.allowGrams,
  });
  final String Function(String) translate;
  final double initial;
  final bool allowGrams;
  @override
  State<_FoodQuantityDialog> createState() => _FoodQuantityDialogState();
}

class _FoodQuantityDialogState extends State<_FoodQuantityDialog> {
  late final _amount = TextEditingController(text: '${widget.initial}');
  String _unit = 'serving';
  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.translate('nutritionFoodQuantity')),
    content: SizedBox(
      width: 360,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: widget.translate('nutritionFoodQuantity'),
            ),
          ),
          DropdownButtonFormField<String>(
            initialValue: _unit,
            decoration: InputDecoration(
              labelText: widget.translate('nutritionFoodUnit'),
            ),
            items: [
              DropdownMenuItem(
                value: 'serving',
                child: Text(widget.translate('nutritionServing')),
              ),
              if (widget.allowGrams)
                DropdownMenuItem(
                  value: 'g',
                  child: Text(widget.translate('nutritionFoodUnitGrams')),
                ),
            ],
            onChanged: (value) => setState(() => _unit = value ?? 'serving'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(widget.translate('programCancel')),
      ),
      FilledButton(
        onPressed: double.tryParse(_amount.text.replaceAll(',', '.')) == null
            ? null
            : () {
                final amount = double.parse(_amount.text.replaceAll(',', '.'));
                if (amount > 0) {
                  Navigator.pop(context, _FoodQuantity(amount, _unit));
                }
              },
        child: Text(widget.translate('programSave')),
      ),
    ],
  );
}
