import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../app/navigation/app_route_registry.dart';
import '../../../app/navigation/guided_workflow_engine.dart';
import '../../../data/local/app_database.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';
import '../data/program_repository.dart';
import '../domain/nutrition_calculator.dart';
import '../domain/program_models.dart';
import 'program_library_widgets.dart';

enum _MealViewMode { focus, all, compact }

enum _MobilePane { meals, editor, foods }

enum _FoodShelf { all, favorites, recent, frequent }

enum _FoodLibraryView { grid, list }

class NutritionMealBuilder extends StatefulWidget {
  const NutritionMealBuilder({
    super.key,
    required this.repository,
    required this.meals,
    required this.selectedMealIndex,
    required this.targetCalories,
    required this.targetProtein,
    required this.targetCarbs,
    required this.targetFat,
    required this.canViewFoods,
    required this.canViewTemplates,
    required this.canSaveTemplates,
    required this.isEnglish,
    required this.translate,
    required this.onSelectionChanged,
    required this.onChanged,
    this.guideRoute,
  });

  final ProgramRepository repository;
  final List<NutritionMealPlan> meals;
  final int selectedMealIndex;
  final double? targetCalories;
  final double? targetProtein;
  final double? targetCarbs;
  final double? targetFat;
  final bool canViewFoods;
  final bool canViewTemplates;
  final bool canSaveTemplates;
  final bool isEnglish;
  final String Function(String key) translate;
  final ValueChanged<int> onSelectionChanged;
  final void Function(List<NutritionMealPlan> meals, int selectedIndex)
  onChanged;
  final AppRouteId? guideRoute;

  @override
  State<NutritionMealBuilder> createState() => _NutritionMealBuilderState();
}

class _NutritionMealBuilderState extends State<NutritionMealBuilder> {
  static const _uuid = Uuid();
  final _foodSearch = TextEditingController();
  final _searchFocus = FocusNode();
  final _searchTimer = _Debounce();
  final _undo = <List<NutritionMealPlan>>[];
  final _redo = <List<NutritionMealPlan>>[];
  final _favorites = <String>{};
  final _recent = <String>[];
  final _selectedFoodIds = <String>{};
  final _selectedItemIds = <String>{};
  final _collapsedMeals = <String>{};
  final _libraryScrollController = ScrollController();
  final _mealScrollController = ScrollController();

  Widget _guideTarget(
    String id,
    Widget child, {
    bool revealTargetInScrollView = true,
  }) {
    final route = widget.guideRoute;
    if (route == null) return child;
    return GuideTarget(
      id: id,
      route: route,
      explanationEn: switch (id) {
        'program.nutrition.stage.4' =>
          'Review live meal totals and use the meal builder to add, edit, and order foods.',
        'program.nutrition.meal.add' => 'Add a meal to the current plan.',
        'program.nutrition.food.add' =>
          'Select an authorized food to add it to this meal.',
        'program.nutrition.food.quantity' =>
          'Set a positive quantity and a supported serving unit.',
        'program.nutrition.food.order' =>
          'Drag foods to change their order within this meal.',
        'program.nutrition.meal.order' =>
          'Drag meals to change their order in the plan.',
        _ => 'Add a meal before selecting foods and portions.',
      },
      explanationAr: switch (id) {
        'program.nutrition.stage.4' =>
          'راجع إجماليات الوجبات واستخدم المحرر لإضافة الأطعمة وتعديلها وترتيبها.',
        _ => 'أضف وجبة قبل اختيار الأطعمة والكميات.',
      },
      revealTargetInScrollView: revealTargetInScrollView,
      child: child,
    );
  }

  final _panelPreferenceTimer = _Debounce();

  List<TrainingFood> _catalog = const [];
  List<ProgramTemplateRecord> _mealTemplates = const [];
  String _foodQuery = '';
  String? _category;
  String? _loadError;
  String? _alternativeTargetItemId;
  bool _loadingFoods = false;
  bool _loadingTemplates = false;
  bool _showLibrary = true;
  bool _dailySummaryExpanded = false;
  bool _mealNavigationVisible = true;
  bool _libraryExpanded = false;
  double _libraryWidthFraction = .30;
  double _mealNavigationWidthFraction = .18;
  bool _allMealsExpanded = true;
  bool _savingTemplate = false;
  int _searchGeneration = 0;
  _MealViewMode _viewMode = _MealViewMode.focus;
  _FoodLibraryView _foodLibraryView = _FoodLibraryView.grid;
  _MobilePane _mobilePane = _MobilePane.editor;
  _FoodShelf _shelf = _FoodShelf.all;

  String t(String key) => widget.translate(key);

  List<NutritionMealPlan> get _meals => widget.meals;
  Map<String, int> get _foodFrequency {
    final frequency = <String, int>{};
    for (final meal in _meals) {
      for (final item in meal.items) {
        final foodId = item.foodId;
        if (foodId != null) {
          frequency.update(foodId, (count) => count + 1, ifAbsent: () => 1);
        }
      }
    }
    return frequency;
  }

  int get _selected => _meals.isEmpty
      ? 0
      : widget.selectedMealIndex.clamp(0, _meals.length - 1).toInt();
  bool get _reducedMotion => MediaQuery.of(context).disableAnimations;
  Duration get _motion =>
      _reducedMotion ? Duration.zero : const Duration(milliseconds: 220);

  @override
  void initState() {
    super.initState();
    _loadPanelPreferences();
    if (widget.canViewFoods) _loadFoods();
    if (widget.canViewTemplates) _loadMealTemplates();
  }

  @override
  void didUpdateWidget(covariant NutritionMealBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.canViewFoods && widget.canViewFoods) _loadFoods();
    if (!oldWidget.canViewTemplates && widget.canViewTemplates) {
      _loadMealTemplates();
    }
    if (oldWidget.meals.length != widget.meals.length) {
      _selectedItemIds.removeWhere(
        (id) => !widget.meals.any(
          (meal) => meal.items.any((item) => item.itemId == id),
        ),
      );
    }
  }

  @override
  void dispose() {
    _searchTimer.cancel();
    _panelPreferenceTimer.cancel();
    _foodSearch.dispose();
    _searchFocus.dispose();
    _libraryScrollController.dispose();
    _mealScrollController.dispose();
    super.dispose();
  }

  static const _libraryWidthPreference = 'programs.nutrition.libraryWidth.v1';
  static const _mealNavigationWidthPreference =
      'programs.nutrition.mealNavigationWidth.v1';
  static const _libraryExpandedPreference =
      'programs.nutrition.libraryExpanded.v1';

  Future<void> _loadPanelPreferences() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _libraryWidthFraction =
            (preferences.getDouble(_libraryWidthPreference) ?? .30).clamp(
              .25,
              .45,
            );
        _mealNavigationWidthFraction =
            (preferences.getDouble(_mealNavigationWidthPreference) ?? .18)
                .clamp(.15, .25);
        _libraryExpanded =
            preferences.getBool(_libraryExpandedPreference) ?? false;
      });
    } on Object {
      // Keep usable defaults in test, web and restricted preference contexts.
    }
  }

  void _persistPanelPreferences() {
    _panelPreferenceTimer.run(const Duration(milliseconds: 180), () async {
      try {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setDouble(
          _libraryWidthPreference,
          _libraryWidthFraction,
        );
        await preferences.setDouble(
          _mealNavigationWidthPreference,
          _mealNavigationWidthFraction,
        );
        await preferences.setBool(_libraryExpandedPreference, _libraryExpanded);
      } on Object {
        // Preferences are convenience state; the editor remains functional.
      }
    });
  }

  void _resizePanels({
    required bool libraryBoundary,
    required double delta,
    required double extent,
  }) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final logicalDelta = rtl ? -delta : delta;
    final fractionDelta = logicalDelta / extent.clamp(1, double.infinity);
    setState(() {
      if (libraryBoundary) {
        _libraryWidthFraction = (_libraryWidthFraction - fractionDelta).clamp(
          .25,
          .45,
        );
      } else {
        _mealNavigationWidthFraction =
            (_mealNavigationWidthFraction + fractionDelta).clamp(.15, .25);
      }
    });
    _persistPanelPreferences();
  }

  void _resetPanelSizes() {
    setState(() {
      _libraryWidthFraction = .30;
      _mealNavigationWidthFraction = .18;
      _libraryExpanded = false;
    });
    _persistPanelPreferences();
  }

  Future<void> _loadFoods({String? query}) async {
    final generation = ++_searchGeneration;
    setState(() {
      _loadingFoods = true;
      _loadError = null;
    });
    try {
      final rows = await widget.repository.listFoods(query: query ?? '');
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _catalog = rows;
        _loadingFoods = false;
      });
    } on Object catch (error) {
      if (!mounted || generation != _searchGeneration) return;
      setState(() {
        _loadError = '$error';
        _loadingFoods = false;
      });
    }
  }

  Future<void> _loadMealTemplates() async {
    setState(() => _loadingTemplates = true);
    try {
      final templates = await widget.repository.listTemplates('nutrition_meal');
      if (!mounted) return;
      setState(() {
        _mealTemplates = templates;
        _loadingTemplates = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _loadingTemplates = false);
      _notice(L10n.of(context).error(error));
    }
  }

  void _searchFoods(String value) {
    _foodQuery = value;
    _searchTimer.run(const Duration(milliseconds: 220), () {
      _loadFoods(query: _foodQuery);
    });
    setState(() {});
  }

  List<NutritionMealPlan> _snapshot(List<NutritionMealPlan> source) => [
    for (final meal in source)
      NutritionMealPlan.fromJson(
        Map<String, dynamic>.from(jsonDecode(jsonEncode(meal.toJson())) as Map),
      ),
  ];

  void _commit(
    List<NutritionMealPlan> next, {
    int? selectedIndex,
    bool recordUndo = true,
  }) {
    if (recordUndo) {
      _undo.add(_snapshot(_meals));
      if (_undo.length > 40) _undo.removeAt(0);
      _redo.clear();
    }
    widget.onChanged(
      next,
      next.isEmpty
          ? 0
          : (selectedIndex ?? _selected).clamp(0, next.length - 1).toInt(),
    );
  }

  void _undoLast() {
    if (_undo.isEmpty) return;
    _redo.add(_snapshot(_meals));
    _commit(_undo.removeLast(), recordUndo: false);
  }

  void _redoLast() {
    if (_redo.isEmpty) return;
    _undo.add(_snapshot(_meals));
    _commit(_redo.removeLast(), recordUndo: false);
  }

  double? _sum(double? Function(FoodNutritionForQuantity) selector) {
    final values = _meals
        .expand((meal) => meal.items)
        .map((item) => item.nutrition);
    if (_meals.every((meal) => meal.items.isEmpty)) return 0;
    var total = 0.0;
    for (final value in values) {
      final item = selector(value);
      if (item == null || !item.isFinite) return null;
      total += item;
    }
    return total;
  }

  double? _mealSum(
    NutritionMealPlan meal,
    double? Function(FoodNutritionForQuantity) selector,
  ) {
    if (meal.items.isEmpty) return 0;
    var total = 0.0;
    for (final item in meal.items) {
      final value = selector(item.nutrition);
      if (value == null || !value.isFinite) return null;
      total += value;
    }
    return total;
  }

  bool _wouldExceedCalories(List<NutritionMealPlan> next) {
    final target = widget.targetCalories;
    if (target == null) return false;
    final values = next
        .expand((meal) => meal.items)
        .map((item) => item.nutrition.calories);
    var total = 0.0;
    for (final value in values) {
      if (value == null) {
        _notice(t('nutritionFoodCaloriesRequired'));
        return true;
      }
      total += value;
    }
    if (total > target + .01) {
      _notice(t('nutritionCaloriesWouldExceed'));
      return true;
    }
    return false;
  }

  void _notice(String message, {VoidCallback? undo}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        action: undo == null
            ? null
            : SnackBarAction(label: t('programUndo'), onPressed: undo),
      ),
    );
  }

  void _addMeal({int? index}) {
    final nameKey = switch (_meals.length % 6) {
      0 => 'nutritionMealBreakfast',
      1 => 'nutritionMealSnack',
      2 => 'nutritionMealLunch',
      3 => 'nutritionMealPreWorkout',
      4 => 'nutritionMealPostWorkout',
      _ => 'nutritionMealDinner',
    };
    final next = [..._meals];
    final position = (index ?? next.length).clamp(0, next.length).toInt();
    next.insert(position, NutritionMealPlan(id: _uuid.v4(), name: t(nameKey)));
    _commit(next, selectedIndex: position);
    AssistantWorkflowRuntime.session.completeEvent(
      'nutrition.plan.create.meal.added',
    );
  }

  void _selectMeal(int index) {
    widget.onSelectionChanged(index);
    if (MediaQuery.sizeOf(context).width < 1180) {
      setState(() => _mobilePane = _MobilePane.editor);
    }
  }

  void _duplicateMeal(int index) {
    final meal = _meals[index];
    final duplicate = meal.copyWith(
      id: _uuid.v4(),
      name: '${meal.name} (${t('programCopy')})',
      items: [for (final item in meal.items) item.copyWith(itemId: _uuid.v4())],
    );
    final next = [..._meals]..insert(index + 1, duplicate);
    if (_wouldExceedCalories(next)) return;
    _commit(next, selectedIndex: index + 1);
  }

  void _deleteMeal(int index) {
    final next = [..._meals]..removeAt(index);
    final selected = next.isEmpty ? 0 : _selected.clamp(0, next.length - 1);
    _commit(next, selectedIndex: selected);
    _notice(t('nutritionMealDeletedUndo'), undo: _undoLast);
  }

  void _clearMeal(int index) {
    final meal = _meals[index];
    if (meal.items.isEmpty) return;
    final next = [..._meals]..[index] = meal.copyWith(items: const []);
    _commit(next, selectedIndex: index);
    _notice(t('nutritionMealClearedUndo'), undo: _undoLast);
  }

  void _mergeMeal(int sourceIndex, int targetIndex) {
    if (sourceIndex == targetIndex ||
        sourceIndex < 0 ||
        targetIndex < 0 ||
        sourceIndex >= _meals.length ||
        targetIndex >= _meals.length) {
      return;
    }
    final next = [..._meals];
    final source = next[sourceIndex];
    next[targetIndex] = next[targetIndex].copyWith(
      items: [...next[targetIndex].items, ...source.items],
    );
    next.removeAt(sourceIndex);
    _commit(
      next,
      selectedIndex: sourceIndex < targetIndex ? targetIndex - 1 : targetIndex,
    );
  }

  void _renameMeal(int index, String value) {
    final next = [..._meals]..[index] = _meals[index].copyWith(name: value);
    _commit(next, selectedIndex: index);
  }

  Future<void> _chooseMealTime(int index) async {
    final meal = _meals[index];
    final initial = _parseTime(meal.time);
    final value = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: t('nutritionMealTiming'),
    );
    if (value == null || !mounted) return;
    final next = [..._meals]
      ..[index] = meal.copyWith(
        time:
            '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}',
      );
    _commit(next, selectedIndex: index);
  }

  TimeOfDay _parseTime(String? value) {
    final parts = value?.split(':') ?? const [];
    return parts.length == 2
        ? TimeOfDay(
            hour: int.tryParse(parts[0])?.clamp(0, 23) ?? 8,
            minute: int.tryParse(parts[1])?.clamp(0, 59) ?? 0,
          )
        : const TimeOfDay(hour: 8, minute: 0);
  }

  String _mealId(NutritionMealPlan meal, int index) =>
      meal.id ?? 'legacy-$index';
  String _itemId(NutritionFoodItemPlan item, int meal, int index) =>
      item.itemId ?? '${_mealId(_meals[meal], meal)}-item-$index';

  Future<NutritionFoodItemPlan?> _snapshotFood(TrainingFood food) async {
    final image = await widget.repository.foodMediaPath(food.id);
    return NutritionFoodItemPlan(
      itemId: _uuid.v4(),
      foodId: food.id,
      nameAr: food.nameAr,
      nameEn: food.nameEn,
      imagePath: image,
      quantity: 1,
      quantityUnit: 'serving',
      servingSize: food.servingSize,
      servingUnit: food.servingUnit,
      caloriesPerServing: food.calories,
      proteinPerServing: food.protein,
      carbsPerServing: food.carbs,
      fatPerServing: food.fat,
    );
  }

  Future<void> _addFood(TrainingFood food, int mealIndex) async {
    if (mealIndex < 0 || mealIndex >= _meals.length) return;
    try {
      final item = await _snapshotFood(food);
      if (!mounted || item == null) return;
      if (_alternativeTargetItemId case final targetId?) {
        _addAlternative(targetId, food, item.imagePath);
        setState(() => _alternativeTargetItemId = null);
        return;
      }
      final next = [..._meals];
      next[mealIndex] = next[mealIndex].copyWith(
        items: [...next[mealIndex].items, item],
      );
      if (_wouldExceedCalories(next)) return;
      _commit(next, selectedIndex: mealIndex);
      AssistantWorkflowRuntime.session.completeEvent(
        'nutrition.plan.create.food.added',
      );
      _recent.remove(food.id);
      _recent.insert(0, food.id);
      if (_recent.length > 12) _recent.removeLast();
      _selectedFoodIds.remove(food.id);
      if (_mobilePane == _MobilePane.foods) {
        setState(() => _mobilePane = _MobilePane.editor);
      }
      if (widget.targetCalories != null &&
          (_sum((n) => n.calories) ?? 0) >= widget.targetCalories! - .01) {
        _notice(t('nutritionCaloriesLimitReached'));
      }
    } on Object catch (error) {
      if (mounted) _notice('$error');
    }
  }

  void _addAlternative(String targetId, TrainingFood food, String? image) {
    final mealIndex = _meals.indexWhere(
      (meal) => meal.items.any((item) => item.itemId == targetId),
    );
    if (mealIndex < 0) return;
    final next = [..._meals];
    final meal = next[mealIndex];
    final items = [...meal.items];
    final itemIndex = items.indexWhere((item) => item.itemId == targetId);
    final target = items[itemIndex];
    final alternative = NutritionFoodAlternative.fromFood(
      foodId: food.id,
      nameAr: food.nameAr,
      nameEn: food.nameEn,
      imagePath: image,
      servingSize: food.servingSize,
      servingUnit: food.servingUnit,
      calories: food.calories,
      protein: food.protein,
      carbs: food.carbs,
      fat: food.fat,
    );
    if (target.alternatives.any((item) => item.foodId == food.id)) return;
    items[itemIndex] = target.copyWith(
      alternatives: [...target.alternatives, alternative],
    );
    next[mealIndex] = meal.copyWith(items: items);
    _commit(next, selectedIndex: mealIndex);
  }

  void _addSelectedFoods() {
    final target = _selected;
    final foods = _visibleFoods
        .where((food) => _selectedFoodIds.contains(food.id))
        .toList();
    if (foods.isEmpty || target >= _meals.length) return;
    () async {
      final next = [..._meals];
      final added = <NutritionFoodItemPlan>[];
      for (final food in foods) {
        final item = await _snapshotFood(food);
        if (item != null) added.add(item);
      }
      if (!mounted || added.isEmpty) return;
      next[target] = next[target].copyWith(
        items: [...next[target].items, ...added],
      );
      if (_wouldExceedCalories(next)) return;
      _commit(next, selectedIndex: target);
      AssistantWorkflowRuntime.session.completeEvent(
        'nutrition.plan.create.food.added',
      );
      for (final food in foods) {
        _recent.remove(food.id);
        _recent.insert(0, food.id);
      }
      _selectedFoodIds.clear();
    }();
  }

  List<TrainingFood> get _visibleFoods {
    Iterable<TrainingFood> foods = _catalog;
    if (_category != null) {
      foods = foods.where((food) => food.category == _category);
    }
    if (_shelf == _FoodShelf.favorites) {
      foods = foods.where((food) => _favorites.contains(food.id));
    } else if (_shelf == _FoodShelf.recent) {
      foods = foods.where((food) => _recent.contains(food.id)).toList()
        ..sort(
          (a, b) => _recent.indexOf(a.id).compareTo(_recent.indexOf(b.id)),
        );
    } else if (_shelf == _FoodShelf.frequent) {
      final frequency = _foodFrequency;
      foods = foods.where((food) => (frequency[food.id] ?? 0) > 1).toList()
        ..sort((a, b) => frequency[b.id]!.compareTo(frequency[a.id]!));
    }
    return foods.toList(growable: false);
  }

  void _reorderMeals(int oldIndex, int newIndex) {
    final next = [..._meals];
    final moved = next.removeAt(oldIndex);
    next.insert(newIndex, moved);
    final selected = _selected == oldIndex
        ? newIndex
        : oldIndex < _selected && _selected <= newIndex
        ? _selected - 1
        : newIndex <= _selected && _selected < oldIndex
        ? _selected + 1
        : _selected;
    _commit(next, selectedIndex: selected);
  }

  void _moveMealBy(int index, int offset) {
    final target = index + offset;
    if (target < 0 || target >= _meals.length) return;
    _reorderMeals(index, target);
  }

  void _reorderFoods(int mealIndex, int oldIndex, int newIndex) {
    final next = [..._meals];
    final meal = next[mealIndex];
    final items = [...meal.items];
    final moved = items.removeAt(oldIndex);
    items.insert(newIndex, moved);
    next[mealIndex] = meal.copyWith(items: items);
    _commit(next, selectedIndex: mealIndex);
  }

  void _moveFoodBy(String itemId, int offset) {
    final mealIndex = _meals.indexWhere(
      (meal) => meal.items.any((item) => item.itemId == itemId),
    );
    if (mealIndex < 0) return;
    final items = _meals[mealIndex].items;
    final current = items.indexWhere((item) => item.itemId == itemId);
    final target = current + offset;
    if (target < 0 || target >= items.length) return;
    _reorderFoods(mealIndex, current, target);
  }

  void _moveFood(String itemId, String targetMealId, {bool copy = false}) {
    final sourceIndex = _meals.indexWhere(
      (meal) => meal.items.any((item) => item.itemId == itemId),
    );
    var targetIndex = _meals.indexWhere((meal) => meal.id == targetMealId);
    if (sourceIndex < 0 || targetIndex < 0) return;
    final source = _meals[sourceIndex];
    final itemIndex = source.items.indexWhere((item) => item.itemId == itemId);
    final item = source.items[itemIndex];
    if (sourceIndex == targetIndex && !copy) return;
    final next = [..._meals];
    if (!copy) {
      final sourceItems = [...source.items]..removeAt(itemIndex);
      next[sourceIndex] = source.copyWith(items: sourceItems);
      targetIndex = next.indexWhere((meal) => meal.id == targetMealId);
    }
    final destination = next[targetIndex];
    final copiedItem = copy ? item.copyWith(itemId: _uuid.v4()) : item;
    next[targetIndex] = destination.copyWith(
      items: [...destination.items, copiedItem],
    );
    if (_wouldExceedCalories(next)) return;
    _commit(next, selectedIndex: targetIndex);
  }

  void _changeQuantity(String itemId, double quantity) {
    if (!quantity.isFinite || quantity <= 0) return;
    final next = _replaceItem(
      itemId,
      (item) => item.copyWith(quantity: quantity),
    );
    if (next == null || _wouldExceedCalories(next)) return;
    _commit(next);
    AssistantWorkflowRuntime.session.completeEvent(
      'nutrition.plan.create.food.quantityChanged',
    );
  }

  void _changeUnit(String itemId, String unit) {
    final next = _replaceItem(
      itemId,
      (item) => item.copyWith(quantityUnit: unit),
    );
    if (next == null || _wouldExceedCalories(next)) return;
    _commit(next);
    AssistantWorkflowRuntime.session.completeEvent(
      'nutrition.plan.create.food.quantityChanged',
    );
  }

  List<NutritionMealPlan>? _replaceItem(
    String itemId,
    NutritionFoodItemPlan Function(NutritionFoodItemPlan) replace,
  ) {
    final next = [..._meals];
    for (var mealIndex = 0; mealIndex < next.length; mealIndex++) {
      final meal = next[mealIndex];
      final itemIndex = meal.items.indexWhere((item) => item.itemId == itemId);
      if (itemIndex < 0) continue;
      final items = [...meal.items];
      items[itemIndex] = replace(items[itemIndex]);
      next[mealIndex] = meal.copyWith(items: items);
      return next;
    }
    return null;
  }

  void _deleteFood(String itemId) {
    final next = [..._meals];
    for (var index = 0; index < next.length; index++) {
      final meal = next[index];
      if (!meal.items.any((item) => item.itemId == itemId)) continue;
      next[index] = meal.copyWith(
        items: meal.items.where((item) => item.itemId != itemId).toList(),
      );
      break;
    }
    _selectedItemIds.remove(itemId);
    _commit(next);
    _notice(t('nutritionFoodDeletedUndo'), undo: _undoLast);
  }

  void _duplicateFood(String itemId) {
    final mealIndex = _meals.indexWhere(
      (meal) => meal.items.any((item) => item.itemId == itemId),
    );
    if (mealIndex < 0) return;
    final meal = _meals[mealIndex];
    final itemIndex = meal.items.indexWhere((item) => item.itemId == itemId);
    final items = [...meal.items];
    items.insert(itemIndex + 1, items[itemIndex].copyWith(itemId: _uuid.v4()));
    final next = [..._meals];
    next[mealIndex] = meal.copyWith(items: items);
    if (_wouldExceedCalories(next)) return;
    _commit(next, selectedIndex: mealIndex);
  }

  void _saveTemplate(int index) async {
    if (!widget.canSaveTemplates || _savingTemplate) return;
    final meal = _meals[index];
    final name = TextEditingController(text: meal.name.trim());
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('nutritionMealTemplateSave')),
        content: TextField(
          controller: name,
          autofocus: true,
          decoration: InputDecoration(labelText: t('nutritionMealName')),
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
    if (accepted != true || name.text.trim().isEmpty) {
      name.dispose();
      return;
    }
    setState(() => _savingTemplate = true);
    try {
      await widget.repository.saveTemplate(
        kind: 'nutrition_meal',
        title: name.text.trim(),
        payload: {'meal': meal.toJson()},
      );
      await _loadMealTemplates();
      if (mounted) _notice(t('nutritionMealTemplateSaved'));
    } on Object catch (error) {
      if (mounted) _notice('$error');
    } finally {
      name.dispose();
      if (mounted) setState(() => _savingTemplate = false);
    }
  }

  void _insertMealTemplate(ProgramTemplateRecord template) {
    final raw = template.payload['meal'];
    if (raw is! Map) return;
    final source = NutritionMealPlan.fromJson(Map<String, dynamic>.from(raw));
    final copy = source.copyWith(
      id: _uuid.v4(),
      items: [
        for (final item in source.items) item.copyWith(itemId: _uuid.v4()),
      ],
    );
    final next = [..._meals, copy];
    if (_wouldExceedCalories(next)) return;
    _commit(next, selectedIndex: next.length - 1);
    _notice(t('nutritionMealTemplateInserted'));
  }

  Widget _summary() {
    final scheme = Theme.of(context).colorScheme;
    final calories = _sum((value) => value.calories);
    final expanded = _dailySummaryExpanded;
    return AnimatedSize(
      duration: _motion,
      curve: Curves.easeOutCubic,
      child: Container(
        key: const ValueKey('nutrition-live-summary'),
        margin: const EdgeInsets.fromLTRB(10, 6, 10, 4),
        padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 6, 6),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: .7),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.local_fire_department_rounded,
                  color: scheme.primary,
                  size: 19,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _guideTarget(
                    'program.nutrition.stage.4',
                    Text(
                      t('nutritionDayTotals'),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    revealTargetInScrollView: false,
                  ),
                ),
                Text(
                  '${TopGymDisplayFormat.number(calories?.round())} / ${TopGymDisplayFormat.number(widget.targetCalories?.round())} kcal',
                  textDirection: TextDirection.ltr,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: _over(calories, widget.targetCalories)
                        ? scheme.error
                        : scheme.primary,
                  ),
                ),
                IconButton(
                  key: const ValueKey('nutrition-summary-toggle'),
                  tooltip: expanded ? t('programCollapse') : t('programExpand'),
                  onPressed: () =>
                      setState(() => _dailySummaryExpanded = !expanded),
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                  ),
                ),
              ],
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                key: const ValueKey('nutrition-progress-calories'),
                minHeight: expanded ? 5 : 3,
                value: _progress(calories, widget.targetCalories) ?? 0,
                backgroundColor: scheme.surfaceContainerHighest,
                color: _over(calories, widget.targetCalories)
                    ? scheme.error
                    : scheme.primary,
              ),
            ),
            if (!expanded) ...[
              const SizedBox(height: 4),
              Wrap(
                spacing: 5,
                runSpacing: 4,
                children: [
                  _summaryPill(
                    t('nutritionRemaining'),
                    widget.targetCalories == null || calories == null
                        ? '—'
                        : '${TopGymDisplayFormat.number((widget.targetCalories! - calories).round())} kcal',
                    _over(calories, widget.targetCalories)
                        ? scheme.error
                        : scheme.primary,
                  ),
                  _summaryPill(
                    t('nutritionProtein'),
                    '${TopGymDisplayFormat.number(_sum((value) => value.proteinGrams)?.round())} / ${TopGymDisplayFormat.number(widget.targetProtein?.round())} g',
                    scheme.primary,
                  ),
                  _summaryPill(
                    t('nutritionCarbs'),
                    '${TopGymDisplayFormat.number(_sum((value) => value.carbsGrams)?.round())} / ${TopGymDisplayFormat.number(widget.targetCarbs?.round())} g',
                    scheme.secondary,
                  ),
                  _summaryPill(
                    t('nutritionFat'),
                    '${TopGymDisplayFormat.number(_sum((value) => value.fatGrams)?.round())} / ${TopGymDisplayFormat.number(widget.targetFat?.round())} g',
                    scheme.tertiary,
                  ),
                  _summaryPill(
                    t('nutritionMealCount'),
                    TopGymDisplayFormat.number(_meals.length),
                    scheme.onSurfaceVariant,
                  ),
                  _summaryPill(
                    t('programFoodCount'),
                    TopGymDisplayFormat.number(
                      _meals.fold<int>(
                        0,
                        (sum, meal) => sum + meal.items.length,
                      ),
                    ),
                    scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ],
            if (!expanded)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 4),
                child: Row(
                  children: [
                    _summaryMacroProgress(
                      label: t('nutritionProtein'),
                      actual: _sum((value) => value.proteinGrams),
                      target: widget.targetProtein,
                      color: scheme.primary,
                      id: 'protein',
                    ),
                    _summaryMacroProgress(
                      label: t('nutritionCarbs'),
                      actual: _sum((value) => value.carbsGrams),
                      target: widget.targetCarbs,
                      color: scheme.secondary,
                      id: 'carbs',
                    ),
                    _summaryMacroProgress(
                      label: t('nutritionFat'),
                      actual: _sum((value) => value.fatGrams),
                      target: widget.targetFat,
                      color: scheme.tertiary,
                      id: 'fat',
                    ),
                  ],
                ),
              ),
            if (expanded) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  minHeight: 6,
                  value:
                      widget.targetCalories == null ||
                          widget.targetCalories! <= 0 ||
                          calories == null
                      ? 0
                      : (calories / widget.targetCalories!).clamp(0, 1),
                  backgroundColor: scheme.surfaceContainerHighest,
                  color: _over(calories, widget.targetCalories)
                      ? scheme.error
                      : scheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _macroProgress(
                    t('nutritionProtein'),
                    _sum((value) => value.proteinGrams),
                    widget.targetProtein,
                    scheme.primary,
                    'g',
                  ),
                  _macroProgress(
                    t('nutritionCarbs'),
                    _sum((value) => value.carbsGrams),
                    widget.targetCarbs,
                    scheme.secondary,
                    'g',
                  ),
                  _macroProgress(
                    t('nutritionFat'),
                    _sum((value) => value.fatGrams),
                    widget.targetFat,
                    scheme.tertiary,
                    'g',
                  ),
                  _smallStat(
                    t('nutritionRemaining'),
                    widget.targetCalories == null || calories == null
                        ? '—'
                        : '${TopGymDisplayFormat.number((widget.targetCalories! - calories).round())} kcal',
                  ),
                  _smallStat(
                    t('nutritionMealCount'),
                    TopGymDisplayFormat.number(_meals.length),
                  ),
                  _smallStat(
                    t('programFoodCount'),
                    TopGymDisplayFormat.number(
                      _meals.fold<int>(
                        0,
                        (sum, meal) => sum + meal.items.length,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  bool _over(double? actual, double? target) =>
      actual != null && target != null && actual > target + .01;

  double? _progress(double? actual, double? target) =>
      actual == null || target == null || target <= 0
      ? null
      : (actual / target).clamp(0, 1).toDouble();

  Widget _summaryMacroProgress({
    required String label,
    required double? actual,
    required double? target,
    required Color color,
    required String id,
  }) {
    final progress = actual == null || target == null || target <= 0
        ? 0.0
        : (actual / target).clamp(0, 1).toDouble();
    return Expanded(
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 3),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                key: ValueKey('nutrition-progress-$id'),
                minHeight: 3,
                value: progress,
                backgroundColor: color.withValues(alpha: .12),
                color: _over(actual, target)
                    ? Theme.of(context).colorScheme.error
                    : color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryPill(String label, String value, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$label  ', style: Theme.of(context).textTheme.labelSmall),
        Text(
          value,
          textDirection: TextDirection.ltr,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );

  Widget _macroProgress(
    String label,
    double? actual,
    double? target,
    Color color,
    String unit,
  ) => _smallStat(
    label,
    '${TopGymDisplayFormat.number(actual?.round())} / ${TopGymDisplayFormat.number(target?.round())} $unit',
    color: _over(actual, target) ? Theme.of(context).colorScheme.error : color,
  );

  Widget _smallStat(String label, String value, {Color? color}) => Container(
    constraints: const BoxConstraints(minWidth: 116),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: (color ?? Theme.of(context).colorScheme.onSurfaceVariant)
          .withValues(alpha: .07),
      borderRadius: BorderRadius.circular(11),
    ),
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
          textDirection: TextDirection.ltr,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    ),
  );

  Widget _toolbar() => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(16, 2, 16, 8),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<_MealViewMode>(
          key: const ValueKey('nutrition-meal-view-mode'),
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: _MealViewMode.focus,
              icon: const Icon(Icons.center_focus_strong_rounded, size: 17),
              label: Text(t('nutritionFocusMode')),
            ),
            ButtonSegment(
              value: _MealViewMode.all,
              icon: const Icon(Icons.view_agenda_outlined, size: 17),
              label: Text(t('nutritionAllMealsMode')),
            ),
            ButtonSegment(
              value: _MealViewMode.compact,
              icon: const Icon(Icons.view_list_rounded, size: 17),
              label: Text(t('nutritionCompactMode')),
            ),
          ],
          selected: {_viewMode},
          onSelectionChanged: (values) =>
              setState(() => _viewMode = values.first),
        ),
        _guideTarget(
          'program.nutrition.meal.add',
          FilledButton.tonalIcon(
            key: const ValueKey('nutrition-add-meal'),
            onPressed: () => _addMeal(),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(t('nutritionMealAdd')),
          ),
        ),
        IconButton.outlined(
          key: const ValueKey('nutrition-undo'),
          tooltip: t('programUndo'),
          onPressed: _undo.isEmpty ? null : _undoLast,
          icon: const Icon(Icons.undo_rounded),
        ),
        IconButton.outlined(
          key: const ValueKey('nutrition-redo'),
          tooltip: t('programRedo'),
          onPressed: _redo.isEmpty ? null : _redoLast,
          icon: const Icon(Icons.redo_rounded),
        ),
        if (_meals.isNotEmpty)
          IconButton.outlined(
            tooltip: _allMealsExpanded
                ? t('nutritionCollapseAll')
                : t('nutritionExpandAll'),
            onPressed: () => setState(() {
              _allMealsExpanded = !_allMealsExpanded;
              if (_allMealsExpanded) {
                _collapsedMeals.clear();
              } else {
                _collapsedMeals.addAll([
                  for (var i = 0; i < _meals.length; i++) _mealId(_meals[i], i),
                ]);
              }
            }),
            icon: Icon(
              _allMealsExpanded
                  ? Icons.unfold_less_rounded
                  : Icons.unfold_more_rounded,
            ),
          ),
        if (widget.canViewFoods)
          IconButton.outlined(
            key: const ValueKey('nutrition-library-toggle'),
            tooltip: t(
              _showLibrary ? 'nutritionHideLibrary' : 'nutritionShowLibrary',
            ),
            onPressed: () => setState(() => _showLibrary = !_showLibrary),
            icon: Icon(
              _showLibrary ? Icons.menu_open_rounded : Icons.menu_rounded,
            ),
          ),
        IconButton.outlined(
          key: const ValueKey('nutrition-meal-navigation-toggle'),
          tooltip: t(
            _mealNavigationVisible
                ? 'nutritionHideMealNavigation'
                : 'nutritionShowMealNavigation',
          ),
          onPressed: () =>
              setState(() => _mealNavigationVisible = !_mealNavigationVisible),
          icon: Icon(
            _mealNavigationVisible
                ? Icons.view_sidebar_outlined
                : Icons.view_sidebar_rounded,
          ),
        ),
        if (widget.canViewFoods)
          IconButton.outlined(
            key: const ValueKey('nutrition-library-expand-mode'),
            tooltip: t(
              _libraryExpanded
                  ? 'nutritionRestoreLibraryWidth'
                  : 'nutritionExpandLibrary',
            ),
            onPressed: () {
              setState(() {
                _libraryExpanded = !_libraryExpanded;
                _libraryWidthFraction = _libraryExpanded ? .45 : .30;
              });
              _persistPanelPreferences();
            },
            icon: Icon(
              _libraryExpanded
                  ? Icons.close_fullscreen_rounded
                  : Icons.open_in_full_rounded,
            ),
          ),
        IconButton.outlined(
          key: const ValueKey('nutrition-reset-panel-sizes'),
          tooltip: t('nutritionRestoreWorkspaceLayout'),
          onPressed: _resetPanelSizes,
          icon: const Icon(Icons.reset_tv_rounded),
        ),
        if (_selectedItemIds.isNotEmpty)
          Chip(
            label: Text(
              '${t('nutritionSelectedItems')}: ${TopGymDisplayFormat.number(_selectedItemIds.length)}',
            ),
          ),
        if (_selectedItemIds.isNotEmpty)
          PopupMenuButton<String>(
            tooltip: t('nutritionMoveSelected'),
            onSelected: (targetId) => _bulkMove(targetId),
            itemBuilder: (context) => [
              for (var index = 0; index < _meals.length; index++)
                PopupMenuItem(
                  value: _mealId(_meals[index], index),
                  child: Text(
                    '${t('nutritionMoveSelected')} · ${_meals[index].name}',
                  ),
                ),
            ],
            child: OutlinedButton.icon(
              onPressed: null,
              icon: const Icon(Icons.drive_file_move_outlined),
              label: Text(t('nutritionMoveSelected')),
            ),
          ),
      ],
    ),
  );

  void _bulkMove(String targetMealId) {
    if (_selectedItemIds.isEmpty) return;
    final next = [..._meals];
    final moving = <NutritionFoodItemPlan>[];
    for (var mealIndex = 0; mealIndex < next.length; mealIndex++) {
      final meal = next[mealIndex];
      final kept = <NutritionFoodItemPlan>[];
      for (final item in meal.items) {
        if (_selectedItemIds.contains(item.itemId)) {
          moving.add(item);
        } else {
          kept.add(item);
        }
      }
      next[mealIndex] = meal.copyWith(items: kept);
    }
    final targetIndex = next.indexWhere((meal) => meal.id == targetMealId);
    if (targetIndex < 0 || moving.isEmpty) return;
    next[targetIndex] = next[targetIndex].copyWith(
      items: [...next[targetIndex].items, ...moving],
    );
    if (_wouldExceedCalories(next)) return;
    _selectedItemIds.clear();
    _commit(next, selectedIndex: targetIndex);
  }

  Widget _mealNavigation() => ProgramPanel(
    key: const ValueKey('nutrition-meal-index-panel'),
    title: t('nutritionMealPlan'),
    padding: const EdgeInsets.all(10),
    expandChild: true,
    trailing: Wrap(
      spacing: 4,
      children: [
        if (widget.canSaveTemplates && _meals.isNotEmpty)
          Tooltip(
            message: t('nutritionMealTemplateSave'),
            child: IconButton(
              onPressed: () => _saveTemplate(_selected),
              tooltip: t('nutritionMealTemplateSave'),
              icon: const Icon(Icons.bookmark_add_outlined),
            ),
          ),
      ],
    ),
    child: Column(
      children: [
        if (_meals.isEmpty)
          Expanded(
            child: _empty(
              t('nutritionNoMealsYet'),
              Icons.restaurant_menu_outlined,
            ),
          )
        else
          Expanded(
            child: _guideTarget(
              'program.nutrition.meal.order',
              ReorderableListView.builder(
                key: const ValueKey('nutrition-meal-order-list'),
                buildDefaultDragHandles: false,
                scrollController: _mealScrollController,
                itemCount: _meals.length,
                onReorderItem: _reorderMeals,
                itemBuilder: (context, index) => _mealNavItem(index),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _mealNavItem(int index) {
    final meal = _meals[index];
    final selected = index == _selected;
    final id = _mealId(meal, index);
    final calories = _mealSum(meal, (value) => value.calories);
    return DragTarget<_FoodDrag>(
      key: ValueKey('nutrition-meal-row-${meal.id ?? index}'),
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => _addFood(details.data.food, index),
      builder: (context, candidate, rejected) => DragTarget<_ExistingItemDrag>(
        onWillAcceptWithDetails: (details) => details.data.mealId != id,
        onAcceptWithDetails: (details) => _moveFood(details.data.itemId, id),
        builder: (context, moving, _) => AnimatedContainer(
          duration: _motion,
          margin: const EdgeInsets.only(bottom: 5),
          decoration: BoxDecoration(
            color: candidate.isNotEmpty || moving.isNotEmpty
                ? Theme.of(
                    context,
                  ).colorScheme.primaryContainer.withValues(alpha: .45)
                : selected
                ? Theme.of(
                    context,
                  ).colorScheme.primaryContainer.withValues(alpha: .34)
                : Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: candidate.isNotEmpty || moving.isNotEmpty || selected
                  ? Theme.of(context).colorScheme.primary.withValues(alpha: .7)
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: ListTile(
              dense: true,
              contentPadding: const EdgeInsetsDirectional.only(
                start: 4,
                end: 4,
              ),
              leading: ReorderableDragStartListener(
                index: index,
                child: Icon(
                  Icons.drag_indicator_rounded,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              title: Text(
                meal.name.trim().isEmpty ? t('nutritionMealName') : meal.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
              subtitle: Text(
                '${TopGymDisplayFormat.number(meal.items.length)} · ${TopGymDisplayFormat.number(calories?.round())} kcal${meal.time == null ? '' : ' · ${meal.time}'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              selected: selected,
              onTap: () => _selectMeal(index),
              trailing: PopupMenuButton<String>(
                tooltip: t('nutritionMealActions'),
                onSelected: (action) => switch (action) {
                  'above' => _addMeal(index: index),
                  'below' => _addMeal(index: index + 1),
                  'duplicate' => _duplicateMeal(index),
                  'up' => _moveMealBy(index, -1),
                  'down' => _moveMealBy(index, 1),
                  'clear' => _clearMeal(index),
                  'time' => _chooseMealTime(index),
                  'template' => _saveTemplate(index),
                  'delete' => _deleteMeal(index),
                  'merge' => _showMergeTarget(index),
                  _ => null,
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'above',
                    child: Text(t('nutritionMealAddAbove')),
                  ),
                  PopupMenuItem(
                    value: 'below',
                    child: Text(t('nutritionMealAddBelow')),
                  ),
                  PopupMenuItem(
                    value: 'duplicate',
                    child: Text(t('programCopy')),
                  ),
                  PopupMenuItem(
                    value: 'up',
                    enabled: index > 0,
                    child: Text(t('programMoveUp')),
                  ),
                  PopupMenuItem(
                    value: 'down',
                    enabled: index < _meals.length - 1,
                    child: Text(t('programMoveDown')),
                  ),
                  PopupMenuItem(
                    value: 'time',
                    child: Text(t('nutritionMealTiming')),
                  ),
                  PopupMenuItem(
                    value: 'clear',
                    child: Text(t('nutritionMealClear')),
                  ),
                  PopupMenuItem(
                    value: 'merge',
                    enabled: _meals.length > 1,
                    child: Text(t('nutritionMealMerge')),
                  ),
                  if (widget.canSaveTemplates)
                    PopupMenuItem(
                      value: 'template',
                      child: Text(t('nutritionMealTemplateSave')),
                    ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(t('programRemove')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showMergeTarget(int sourceIndex) async {
    final target = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(t('nutritionMealMerge')),
        children: [
          for (var index = 0; index < _meals.length; index++)
            if (index != sourceIndex)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, index),
                child: Text(_meals[index].name),
              ),
        ],
      ),
    );
    if (target != null) _mergeMeal(sourceIndex, target);
  }

  Widget _editorPanel({bool compact = false}) {
    final Widget child;
    if (_meals.isEmpty) {
      child = ProgramPanel(
        key: const ValueKey('nutrition-selected-meal-panel'),
        title: t('nutritionMealPlan'),
        child: _empty(
          t('nutritionCreateFirstMeal'),
          Icons.add_circle_outline_rounded,
          action: FilledButton.icon(
            onPressed: () => _addMeal(),
            icon: const Icon(Icons.add_rounded),
            label: Text(t('nutritionMealAdd')),
          ),
        ),
      );
    } else if (_viewMode == _MealViewMode.compact && !compact) {
      child = _compactMealList();
    } else if (_viewMode == _MealViewMode.all && !compact) {
      child = _allMealCanvas();
    } else {
      child = _mealComposer(_selected);
    }
    final panelContent =
        _meals.isNotEmpty && _viewMode == _MealViewMode.focus && !compact
        ? SingleChildScrollView(
            key: const ValueKey('nutrition-meals-scroll'),
            child: child,
          )
        : child;
    return DragTarget<ProgramTemplateRecord>(
      key: const ValueKey('nutrition-meal-template-drop-target'),
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => _insertMealTemplate(details.data),
      builder: (context, candidates, _) => AnimatedContainer(
        duration: _motion,
        decoration: candidates.isEmpty
            ? null
            : BoxDecoration(
                border: Border.all(
                  color: Theme.of(context).colorScheme.primary,
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
        child: panelContent,
      ),
    );
  }

  Widget _compactMealList() => ProgramPanel(
    key: const ValueKey('nutrition-meal-compact-list'),
    title: t('nutritionCompactMode'),
    padding: const EdgeInsets.all(10),
    expandChild: true,
    child: ListView.separated(
      itemCount: _meals.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final meal = _meals[index];
        return ListTile(
          key: ValueKey('nutrition-compact-meal-${_mealId(meal, index)}'),
          dense: true,
          title: Text(meal.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${TopGymDisplayFormat.number(meal.items.length)} · ${TopGymDisplayFormat.number(_mealSum(meal, (value) => value.calories)?.round())} kcal${meal.time == null ? '' : ' · ${meal.time}'}',
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _selectMeal(index),
        );
      },
    ),
  );

  Widget _allMealCanvas() => ProgramPanel(
    key: const ValueKey('nutrition-meal-all-canvas'),
    title: t('nutritionAllMealsMode'),
    padding: const EdgeInsets.all(10),
    expandChild: true,
    child: ListView.builder(
      key: const ValueKey('nutrition-all-meals-scroll'),
      itemCount: _meals.length,
      itemBuilder: (context, index) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: _mealComposer(index, compact: true),
      ),
    ),
  );

  Widget _mealComposer(int index, {bool compact = false}) {
    final meal = _meals[index];
    final id = _mealId(meal, index);
    final isCollapsed = _collapsedMeals.contains(id);
    final scheme = Theme.of(context).colorScheme;
    final totals = [
      _mealSum(meal, (value) => value.calories),
      _mealSum(meal, (value) => value.proteinGrams),
      _mealSum(meal, (value) => value.carbsGrams),
      _mealSum(meal, (value) => value.fatGrams),
    ];
    return DragTarget<_FoodDrag>(
      key: ValueKey('nutrition-selected-meal-panel-$id'),
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => _addFood(details.data.food, index),
      builder: (context, candidate, _) => DragTarget<_ExistingItemDrag>(
        onWillAcceptWithDetails: (details) => details.data.mealId != id,
        onAcceptWithDetails: (details) => _moveFood(details.data.itemId, id),
        builder: (context, moving, _) => AnimatedContainer(
          duration: _motion,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: candidate.isNotEmpty || moving.isNotEmpty
                  ? scheme.primary
                  : scheme.outlineVariant,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    key: ValueKey('nutrition-meal-collapse-$id'),
                    tooltip: isCollapsed
                        ? t('programExpand')
                        : t('programCollapse'),
                    onPressed: () => setState(
                      () => isCollapsed
                          ? _collapsedMeals.remove(id)
                          : _collapsedMeals.add(id),
                    ),
                    icon: Icon(
                      isCollapsed
                          ? Icons.expand_more_rounded
                          : Icons.expand_less_rounded,
                    ),
                  ),
                  Expanded(
                    child: TextFormField(
                      key: ValueKey('nutrition-meal-name-$index'),
                      initialValue: meal.name,
                      decoration: InputDecoration(
                        labelText: t('nutritionMealName'),
                        isDense: true,
                        prefixIcon: const Icon(Icons.edit_note_rounded),
                      ),
                      onChanged: (value) => _renameMeal(index, value),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => _chooseMealTime(index),
                    icon: const Icon(Icons.schedule_rounded, size: 17),
                    label: Text(meal.time ?? t('nutritionMealTiming')),
                  ),
                  if (widget.canViewFoods) ...[
                    const SizedBox(width: 6),
                    FilledButton.tonalIcon(
                      key: ValueKey('nutrition-add-food-$index'),
                      onPressed: () => _showLibraryForMeal(index),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(t('nutritionFoodAdd')),
                    ),
                  ],
                  if (!compact)
                    PopupMenuButton<String>(
                      tooltip: t('nutritionMealActions'),
                      onSelected: (action) => switch (action) {
                        'above' => _addMeal(index: index),
                        'below' => _addMeal(index: index + 1),
                        'duplicate' => _duplicateMeal(index),
                        'clear' => _clearMeal(index),
                        'time' => _chooseMealTime(index),
                        'template' => _saveTemplate(index),
                        'delete' => _deleteMeal(index),
                        'merge' => _showMergeTarget(index),
                        _ => null,
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: 'above',
                          child: Text(t('nutritionMealAddAbove')),
                        ),
                        PopupMenuItem(
                          value: 'below',
                          child: Text(t('nutritionMealAddBelow')),
                        ),
                        PopupMenuItem(
                          value: 'duplicate',
                          child: Text(t('programCopy')),
                        ),
                        PopupMenuItem(
                          value: 'clear',
                          child: Text(t('nutritionMealClear')),
                        ),
                        PopupMenuItem(
                          value: 'merge',
                          enabled: _meals.length > 1,
                          child: Text(t('nutritionMealMerge')),
                        ),
                        if (widget.canSaveTemplates)
                          PopupMenuItem(
                            value: 'template',
                            child: Text(t('nutritionMealTemplateSave')),
                          ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(t('programRemove')),
                        ),
                      ],
                    ),
                ],
              ),
              if (!isCollapsed) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _mealMetric(
                      t('programFoodCount'),
                      TopGymDisplayFormat.number(meal.items.length),
                      scheme.primary,
                    ),
                    _mealMetric(
                      'kcal',
                      TopGymDisplayFormat.number(totals[0]?.round()),
                      scheme.primary,
                    ),
                    _mealMetric(
                      'P',
                      '${TopGymDisplayFormat.number(totals[1]?.round())} g',
                      scheme.primary,
                    ),
                    _mealMetric(
                      'C',
                      '${TopGymDisplayFormat.number(totals[2]?.round())} g',
                      scheme.secondary,
                    ),
                    _mealMetric(
                      'F',
                      '${TopGymDisplayFormat.number(totals[3]?.round())} g',
                      scheme.tertiary,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (meal.items.isEmpty)
                  Container(
                    key: const ValueKey('nutrition-selected-meal-empty'),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.restaurant_outlined,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 6),
                        Text(t('nutritionEmptyMealHint')),
                      ],
                    ),
                  )
                else if (index == _selected)
                  _guideTarget(
                    'program.nutrition.food.order',
                    ReorderableListView.builder(
                      key: ValueKey('nutrition-food-order-$id'),
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      buildDefaultDragHandles: false,
                      itemCount: meal.items.length,
                      onReorderItem: (oldIndex, newIndex) =>
                          _reorderFoods(index, oldIndex, newIndex),
                      itemBuilder: (context, itemIndex) =>
                          _foodItem(index, itemIndex, meal.items[itemIndex]),
                    ),
                  )
                else
                  ReorderableListView.builder(
                    key: ValueKey('nutrition-food-order-$id'),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    itemCount: meal.items.length,
                    onReorderItem: (oldIndex, newIndex) =>
                        _reorderFoods(index, oldIndex, newIndex),
                    itemBuilder: (context, itemIndex) =>
                        _foodItem(index, itemIndex, meal.items[itemIndex]),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _mealMetric(String label, String value, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .09),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Text(
      '$label  $value',
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: color,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Widget _foodItem(int mealIndex, int itemIndex, NutritionFoodItemPlan item) {
    final id = _itemId(item, mealIndex, itemIndex);
    final n = item.nutrition;
    final scheme = Theme.of(context).colorScheme;
    final canUseGrams =
        item.servingSize != null &&
        const {
          'g',
          'gm',
          'gram',
          'grams',
        }.contains(item.servingUnit?.trim().toLowerCase());
    return LongPressDraggable<_ExistingItemDrag>(
      key: ValueKey('nutrition-food-row-$id'),
      data: _ExistingItemDrag(id, _mealId(_meals[mealIndex], mealIndex)),
      feedback: Material(
        color: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: _foodCard(item, n, scheme, compact: true),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: .28,
        child: _foodCard(item, n, scheme, compact: true),
      ),
      child: _foodCard(
        item,
        n,
        scheme,
        mealIndex: mealIndex,
        itemIndex: itemIndex,
        canUseGrams: canUseGrams,
      ),
    );
  }

  Widget _foodCard(
    NutritionFoodItemPlan item,
    FoodNutritionForQuantity n,
    ColorScheme scheme, {
    int? mealIndex,
    int? itemIndex,
    bool canUseGrams = false,
    bool compact = false,
  }) {
    final id = mealIndex == null || itemIndex == null
        ? item.itemId ?? ''
        : _itemId(item, mealIndex, itemIndex);
    final selected = _selectedItemIds.contains(id);
    final title = widget.isEnglish ? item.nameEn ?? item.nameAr : item.nameAr;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 6, 8),
      decoration: BoxDecoration(
        color: selected
            ? scheme.primaryContainer.withValues(alpha: .25)
            : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: selected
              ? scheme.primary.withValues(alpha: .7)
              : scheme.outlineVariant.withValues(alpha: .65),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Keep the editable controls on one compact row when the center
          // panel has room; stack only on genuinely narrow layouts.
          final narrow = compact || constraints.maxWidth < 500;
          final leading = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              itemIndex == null
                  ? Icon(
                      Icons.drag_indicator_rounded,
                      color: scheme.onSurfaceVariant,
                      size: 20,
                    )
                  : ReorderableDragStartListener(
                      index: itemIndex,
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        color: scheme.onSurfaceVariant,
                        size: 20,
                      ),
                    ),
              Checkbox(
                visualDensity: VisualDensity.compact,
                value: selected,
                onChanged: mealIndex == null
                    ? null
                    : (value) => setState(
                        () => value == true
                            ? _selectedItemIds.add(id)
                            : _selectedItemIds.remove(id),
                      ),
              ),
              TrainingLibraryImage(
                path: item.imagePath,
                width: 40,
                height: 40,
                borderRadius: 10,
              ),
            ],
          );
          final details = Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  '${TopGymDisplayFormat.number(n.calories?.round())} kcal · P ${TopGymDisplayFormat.number(n.proteinGrams?.round())} · C ${TopGymDisplayFormat.number(n.carbsGrams?.round())} · F ${TopGymDisplayFormat.number(n.fatGrams?.round())} g',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (item.alternatives.isNotEmpty)
                  Text(
                    '${t('nutritionFoodAlternative')}: ${item.alternatives.map((alt) => widget.isEnglish ? alt.nameEn ?? alt.nameAr : alt.nameAr).join(' · ')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(
                      context,
                    ).textTheme.labelSmall?.copyWith(color: scheme.secondary),
                  ),
              ],
            ),
          );
          final quantityInput = _NutritionQuantityInput(
            key: ValueKey(
              'nutrition-quantity-$mealIndex-${item.foodId ?? item.nameAr}-$itemIndex',
            ),
            quantity: item.quantity,
            label: t('nutritionFoodQuantity'),
            decreaseTooltip: t('programDecrease'),
            increaseTooltip: t('programIncrease'),
            onCommit: (value) => _changeQuantity(id, value),
            onDecrease: () =>
                _changeQuantity(id, (item.quantity - 1).clamp(.1, 100000)),
            onIncrease: () => _changeQuantity(id, item.quantity + 1),
          );
          final quantity = compact || itemIndex == null
              ? const SizedBox.shrink()
              : SizedBox(
                  width: canUseGrams ? 212 : 138,
                  child: Row(
                    children: [
                      Expanded(
                        child: itemIndex == 0 && mealIndex == _selected
                            ? _guideTarget(
                                'program.nutrition.food.quantity',
                                quantityInput,
                              )
                            : quantityInput,
                      ),
                      if (canUseGrams) ...[
                        const SizedBox(width: 4),
                        PopupMenuButton<String>(
                          tooltip: t('nutritionServing'),
                          padding: EdgeInsets.zero,
                          onSelected: (value) => _changeUnit(id, value),
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'serving',
                              child: Text(t('nutritionServing')),
                            ),
                            PopupMenuItem(
                              value: 'g',
                              child: Text(t('nutritionFoodUnitGrams')),
                            ),
                          ],
                          child: SizedBox(
                            width: 64,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    item.quantityUnit == 'g'
                                        ? t('nutritionFoodUnitGrams')
                                        : t('nutritionServing'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelSmall,
                                  ),
                                ),
                                const Icon(Icons.arrow_drop_down_rounded),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
          final actions = Wrap(
            spacing: 0,
            children: [
              if (mealIndex != null && itemIndex != null)
                IconButton(
                  tooltip: _alternativeTargetItemId == id
                      ? t('nutritionCancelAlternative')
                      : t('nutritionFoodAlternativeAdd'),
                  onPressed: () => setState(
                    () => _alternativeTargetItemId =
                        _alternativeTargetItemId == id ? null : id,
                  ),
                  icon: Icon(
                    _alternativeTargetItemId == id
                        ? Icons.close_rounded
                        : Icons.swap_horiz_rounded,
                  ),
                ),
              if (mealIndex != null)
                PopupMenuButton<String>(
                  tooltip: t('nutritionFoodActions'),
                  onSelected: (action) {
                    if (action == 'delete') {
                      _deleteFood(id);
                    } else if (action == 'up') {
                      _moveFoodBy(id, -1);
                    } else if (action == 'down') {
                      _moveFoodBy(id, 1);
                    } else if (action == 'duplicate') {
                      _duplicateFood(id);
                    } else if (action.startsWith('move:')) {
                      _moveFood(id, action.substring(5));
                    } else if (action.startsWith('copy:')) {
                      _moveFood(id, action.substring(5), copy: true);
                    } else if (action == 'alternative') {
                      setState(() => _alternativeTargetItemId = id);
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'up',
                      enabled: itemIndex != null && itemIndex > 0,
                      child: Text(t('programMoveUp')),
                    ),
                    PopupMenuItem(
                      value: 'down',
                      enabled:
                          itemIndex != null &&
                          itemIndex < _meals[mealIndex].items.length - 1,
                      child: Text(t('programMoveDown')),
                    ),
                    PopupMenuItem(
                      value: 'alternative',
                      child: Text(t('nutritionFoodAlternativeAdd')),
                    ),
                    PopupMenuItem(
                      value: 'duplicate',
                      child: Text(t('nutritionDuplicateFood')),
                    ),
                    for (var index = 0; index < _meals.length; index++)
                      if (_mealId(_meals[index], index) !=
                          _mealId(_meals[mealIndex], mealIndex)) ...[
                        PopupMenuItem(
                          value: 'move:${_mealId(_meals[index], index)}',
                          child: Text(
                            '${t('nutritionFoodMoveTo')} ${_meals[index].name}',
                          ),
                        ),
                        PopupMenuItem(
                          value: 'copy:${_mealId(_meals[index], index)}',
                          child: Text(
                            '${t('nutritionFoodCopyTo')} ${_meals[index].name}',
                          ),
                        ),
                      ],
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(t('programRemove')),
                    ),
                  ],
                ),
            ],
          );
          return narrow
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        leading,
                        const SizedBox(width: 6),
                        details,
                        actions,
                      ],
                    ),
                    if (!compact)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: 8,
                          top: 6,
                        ),
                        child: quantity,
                      ),
                  ],
                )
              : Row(
                  children: [
                    leading,
                    const SizedBox(width: 8),
                    details,
                    const SizedBox(width: 8),
                    quantity,
                    actions,
                  ],
                );
        },
      ),
    );
  }

  Widget _mealTemplateShelf() => Material(
    color: Theme.of(context).colorScheme.surface,
    child: ExpansionTile(
      key: const ValueKey('nutrition-meal-template-shelf'),
      tilePadding: EdgeInsets.zero,
      title: Text(t('nutritionMealTemplates')),
      leading: const Icon(Icons.bookmarks_outlined),
      children: [
        SizedBox(
          height: 132,
          child: _loadingTemplates
              ? const Center(child: CircularProgressIndicator())
              : _mealTemplates.isEmpty
              ? _empty(t('programNoTemplates'), Icons.bookmark_border_rounded)
              : ListView.builder(
                  itemCount: _mealTemplates.length,
                  itemBuilder: (context, index) {
                    final template = _mealTemplates[index];
                    final raw = template.payload['meal'];
                    final count = raw is Map && raw['items'] is List
                        ? (raw['items'] as List).length
                        : 0;
                    return LongPressDraggable<ProgramTemplateRecord>(
                      data: template,
                      feedback: Material(
                        color: Colors.transparent,
                        child: Chip(label: Text(template.row.title)),
                      ),
                      child: ListTile(
                        dense: true,
                        leading: const Icon(
                          Icons.restaurant_menu_rounded,
                          size: 18,
                        ),
                        title: Text(
                          template.row.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${TopGymDisplayFormat.number(count)} ${t('programFoodCount')}',
                        ),
                        trailing: const Icon(
                          Icons.add_circle_outline_rounded,
                          size: 18,
                        ),
                        onTap: () => _insertMealTemplate(template),
                      ),
                    );
                  },
                ),
        ),
      ],
    ),
  );

  Widget _foodShelfChip(_FoodShelf value, String label, {IconData? icon}) =>
      Padding(
        padding: const EdgeInsetsDirectional.only(end: 5),
        child: ChoiceChip(
          key: ValueKey('nutrition-food-shelf-${value.name}'),
          avatar: icon == null ? null : Icon(icon, size: 16),
          label: Text(label),
          selected: _shelf == value,
          onSelected: (_) => setState(() => _shelf = value),
          visualDensity: VisualDensity.compact,
        ),
      );

  Widget _foodLibrary(int mealIndex) {
    if (!widget.canViewFoods) {
      return ProgramPanel(
        title: t('nutritionLibraryTitle'),
        child: _empty(
          t('programNoCatalogPermission'),
          Icons.lock_outline_rounded,
        ),
      );
    }
    final categories =
        _catalog
            .map((food) => food.category)
            .whereType<String>()
            .where((value) => value.trim().isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final foods = _visibleFoods;
    return ProgramPanel(
      key: const ValueKey('nutrition-food-library'),
      title: t('nutritionLibraryTitle'),
      padding: const EdgeInsets.all(10),
      expandChild: true,
      trailing: Wrap(
        spacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            TopGymDisplayFormat.number(foods.length),
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          IconButton(
            key: const ValueKey('nutrition-food-grid-view'),
            tooltip: t('nutritionLibraryGridView'),
            visualDensity: VisualDensity.compact,
            onPressed: () =>
                setState(() => _foodLibraryView = _FoodLibraryView.grid),
            isSelected: _foodLibraryView == _FoodLibraryView.grid,
            icon: const Icon(Icons.grid_view_rounded, size: 18),
          ),
          IconButton(
            key: const ValueKey('nutrition-food-list-view'),
            tooltip: t('nutritionLibraryListView'),
            visualDensity: VisualDensity.compact,
            onPressed: () =>
                setState(() => _foodLibraryView = _FoodLibraryView.list),
            isSelected: _foodLibraryView == _FoodLibraryView.list,
            icon: const Icon(Icons.view_list_rounded, size: 18),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact =
              constraints.maxHeight < 270 || constraints.maxWidth < 320;
          return Column(
            children: [
              TextField(
                key: const ValueKey('nutrition-food-library-search'),
                controller: _foodSearch,
                focusNode: _searchFocus,
                onChanged: _searchFoods,
                decoration: InputDecoration(
                  labelText: t('nutritionLibrarySearch'),
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _foodSearch.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: t('programClear'),
                          onPressed: () {
                            _foodSearch.clear();
                            _searchFoods('');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 6),
              if (compact)
                Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  children: [
                    _compactShelfMenu(),
                    if (categories.isNotEmpty) _compactCategoryMenu(categories),
                    if (widget.canViewTemplates && _mealTemplates.isNotEmpty)
                      _compactMealTemplateMenu(),
                    if (_selectedFoodIds.isNotEmpty)
                      IconButton.filledTonal(
                        tooltip:
                            '${t('nutritionFoodBatchAdd')} (${TopGymDisplayFormat.number(_selectedFoodIds.length)})',
                        visualDensity: VisualDensity.compact,
                        onPressed: _addSelectedFoods,
                        icon: const Icon(Icons.playlist_add_rounded),
                      ),
                  ],
                )
              else ...[
                Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  children: [
                    _foodShelfChip(_FoodShelf.all, t('programAll')),
                    _foodShelfChip(
                      _FoodShelf.favorites,
                      t('nutritionFavorites'),
                      icon: Icons.star_outline_rounded,
                    ),
                    _foodShelfChip(
                      _FoodShelf.recent,
                      t('nutritionRecent'),
                      icon: Icons.history_rounded,
                    ),
                    _foodShelfChip(
                      _FoodShelf.frequent,
                      t('nutritionFrequent'),
                      icon: Icons.trending_up_rounded,
                    ),
                  ],
                ),
                if (widget.canViewTemplates) _mealTemplateShelf(),
                if (categories.isNotEmpty)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 72),
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 4,
                        runSpacing: 2,
                        children: [
                          ChoiceChip(
                            label: Text(t('programAll')),
                            selected: _category == null,
                            onSelected: (_) => setState(() => _category = null),
                            visualDensity: VisualDensity.compact,
                          ),
                          for (final category in categories)
                            ChoiceChip(
                              label: Text(category),
                              selected: _category == category,
                              onSelected: (_) =>
                                  setState(() => _category = category),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
              if (_selectedFoodIds.isNotEmpty)
                if (!compact)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: _addSelectedFoods,
                      icon: const Icon(Icons.playlist_add_rounded),
                      label: Text(
                        '${t('nutritionFoodBatchAdd')} (${TopGymDisplayFormat.number(_selectedFoodIds.length)})',
                      ),
                    ),
                  ),
              Expanded(
                child: _loadingFoods
                    ? const Center(child: CircularProgressIndicator())
                    : _loadError != null
                    ? _empty(
                        t('nutritionLibraryLoadError'),
                        Icons.cloud_off_outlined,
                        action: TextButton.icon(
                          onPressed: () => _loadFoods(query: _foodQuery),
                          icon: const Icon(Icons.refresh_rounded),
                          label: Text(t('programRetry')),
                        ),
                      )
                    : foods.isEmpty
                    ? _empty(
                        _shelf == _FoodShelf.favorites
                            ? t('nutritionNoFavorites')
                            : _shelf == _FoodShelf.recent
                            ? t('nutritionNoRecentFoods')
                            : _shelf == _FoodShelf.frequent
                            ? t('nutritionNoFrequentFoods')
                            : t('nutritionLibraryEmpty'),
                        Icons.search_off_rounded,
                      )
                    : _foodLibraryView == _FoodLibraryView.list
                    ? _guideTarget(
                        'program.nutrition.food.add',
                        ListView.builder(
                          key: const ValueKey('nutrition-food-library-list'),
                          controller: _libraryScrollController,
                          itemCount: foods.length,
                          itemBuilder: (context, index) =>
                              _foodLibraryItem(foods[index], mealIndex),
                        ),
                      )
                    : _guideTarget(
                        'program.nutrition.food.add',
                        GridView.builder(
                          key: const ValueKey('nutrition-food-library-grid'),
                          controller: _libraryScrollController,
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 420,
                                mainAxisExtent: 152,
                                crossAxisSpacing: 6,
                                mainAxisSpacing: 6,
                              ),
                          itemCount: foods.length,
                          itemBuilder: (context, index) =>
                              _foodLibraryItem(foods[index], mealIndex),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _compactShelfMenu() => PopupMenuButton<_FoodShelf>(
    tooltip: t('nutritionLibraryFilters'),
    onSelected: (value) => setState(() => _shelf = value),
    itemBuilder: (_) => [
      PopupMenuItem(value: _FoodShelf.all, child: Text(t('programAll'))),
      PopupMenuItem(
        value: _FoodShelf.favorites,
        child: Text(t('nutritionFavorites')),
      ),
      PopupMenuItem(
        value: _FoodShelf.recent,
        child: Text(t('nutritionRecent')),
      ),
      PopupMenuItem(
        value: _FoodShelf.frequent,
        child: Text(t('nutritionFrequent')),
      ),
    ],
    child: Chip(
      avatar: const Icon(Icons.filter_list_rounded, size: 16),
      label: Text(_foodShelfLabel(_shelf)),
      visualDensity: VisualDensity.compact,
    ),
  );

  String _foodShelfLabel(_FoodShelf shelf) => switch (shelf) {
    _FoodShelf.all => t('programAll'),
    _FoodShelf.favorites => t('nutritionFavorites'),
    _FoodShelf.recent => t('nutritionRecent'),
    _FoodShelf.frequent => t('nutritionFrequent'),
  };

  Widget _compactCategoryMenu(List<String> categories) =>
      PopupMenuButton<String>(
        tooltip: t('foodCategory'),
        onSelected: (value) =>
            setState(() => _category = value.isEmpty ? null : value),
        itemBuilder: (_) => [
          PopupMenuItem(value: '', child: Text(t('programAll'))),
          for (final category in categories)
            PopupMenuItem(value: category, child: Text(category)),
        ],
        child: Chip(
          avatar: const Icon(Icons.category_outlined, size: 16),
          label: Text(_category ?? t('foodCategory')),
          visualDensity: VisualDensity.compact,
        ),
      );

  Widget _compactMealTemplateMenu() => PopupMenuButton<ProgramTemplateRecord>(
    tooltip: t('nutritionMealTemplates'),
    onSelected: _insertMealTemplate,
    itemBuilder: (_) => [
      for (final template in _mealTemplates)
        PopupMenuItem(
          value: template,
          child: Text(template.row.title, maxLines: 1),
        ),
    ],
    child: Chip(
      avatar: const Icon(Icons.bookmarks_outlined, size: 16),
      label: Text(t('nutritionMealTemplates')),
      visualDensity: VisualDensity.compact,
    ),
  );

  Widget _foodLibraryItem(TrainingFood food, int mealIndex) {
    final selected = _selectedFoodIds.contains(food.id);
    final name = widget.isEnglish ? food.nameEn ?? food.nameAr : food.nameAr;
    final hasNutrition =
        food.calories != null ||
        food.protein != null ||
        food.carbs != null ||
        food.fat != null;
    final serving = food.servingSize == null
        ? t('nutritionServing')
        : '${food.servingSize!.toStringAsFixed(food.servingSize == food.servingSize!.roundToDouble() ? 0 : 1)} ${food.servingUnit ?? t('nutritionServing')}';
    final nutritionLine = hasNutrition
        ? '${TopGymDisplayFormat.number(food.calories?.round())} kcal  ·  P ${TopGymDisplayFormat.number(food.protein?.round())} g  ·  C ${TopGymDisplayFormat.number(food.carbs?.round())} g  ·  F ${TopGymDisplayFormat.number(food.fat?.round())} g'
        : t('nutritionFoodIncompleteWarning');
    final imageSize = _foodLibraryView == _FoodLibraryView.grid ? 54.0 : 46.0;
    final card = Card(
      key: ValueKey('nutrition-library-food-${food.id}'),
      margin: const EdgeInsets.symmetric(vertical: 3),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _addFood(food, mealIndex),
        borderRadius: BorderRadius.circular(12),
        child: _foodLibraryView == _FoodLibraryView.grid
            ? Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(9, 7, 7, 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _CatalogFoodImage(
                          repository: widget.repository,
                          foodId: food.id,
                          width: imageSize,
                          height: imageSize,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              if (food.category?.isNotEmpty == true)
                                Text(
                                  food.category!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                ),
                            ],
                          ),
                        ),
                        Checkbox(
                          visualDensity: VisualDensity.compact,
                          value: selected,
                          onChanged: (value) => setState(
                            () => value == true
                                ? _selectedFoodIds.add(food.id)
                                : _selectedFoodIds.remove(food.id),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      nutritionLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${t('nutritionServing')}: $serving',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Icon(
                          Icons.drag_indicator_rounded,
                          size: 17,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: _favorites.contains(food.id)
                              ? t('nutritionRemoveFavorite')
                              : t('nutritionAddFavorite'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(
                            () => _favorites.contains(food.id)
                                ? _favorites.remove(food.id)
                                : _favorites.add(food.id),
                          ),
                          icon: Icon(
                            _favorites.contains(food.id)
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            size: 18,
                          ),
                        ),
                        IconButton(
                          tooltip: _alternativeTargetItemId != null
                              ? t('nutritionFoodAlternativeAdd')
                              : t('nutritionFoodAdd'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _addFood(food, mealIndex),
                          icon: const Icon(
                            Icons.add_circle_outline_rounded,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(3, 3, 3, 3),
                child: Row(
                  children: [
                    Checkbox(
                      visualDensity: VisualDensity.compact,
                      value: selected,
                      onChanged: (value) => setState(
                        () => value == true
                            ? _selectedFoodIds.add(food.id)
                            : _selectedFoodIds.remove(food.id),
                      ),
                    ),
                    _CatalogFoodImage(
                      repository: widget.repository,
                      foodId: food.id,
                      width: imageSize,
                      height: imageSize,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            nutritionLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textDirection: TextDirection.ltr,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          Text(
                            '${t('nutritionServing')}: $serving',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: _favorites.contains(food.id)
                          ? t('nutritionRemoveFavorite')
                          : t('nutritionAddFavorite'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(
                        () => _favorites.contains(food.id)
                            ? _favorites.remove(food.id)
                            : _favorites.add(food.id),
                      ),
                      icon: Icon(
                        _favorites.contains(food.id)
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 18,
                      ),
                    ),
                    IconButton(
                      tooltip: t('nutritionFoodAdd'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _addFood(food, mealIndex),
                      icon: const Icon(
                        Icons.add_circle_outline_rounded,
                        size: 19,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
    return LongPressDraggable<_FoodDrag>(
      data: _FoodDrag(food),
      feedback: Material(
        color: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: _libraryTile(food, compact: true),
        ),
      ),
      childWhenDragging: Opacity(opacity: .35, child: card),
      child: card,
    );
  }

  Widget _libraryTile(TrainingFood food, {bool compact = false}) {
    final title = widget.isEnglish ? food.nameEn ?? food.nameAr : food.nameAr;
    final hasNutrition =
        food.calories != null ||
        food.protein != null ||
        food.carbs != null ||
        food.fat != null;
    return Row(
      children: [
        _CatalogFoodImage(
          repository: widget.repository,
          foodId: food.id,
          width: compact ? 30 : 42,
          height: compact ? 30 : 42,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                hasNutrition
                    ? '${TopGymDisplayFormat.number(food.calories?.round())} kcal · P ${TopGymDisplayFormat.number(food.protein?.round())} · C ${TopGymDisplayFormat.number(food.carbs?.round())} · F ${TopGymDisplayFormat.number(food.fat?.round())} g'
                    : t('nutritionFoodIncompleteWarning'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.ltr,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showLibraryForMeal(int mealIndex) {
    if (!widget.canViewFoods) return;
    setState(() {
      _showLibrary = true;
      if (MediaQuery.sizeOf(context).width < 1180) {
        _mobilePane = _MobilePane.foods;
      }
    });
    _searchFocus.requestFocus();
  }

  Widget _responsiveBody() => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final mealPanel = _mealNavigation();
      final center = _editorPanel();
      final library = _foodLibrary(_selected);
      if (width < 1024) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
              child: SegmentedButton<_MobilePane>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: _MobilePane.meals,
                    icon: const Icon(Icons.restaurant_menu_outlined),
                    label: Text(t('nutritionMealPlan')),
                  ),
                  ButtonSegment(
                    value: _MobilePane.editor,
                    icon: const Icon(Icons.edit_note_rounded),
                    label: Text(t('nutritionMealEditor')),
                  ),
                  ButtonSegment(
                    value: _MobilePane.foods,
                    icon: const Icon(Icons.search_rounded),
                    label: Text(t('nutritionLibraryTitle')),
                  ),
                ],
                selected: {_mobilePane},
                onSelectionChanged: (value) =>
                    setState(() => _mobilePane = value.first),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: switch (_mobilePane) {
                  _MobilePane.meals => mealPanel,
                  _MobilePane.editor => center,
                  _MobilePane.foods => library,
                },
              ),
            ),
          ],
        );
      }
      final showNav = _mealNavigationVisible;
      final showLibrary = _showLibrary && widget.canViewFoods;
      final innerWidth = (width - 16).clamp(1, double.infinity).toDouble();
      final navWidth = showNav
          ? (innerWidth * _mealNavigationWidthFraction)
                .clamp(176, innerWidth * .25)
                .toDouble()
          : 0.0;
      final libraryFraction = _libraryExpanded
          ? .45
          : _libraryWidthFraction.clamp(.25, .45);
      final libraryWidth = showLibrary
          ? (innerWidth * libraryFraction)
                .clamp(250, innerWidth * .45)
                .toDouble()
          : 0.0;
      final separators = (showNav ? 1 : 0) + (showLibrary ? 1 : 0);
      final dividerSpace = separators * 8.0;
      final editorWidth = innerWidth - navWidth - libraryWidth - dividerSpace;
      final effectiveNavWidth = showNav && editorWidth < 400
          ? (navWidth - (400 - editorWidth)).clamp(150, navWidth).toDouble()
          : navWidth;
      final effectiveLibraryWidth = showLibrary && editorWidth < 400
          ? (libraryWidth - (400 - editorWidth))
                .clamp(230, libraryWidth)
                .toDouble()
          : libraryWidth;
      final resizeExtent = innerWidth;
      return Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 8, 8),
        child: Row(
          key: const ValueKey('nutrition-meals-layout-wide'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showNav) ...[
              SizedBox(width: effectiveNavWidth, child: mealPanel),
              ProgramWorkspaceDivider(
                key: const ValueKey('nutrition-meal-panel-divider'),
                onDrag: (delta) => _resizePanels(
                  libraryBoundary: false,
                  delta: delta,
                  extent: resizeExtent,
                ),
                onReset: _resetPanelSizes,
              ),
            ],
            Expanded(child: center),
            if (showLibrary) ...[
              ProgramWorkspaceDivider(
                key: const ValueKey('nutrition-library-panel-divider'),
                onDrag: (delta) => _resizePanels(
                  libraryBoundary: true,
                  delta: delta,
                  extent: resizeExtent,
                ),
                onReset: _resetPanelSizes,
              ),
              SizedBox(width: effectiveLibraryWidth, child: library),
            ],
          ],
        ),
      );
    },
  );

  Widget _empty(String message, IconData icon, {Widget? action}) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final compact =
              constraints.maxHeight < 84 || constraints.maxWidth < 220;
          if (compact) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: 16,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (action != null &&
                        constraints.maxHeight >= 52 &&
                        constraints.maxWidth >= 260) ...[
                      const SizedBox(width: 4),
                      action,
                    ],
                  ],
                ),
              ),
            );
          }
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 28,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (action != null) ...[const SizedBox(height: 8), action],
                ],
              ),
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('nutrition-meals-tab'),
      children: [
        _summary(),
        _toolbar(),
        Expanded(child: _responsiveBody()),
      ],
    );
  }
}

class _FoodDrag {
  const _FoodDrag(this.food);
  final TrainingFood food;
}

class _ExistingItemDrag {
  const _ExistingItemDrag(this.itemId, this.mealId);
  final String itemId;
  final String mealId;
}

class _Debounce {
  Timer? _timer;
  void run(Duration duration, VoidCallback callback) {
    _timer?.cancel();
    _timer = Timer(duration, callback);
  }

  void cancel() => _timer?.cancel();
}

class _NutritionQuantityInput extends StatefulWidget {
  const _NutritionQuantityInput({
    super.key,
    required this.quantity,
    required this.label,
    required this.decreaseTooltip,
    required this.increaseTooltip,
    required this.onCommit,
    required this.onDecrease,
    required this.onIncrease,
  });

  final double quantity;
  final String label;
  final String decreaseTooltip;
  final String increaseTooltip;
  final ValueChanged<double> onCommit;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  State<_NutritionQuantityInput> createState() =>
      _NutritionQuantityInputState();
}

class _NutritionQuantityInputState extends State<_NutritionQuantityInput> {
  late final TextEditingController _controller = TextEditingController(
    text: _format(widget.quantity),
  );

  @override
  void didUpdateWidget(covariant _NutritionQuantityInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quantity != widget.quantity) {
      _controller.value = TextEditingValue(
        text: _format(widget.quantity),
        selection: TextSelection.collapsed(
          offset: _format(widget.quantity).length,
        ),
      );
    }
  }

  String _format(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  void _commit(String raw) {
    final value = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (value != null && value.isFinite && value > 0) {
      widget.onCommit(value);
    } else {
      _controller.text = _format(widget.quantity);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: widget.decreaseTooltip,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 30, height: 30),
        padding: EdgeInsets.zero,
        onPressed: widget.onDecrease,
        icon: const Icon(Icons.remove_circle_outline_rounded, size: 18),
      ),
      Expanded(
        child: TextField(
          controller: _controller,
          textAlign: TextAlign.center,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: widget.label,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 8,
            ),
          ),
          onSubmitted: _commit,
          onEditingComplete: () => _commit(_controller.text),
        ),
      ),
      IconButton(
        tooltip: widget.increaseTooltip,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 30, height: 30),
        padding: EdgeInsets.zero,
        onPressed: widget.onIncrease,
        icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
      ),
    ],
  );
}

class _CatalogFoodImage extends StatefulWidget {
  const _CatalogFoodImage({
    required this.repository,
    required this.foodId,
    required this.width,
    required this.height,
  });

  final ProgramRepository repository;
  final String foodId;
  final double width;
  final double height;

  @override
  State<_CatalogFoodImage> createState() => _CatalogFoodImageState();
}

class _CatalogFoodImageState extends State<_CatalogFoodImage> {
  late Future<String?> _path = _load();

  @override
  void didUpdateWidget(covariant _CatalogFoodImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.foodId != widget.foodId) _path = _load();
  }

  Future<String?> _load() async {
    try {
      return await widget.repository.foodMediaPath(widget.foodId);
    } on Object {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: _path,
    builder: (context, snapshot) => TrainingLibraryImage(
      path: snapshot.data,
      width: widget.width,
      height: widget.height,
      borderRadius: 8,
    ),
  );
}
