import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/top_gym_theme.dart';
import '../../../app/widgets/compact_filter_tabs.dart';
import '../../../app/widgets/top_gym_notification.dart';
import '../../../app/widgets/workspace_list_toolbar.dart';
import '../../../app/widgets/workspace_page_heading.dart';
import '../../../data/local/app_database.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';
import '../../../security/app_permission_catalog.dart';
import '../../../app/navigation/navigation_service.dart';
import '../data/training_catalog_repository.dart';
import '../data/training_media_repository.dart';
import '../domain/training_catalog_models.dart';
import 'training_image_library_dialog.dart';

class TrainingCatalogScreen extends ConsumerStatefulWidget {
  const TrainingCatalogScreen({
    super.key,
    required this.kind,
    required this.actorId,
    required this.permissions,
    this.mediaRepository,
    this.assistantRecordSelection,
  });

  final TrainingCatalogKind kind;
  final String actorId;
  final Set<String> permissions;
  final TrainingMediaRepository? mediaRepository;
  final AssistantRecordSelection? assistantRecordSelection;

  @override
  ConsumerState<TrainingCatalogScreen> createState() =>
      _TrainingCatalogScreenState();
}

class _TrainingCatalogScreenState extends ConsumerState<TrainingCatalogScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  late TrainingCatalogRepository _repository;
  late TrainingMediaRepository _mediaRepository;
  late Future<List<Object>> _future;
  String _query = '';
  String _status = 'active';
  int? _handledAssistantRecordRequest;

  bool _can(String permission) => widget.permissions.contains(permission);

  @override
  void initState() {
    super.initState();
    _repository = TrainingCatalogRepository(
      ref.read(appDatabaseProvider),
      actorId: widget.actorId,
    );
    _mediaRepository =
        widget.mediaRepository ??
        TrainingMediaRepository(
          ref.read(appDatabaseProvider),
          actorId: widget.actorId,
        );
    _future = _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openAssistantRecordIfRequested();
    });
  }

  @override
  void didUpdateWidget(covariant TrainingCatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assistantRecordSelection?.requestId !=
        widget.assistantRecordSelection?.requestId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openAssistantRecordIfRequested();
      });
    }
  }

  Future<void> _openAssistantRecordIfRequested() async {
    final selection = widget.assistantRecordSelection;
    final expectedType = switch (widget.kind) {
      TrainingCatalogKind.exercises => 'exercise',
      TrainingCatalogKind.foods => 'food',
      TrainingCatalogKind.muscles => 'muscle',
    };
    if (!mounted ||
        selection == null ||
        selection.entityType != expectedType ||
        selection.requestId == _handledAssistantRecordRequest ||
        !_can(_viewCode)) {
      return;
    }
    _handledAssistantRecordRequest = selection.requestId;
    try {
      final Object? record = switch (widget.kind) {
        TrainingCatalogKind.exercises =>
          await _repository.getExerciseForNavigation(selection.id),
        TrainingCatalogKind.foods => await _repository.getFoodForNavigation(
          selection.id,
        ),
        TrainingCatalogKind.muscles => null,
      };
      if (!mounted) return;
      if (record == null) {
        TopGymNotification.show(
          context,
          Localizations.localeOf(context).languageCode == 'en'
              ? 'This library record is unavailable.'
              : 'هذا السجل غير متاح في المكتبة.',
          type: TopGymNotificationType.info,
        );
        return;
      }
      _details(record);
    } on Object {
      if (!mounted) return;
      TopGymNotification.show(
        context,
        L10n.tr(context, 'trainingLoadError'),
        type: TopGymNotificationType.error,
      );
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<List<Object>> _load() async {
    final query = _query;
    final status = _status;
    return switch (widget.kind) {
      TrainingCatalogKind.exercises => await _repository.listExercises(
        query: query,
        status: status,
      ),
      TrainingCatalogKind.muscles => await _repository.listMuscles(
        query: query,
        status: status,
      ),
      TrainingCatalogKind.foods => await _repository.listFoods(
        query: query,
        status: status,
      ),
    };
  }

  void _refresh() => setState(() => _future = _load());

  String get _titleKey => switch (widget.kind) {
    TrainingCatalogKind.exercises => 'trainingExercises',
    TrainingCatalogKind.muscles => 'trainingMuscles',
    TrainingCatalogKind.foods => 'trainingFoods',
  };

  String get _subtitleKey => switch (widget.kind) {
    TrainingCatalogKind.exercises => 'trainingExercisesSubtitle',
    TrainingCatalogKind.muscles => 'trainingMusclesSubtitle',
    TrainingCatalogKind.foods => 'trainingFoodsSubtitle',
  };

  String get _createKey => switch (widget.kind) {
    TrainingCatalogKind.exercises => 'trainingAddExercise',
    TrainingCatalogKind.muscles => 'trainingAddMuscle',
    TrainingCatalogKind.foods => 'trainingAddFood',
  };

  String get _viewCode => switch (widget.kind) {
    TrainingCatalogKind.exercises => AppPermissionCatalog.exercisesView,
    TrainingCatalogKind.muscles => AppPermissionCatalog.musclesView,
    TrainingCatalogKind.foods => AppPermissionCatalog.foodsView,
  };

  String get _createCode => switch (widget.kind) {
    TrainingCatalogKind.exercises => AppPermissionCatalog.exercisesCreate,
    TrainingCatalogKind.muscles => AppPermissionCatalog.musclesCreate,
    TrainingCatalogKind.foods => AppPermissionCatalog.foodsCreate,
  };

  String get _editCode => switch (widget.kind) {
    TrainingCatalogKind.exercises => AppPermissionCatalog.exercisesEdit,
    TrainingCatalogKind.muscles => AppPermissionCatalog.musclesEdit,
    TrainingCatalogKind.foods => AppPermissionCatalog.foodsEdit,
  };

  String get _deleteCode => switch (widget.kind) {
    TrainingCatalogKind.exercises => AppPermissionCatalog.exercisesDelete,
    TrainingCatalogKind.muscles => AppPermissionCatalog.musclesDelete,
    TrainingCatalogKind.foods => AppPermissionCatalog.foodsDelete,
  };

  Future<void> _openForm([Object? record]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _TrainingCatalogFormDialog(
        kind: widget.kind,
        repository: _repository,
        mediaRepository: _mediaRepository,
        initial: record,
        allowImageUpload: record == null ? _can(_createCode) : _can(_editCode),
        allowImageDelete: _can(_deleteCode),
      ),
    );
    if (!mounted || saved != true) return;
    _refresh();
    TopGymNotification.show(
      context,
      L10n.tr(context, record == null ? 'trainingCreated' : 'trainingUpdated'),
      type: TopGymNotificationType.success,
    );
  }

  Future<void> _delete(Object record) async {
    final name = _nameOf(record);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(L10n.tr(context, 'trainingConfirmDelete')),
        content: Text('${L10n.tr(context, 'trainingDeletePrompt')}\n$name'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(L10n.tr(context, 'trainingCancel')),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: Text(L10n.tr(context, 'trainingDelete')),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      var archived = false;
      switch (widget.kind) {
        case TrainingCatalogKind.exercises:
          await _repository.deleteExercise((record as TrainingExercise).id);
        case TrainingCatalogKind.foods:
          await _repository.deleteFood((record as TrainingFood).id);
        case TrainingCatalogKind.muscles:
          archived = await _repository.deleteMuscle(
            (record as TrainingMuscle).id,
          );
      }
      if (!mounted) return;
      _refresh();
      TopGymNotification.show(
        context,
        L10n.tr(context, archived ? 'trainingArchived' : 'trainingDeleted'),
        type: TopGymNotificationType.success,
      );
    } on Object {
      if (!mounted) return;
      TopGymNotification.show(
        context,
        L10n.tr(context, 'trainingLoadError'),
        type: TopGymNotificationType.error,
      );
    }
  }

  Future<void> _toggleActive(Object record) async {
    final active = switch (record) {
      TrainingExercise value => value.isActive,
      TrainingFood value => value.isActive,
      TrainingMuscle value => value.isActive,
      _ => false,
    };
    try {
      switch (record) {
        case TrainingExercise value:
          await _repository.setExerciseActive(value.id, !active);
        case TrainingFood value:
          await _repository.setFoodActive(value.id, !active);
        case TrainingMuscle value:
          await _repository.setMuscleActive(value.id, !active);
      }
      if (mounted) _refresh();
    } on Object {
      if (!mounted) return;
      TopGymNotification.show(
        context,
        L10n.tr(context, 'trainingLoadError'),
        type: TopGymNotificationType.error,
      );
    }
  }

  Future<void> _openImageLibrary() async {
    await showTrainingImageLibraryDialog(
      context,
      repository: _mediaRepository,
      kind: widget.kind,
      allowUpload: _can(_createCode) || _can(_editCode),
      allowDelete: _can(_deleteCode),
    );
  }

  void _details(Object record) {
    showDialog<void>(
      context: context,
      builder: (context) => _TrainingDetailsDialog(
        kind: widget.kind,
        record: record,
        mediaRepository: _mediaRepository,
      ),
    );
  }

  String _nameOf(Object record) => switch (record) {
    TrainingExercise value => value.nameAr,
    TrainingFood value => value.nameAr,
    TrainingMuscle value => value.nameAr,
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    if (!_can(_viewCode)) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(24, 18, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WorkspacePageHeading(
              title: L10n.tr(context, _titleKey),
              subtitle: L10n.tr(context, _subtitleKey),
              titleKey: ValueKey('training-catalog-title-${widget.kind.name}'),
              actions: [
                if (_can(_createCode))
                  WorkspaceAddButton(
                    key: ValueKey('training-catalog-add-${widget.kind.name}'),
                    label: L10n.tr(context, _createKey),
                    icon: _icon,
                    onPressed: _openForm,
                  ),
                IconButton.filledTonal(
                  key: ValueKey('training-image-library-${widget.kind.name}'),
                  tooltip: L10n.tr(context, 'trainingImageLibrary'),
                  onPressed: _openImageLibrary,
                  icon: const Icon(Icons.photo_library_outlined),
                ),
                IconButton.filledTonal(
                  tooltip: L10n.tr(context, 'trainingRefresh'),
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            WorkspaceListToolbar(
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 320,
                    child: TextField(
                      controller: _search,
                      onChanged: (value) {
                        _debounce?.cancel();
                        _debounce = Timer(
                          const Duration(milliseconds: 250),
                          () {
                            if (!mounted) return;
                            setState(() {
                              _query = value.trim();
                              _future = _load();
                            });
                          },
                        );
                      },
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search_rounded),
                        hintText: L10n.tr(context, 'trainingSearch'),
                        isDense: true,
                        suffixIcon: _search.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: L10n.tr(context, 'clearSearch2d8ed6'),
                                onPressed: () {
                                  _debounce?.cancel();
                                  _search.clear();
                                  setState(() {
                                    _query = '';
                                    _future = _load();
                                  });
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                      ),
                    ),
                  ),
                  CompactFilterTabs<String>(
                    selectedValue: _status,
                    onChanged: (value) => setState(() {
                      _status = value;
                      _future = _load();
                    }),
                    options: [
                      FilterTabOption(
                        value: 'all',
                        label: L10n.tr(context, 'trainingStatusAll'),
                      ),
                      FilterTabOption(
                        value: 'active',
                        label: L10n.tr(context, 'trainingStatusActive'),
                      ),
                      FilterTabOption(
                        value: 'inactive',
                        label: L10n.tr(context, 'trainingStatusInactive'),
                      ),
                      FilterTabOption(
                        value: 'archived',
                        label: L10n.tr(context, 'trainingStatusArchived'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: FutureBuilder<List<Object>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return _StatePanel(
                      icon: Icons.error_outline_rounded,
                      text: L10n.tr(context, 'trainingLoadError'),
                      action: TextButton.icon(
                        onPressed: _refresh,
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(L10n.tr(context, 'trainingRefresh')),
                      ),
                    );
                  }
                  final records = snapshot.data ?? const <Object>[];
                  if (records.isEmpty) {
                    return _StatePanel(
                      icon: _icon,
                      text: L10n.tr(context, 'trainingNoResults'),
                      action: _can(_createCode)
                          ? FilledButton.icon(
                              onPressed: _openForm,
                              icon: const Icon(Icons.add_rounded),
                              label: Text(L10n.tr(context, _createKey)),
                            )
                          : null,
                    );
                  }
                  return LayoutBuilder(
                    builder: (context, _) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              bottom: 8,
                              start: 2,
                              end: 2,
                            ),
                            child: Text(
                              '${TopGymDisplayFormat.number(records.length)} ${L10n.tr(context, 'trainingRecordCount')}',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(color: colors.onSurfaceVariant),
                            ),
                          ),
                          Expanded(
                            child: Card(
                              margin: EdgeInsets.zero,
                              clipBehavior: Clip.antiAlias,
                              child: DataTableTheme(
                                data: DataTableThemeData(
                                  dataRowColor:
                                      WidgetStateProperty.resolveWith<Color?>((
                                        states,
                                      ) {
                                        if (states.contains(
                                          WidgetState.hovered,
                                        )) {
                                          return colors.primary.withValues(
                                            alpha: .055,
                                          );
                                        }
                                        return null;
                                      }),
                                ),
                                child: PaginatedDataTable(
                                  key: PageStorageKey(
                                    'training-${widget.kind.name}-table',
                                  ),
                                  showCheckboxColumn: false,
                                  showFirstLastButtons: true,
                                  rowsPerPage: 5,
                                  availableRowsPerPage: const [5],
                                  headingRowHeight: 48,
                                  dataRowMinHeight: 48,
                                  dataRowMaxHeight: 56,
                                  columnSpacing: 16,
                                  horizontalMargin: 16,
                                  columns: _tableColumns(context),
                                  source: _TrainingCatalogTableSource(
                                    records: records,
                                    kind: widget.kind,
                                    onDetails: _details,
                                    actions: _rowActions,
                                    textCell: _textCell,
                                    statusCell: _statusCell,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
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

  IconData get _icon => switch (widget.kind) {
    TrainingCatalogKind.exercises => Icons.fitness_center_rounded,
    TrainingCatalogKind.muscles => Icons.accessibility_new_rounded,
    TrainingCatalogKind.foods => Icons.restaurant_menu_rounded,
  };

  List<DataColumn> _tableColumns(BuildContext context) {
    final fields = switch (widget.kind) {
      TrainingCatalogKind.muscles => <(String, double)>[
        (L10n.tr(context, 'trainingArabicName'), 185),
        (L10n.tr(context, 'trainingEnglishName'), 145),
        (L10n.tr(context, 'trainingBodyPart'), 135),
        (L10n.tr(context, 'trainingStatusAll'), 110),
        (L10n.tr(context, 'actions'), 176),
      ],
      TrainingCatalogKind.exercises => <(String, double)>[
        (L10n.tr(context, 'trainingArabicName'), 190),
        (L10n.tr(context, 'trainingCategory'), 135),
        (L10n.tr(context, 'trainingDifficulty'), 120),
        (L10n.tr(context, 'trainingEquipment'), 145),
        (L10n.tr(context, 'trainingStatusAll'), 110),
        (L10n.tr(context, 'actions'), 176),
      ],
      TrainingCatalogKind.foods => <(String, double)>[
        (L10n.tr(context, 'trainingArabicName'), 170),
        (L10n.tr(context, 'foodCategory'), 130),
        (L10n.tr(context, 'foodServingSize'), 125),
        (L10n.tr(context, 'foodCalories'), 120),
        (L10n.tr(context, 'foodProtein'), 120),
        (L10n.tr(context, 'trainingStatusAll'), 110),
        (L10n.tr(context, 'actions'), 176),
      ],
    };
    return [
      for (final (label, width) in fields)
        DataColumn(
          label: SizedBox(
            width: width,
            child: Center(
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ),
    ];
  }

  DataCell _textCell(Object record, String? value, double width) => DataCell(
    SizedBox(
      width: width,
      child: Center(
        child: Text(
          value?.trim().isNotEmpty == true ? value! : '—',
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ),
    onTap: () => _details(record),
  );

  DataCell _statusCell(Object record) {
    final active = switch (record) {
      TrainingExercise value => value.isActive,
      TrainingFood value => value.isActive,
      TrainingMuscle value => value.isActive,
      _ => false,
    };
    final archived = switch (record) {
      TrainingExercise value => value.archivedAt != null,
      TrainingFood value => value.archivedAt != null,
      TrainingMuscle value => value.archivedAt != null,
      _ => false,
    };
    return DataCell(
      Center(
        child: _StatusBadge(active: active, archived: archived),
      ),
      onTap: () => _details(record),
    );
  }

  Widget _rowActions(Object record) {
    final active = switch (record) {
      TrainingExercise value => value.isActive,
      TrainingFood value => value.isActive,
      TrainingMuscle value => value.isActive,
      _ => false,
    };
    final archived = switch (record) {
      TrainingExercise value => value.archivedAt != null,
      TrainingFood value => value.archivedAt != null,
      TrainingMuscle value => value.archivedAt != null,
      _ => false,
    };
    return SizedBox(
      width: 176,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: L10n.tr(context, 'trainingDetails'),
            visualDensity: VisualDensity.compact,
            onPressed: () => _details(record),
            icon: const Icon(Icons.visibility_outlined, size: 19),
          ),
          if (_can(_editCode)) ...[
            IconButton(
              tooltip: L10n.tr(context, 'trainingEdit'),
              visualDensity: VisualDensity.compact,
              onPressed: () => _openForm(record),
              icon: const Icon(Icons.edit_outlined, size: 19),
            ),
            IconButton(
              tooltip: L10n.tr(
                context,
                active ? 'trainingStatusInactive' : 'trainingStatusActive',
              ),
              visualDensity: VisualDensity.compact,
              onPressed: archived ? null : () => _toggleActive(record),
              icon: Icon(
                active ? Icons.pause_circle_outline : Icons.play_circle_outline,
                size: 19,
              ),
            ),
          ],
          if (_can(_deleteCode))
            IconButton(
              tooltip: L10n.tr(context, 'trainingDelete'),
              visualDensity: VisualDensity.compact,
              onPressed: () => _delete(record),
              color: Theme.of(context).colorScheme.error,
              icon: const Icon(Icons.delete_outline_rounded, size: 19),
            ),
        ],
      ),
    );
  }
}

class _TrainingCatalogTableSource extends DataTableSource {
  _TrainingCatalogTableSource({
    required this.records,
    required this.kind,
    required this.onDetails,
    required this.actions,
    required this.textCell,
    required this.statusCell,
  });

  final List<Object> records;
  final TrainingCatalogKind kind;
  final ValueChanged<Object> onDetails;
  final Widget Function(Object) actions;
  final DataCell Function(Object, String?, double) textCell;
  final DataCell Function(Object) statusCell;

  String? _value(Object record, String field) => switch ((record, field)) {
    (TrainingMuscle value, 'nameAr') => value.nameAr,
    (TrainingMuscle value, 'nameEn') => value.nameEn,
    (TrainingMuscle value, 'bodyPart') => value.bodyPart,
    (TrainingFood value, 'nameAr') => value.nameAr,
    (TrainingFood value, 'category') => value.category,
    (TrainingFood value, 'serving') =>
      value.servingSize == null
          ? null
          : '${TopGymDisplayFormat.number(value.servingSize)} ${value.servingUnit ?? ''}'
                .trim(),
    (TrainingFood value, 'calories') =>
      value.calories == null
          ? null
          : TopGymDisplayFormat.number(value.calories),
    (TrainingFood value, 'protein') =>
      value.protein == null ? null : TopGymDisplayFormat.number(value.protein),
    (TrainingExercise value, 'nameAr') => value.nameAr,
    (TrainingExercise value, 'category') => value.category,
    (TrainingExercise value, 'difficulty') => value.difficulty,
    (TrainingExercise value, 'equipment') => value.equipment,
    _ => null,
  };

  @override
  DataRow? getRow(int index) {
    if (index < 0 || index >= records.length) return null;
    final record = records[index];
    final cells = switch (kind) {
      TrainingCatalogKind.muscles => [
        textCell(record, _value(record, 'nameAr'), 185),
        textCell(record, _value(record, 'nameEn'), 145),
        textCell(record, _value(record, 'bodyPart'), 135),
        statusCell(record),
      ],
      TrainingCatalogKind.exercises => [
        textCell(record, _value(record, 'nameAr'), 190),
        textCell(record, _value(record, 'category'), 135),
        textCell(record, _value(record, 'difficulty'), 120),
        textCell(record, _value(record, 'equipment'), 145),
        statusCell(record),
      ],
      TrainingCatalogKind.foods => [
        textCell(record, _value(record, 'nameAr'), 170),
        textCell(record, _value(record, 'category'), 130),
        textCell(record, _value(record, 'serving'), 125),
        textCell(record, _value(record, 'calories'), 120),
        textCell(record, _value(record, 'protein'), 120),
        statusCell(record),
      ],
    };
    return DataRow.byIndex(
      index: index,
      cells: [...cells, DataCell(actions(record))],
      onLongPress: () => onDetails(record),
    );
  }

  @override
  int get rowCount => records.length;

  @override
  bool get isRowCountApproximate => false;

  @override
  int get selectedRowCount => 0;
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.active, required this.archived});
  final bool active;
  final bool archived;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = L10n.tr(
      context,
      archived
          ? 'trainingStatusArchived'
          : active
          ? 'trainingStatusActive'
          : 'trainingStatusInactive',
    );
    final color = archived
        ? colors.onSurfaceVariant
        : active
        ? const Color(0xFF1B7A46)
        : const Color(0xFF99651A);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .11),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatePanel extends StatelessWidget {
  const _StatePanel({required this.icon, required this.text, this.action});
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 42,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(height: 10),
        Text(text, textAlign: TextAlign.center),
        if (action != null) ...[const SizedBox(height: 12), action!],
      ],
    ),
  );
}

class _TrainingCatalogFormDialog extends StatefulWidget {
  const _TrainingCatalogFormDialog({
    required this.kind,
    required this.repository,
    required this.mediaRepository,
    required this.allowImageUpload,
    required this.allowImageDelete,
    this.initial,
  });

  final TrainingCatalogKind kind;
  final TrainingCatalogRepository repository;
  final TrainingMediaRepository mediaRepository;
  final bool allowImageUpload;
  final bool allowImageDelete;
  final Object? initial;

  @override
  State<_TrainingCatalogFormDialog> createState() =>
      _TrainingCatalogFormDialogState();
}

class _TrainingCatalogFormDialogState
    extends State<_TrainingCatalogFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _fields = {};
  bool _saving = false;
  bool _highImpact = false;
  String? _muscleId;
  String? _error;
  late TrainingMediaRepository _mediaRepository;
  List<TrainingMediaSelection> _media = [];
  final Map<String, TrainingMediaFile> _mediaFiles = {};
  final Map<String, Future<Uint8List>> _mediaBytes = {};
  bool _mediaLoading = false;
  bool _initialHadMedia = false;
  late Future<List<TrainingMuscle>> _muscles;

  TextEditingController _controller(String key, [String? initial]) => _fields
      .putIfAbsent(key, () => TextEditingController(text: initial ?? ''));

  void _fill(String key, String? value) => _controller(key, value);

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _mediaRepository = widget.mediaRepository;
    if (initial is TrainingMuscle) {
      _fill('nameAr', initial.nameAr);
      _fill('nameEn', initial.nameEn);
      _fill('bodyPart', initial.bodyPart);
      _fill('descriptionAr', initial.descriptionAr);
      _fill('icon', initial.icon);
    } else if (initial is TrainingFood) {
      _fill('nameAr', initial.nameAr);
      _fill('nameEn', initial.nameEn);
      _fill('category', initial.category);
      _fill('servingSize', initial.servingSize?.toString());
      _fill('servingUnit', initial.servingUnit);
      _fill('calories', initial.calories?.toString());
      _fill('protein', initial.protein?.toString());
      _fill('carbs', initial.carbs?.toString());
      _fill('fat', initial.fat?.toString());
      _fill('fiber', initial.fiber?.toString());
      _fill('sugar', initial.sugar?.toString());
      _fill('sodium', initial.sodium?.toString());
    } else if (initial is TrainingExercise) {
      _fill('nameAr', initial.nameAr);
      _fill('nameEn', initial.nameEn);
      _fill('descriptionAr', initial.descriptionAr);
      _fill('descriptionEn', initial.descriptionEn);
      _fill('category', initial.category);
      _fill('difficulty', initial.difficulty);
      _fill('equipment', initial.equipment);
      _fill('movementPattern', initial.movementPattern);
      _fill('secondaryMusclesJson', initial.secondaryMusclesJson);
      _fill('instructionsArJson', initial.instructionsArJson);
      _fill('instructionsEnJson', initial.instructionsEnJson);
      _fill('tipsArJson', initial.tipsArJson);
      _fill('tipsEnJson', initial.tipsEnJson);
      _fill('commonMistakesArJson', initial.commonMistakesArJson);
      _fill('commonMistakesEnJson', initial.commonMistakesEnJson);
      _fill('setsRange', initial.setsRange);
      _fill('repsRange', initial.repsRange);
      _fill('restSeconds', initial.restSeconds?.toString());
      _fill('tempo', initial.tempo);
      _fill('videoUrl', initial.videoUrl);
      _fill('icon', initial.icon);
      _muscleId = initial.targetMuscleId;
      _highImpact = initial.isHighImpact;
    }
    _controller('nameAr');
    _muscles = widget.repository.listActiveMusclesForSelection();
    final initialId = _initialId;
    if (initialId != null) {
      _mediaLoading = true;
      _loadMedia(initialId);
    }
  }

  String? get _initialId => switch (widget.initial) {
    TrainingMuscle record => record.id,
    TrainingExercise record => record.id,
    TrainingFood record => record.id,
    _ => null,
  };

  Future<void> _loadMedia(String ownerId) async {
    try {
      final links = await _mediaRepository.listFor(
        kind: widget.kind,
        ownerId: ownerId,
      );
      if (!mounted) return;
      setState(() {
        _media = [
          for (final link in links)
            TrainingMediaSelection(
              mediaFileId: link.file.id,
              role: link.role,
              position: link.position,
            ),
        ];
        _mediaFiles.addEntries(
          links.map((link) => MapEntry(link.file.id, link.file)),
        );
        _initialHadMedia = links.isNotEmpty;
        _mediaLoading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _mediaLoading = false;
        _error = L10n.tr(context, 'trainingLoadError');
      });
    }
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _value(String key) => cleanOptional(_fields[key]?.text);

  double? _number(String key) {
    final value = _value(key);
    if (value == null) return null;
    final parsed = double.tryParse(value);
    if (parsed == null || !parsed.isFinite) {
      throw FormatException('Invalid number in $key.');
    }
    return parsed;
  }

  int? _integer(String key) {
    final value = _value(key);
    if (value == null) return null;
    final parsed = int.tryParse(value);
    if (parsed == null) throw const FormatException('Invalid whole number.');
    return parsed;
  }

  String? _validJson(String key) {
    final value = _value(key);
    if (value == null) return null;
    jsonDecode(value);
    return value;
  }

  Future<void> _chooseMedia(String role) async {
    if (_saving) return;
    final asset = await showTrainingImageLibraryDialog(
      context,
      repository: _mediaRepository,
      kind: widget.kind,
      allowUpload: widget.allowImageUpload,
      allowDelete: widget.allowImageDelete,
      selectMode: true,
      uploadPermissionCode: widget.initial == null
          ? TrainingMediaRepository.createPermission(widget.kind)
          : TrainingMediaRepository.editPermission(widget.kind),
    );
    if (!mounted || asset == null) return;
    if (_media.any(
      (item) => item.mediaFileId == asset.id && item.role != role,
    )) {
      setState(
        () => _error = L10n.tr(context, 'trainingImageRequiredExercise'),
      );
      return;
    }
    setState(() {
      final position = role == 'gallery'
          ? _media.where((item) => item.role == 'gallery').length
          : 0;
      _media = [
        ..._media.where((item) => item.role != role),
        TrainingMediaSelection(
          mediaFileId: asset.id,
          role: role,
          position: position,
        ),
      ];
      _mediaFiles[asset.id] = asset;
      _mediaBytes.remove(asset.id);
      _error = null;
    });
  }

  void _removeMedia(TrainingMediaSelection selection) {
    setState(() {
      _media = _media
          .where(
            (item) =>
                !(item.mediaFileId == selection.mediaFileId &&
                    item.role == selection.role &&
                    item.position == selection.position),
          )
          .toList(growable: false);
      if (selection.role == 'gallery') {
        var position = 0;
        _media = [
          for (final item in _media)
            item.role == 'gallery'
                ? TrainingMediaSelection(
                    mediaFileId: item.mediaFileId,
                    role: item.role,
                    position: position++,
                  )
                : item,
        ];
      }
      _error = null;
    });
  }

  Future<Uint8List> _imageBytes(TrainingMediaFile file) =>
      _mediaBytes.putIfAbsent(file.id, () => _mediaRepository.readImage(file));

  String _imageRoleLabel(String role, AppLocalizations l10n) => switch (role) {
    'map' => l10n.trainingImageMap,
    'start' => l10n.trainingImageStart,
    'end' => l10n.trainingImageEnd,
    'cover' => l10n.trainingImageCover,
    _ => l10n.trainingImageGallery,
  };

  Widget _imageSlot(
    BuildContext context,
    String role,
    double width,
    AppLocalizations l10n, [
    TrainingMediaSelection? selected,
  ]) {
    final matching = _media.where((item) => item.role == role).toList();
    final selection = selected ?? (matching.isEmpty ? null : matching.first);
    final file = selection == null ? null : _mediaFiles[selection.mediaFileId];
    final theme = Theme.of(context);
    return SizedBox(
      width: width,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _imageRoleLabel(role, l10n),
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (selection != null)
                    IconButton(
                      tooltip: l10n.trainingImageRemove,
                      visualDensity: VisualDensity.compact,
                      onPressed: _saving ? null : () => _removeMedia(selection),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: 88,
              child: file == null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 34,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.trainingImageNoLicensedMatch,
                            style: theme.textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  : FutureBuilder<Uint8List>(
                      future: _imageBytes(file),
                      builder: (context, snapshot) {
                        if (snapshot.hasData) {
                          return Image.memory(
                            snapshot.data!,
                            fit: BoxFit.contain,
                          );
                        }
                        if (snapshot.hasError) {
                          return const Center(
                            child: Icon(Icons.broken_image_outlined),
                          );
                        }
                        return const Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 8, 8),
              child: OutlinedButton.icon(
                onPressed: _saving ? null : () => _chooseMedia(role),
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: Text(l10n.trainingImageChoose),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imageSection(
    BuildContext context,
    double availableWidth,
    AppLocalizations l10n,
  ) {
    final primaryRoles = switch (widget.kind) {
      TrainingCatalogKind.exercises => ['start', 'end'],
      TrainingCatalogKind.muscles => ['map'],
      TrainingCatalogKind.foods => ['cover'],
    };
    final primaryWidth = primaryRoles.length == 2
        ? (availableWidth - 16) / 2
        : math.min(availableWidth, 360.0);
    final gallery = _media.where((item) => item.role == 'gallery').toList()
      ..sort((a, b) => a.position.compareTo(b.position));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.trainingImageLibrary,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => showTrainingImageLibraryDialog(
                context,
                repository: _mediaRepository,
                kind: widget.kind,
                allowUpload: widget.allowImageUpload,
                allowDelete: widget.allowImageDelete,
              ),
              icon: const Icon(Icons.collections_outlined, size: 18),
              label: Text(l10n.trainingImageLibrary),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          l10n.trainingImageStorageInfo,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final role in primaryRoles)
              _imageSlot(context, role, primaryWidth, l10n),
            for (final selection in gallery)
              _imageSlot(
                context,
                'gallery',
                math.min(availableWidth, 220.0),
                l10n,
                selection,
              ),
            SizedBox(
              width: math.min(availableWidth, 220.0),
              height: 44,
              child: OutlinedButton.icon(
                onPressed: _saving || !widget.allowImageUpload
                    ? null
                    : () => _chooseMedia('gallery'),
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(l10n.trainingImageGallery),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _save() async {
    if (_saving || _mediaLoading || !_formKey.currentState!.validate()) return;
    if (widget.initial == null || _initialHadMedia || _media.isNotEmpty) {
      try {
        TrainingMediaRepository.validateSelection(
          widget.kind,
          _media,
          requirePrimary: true,
        );
      } on ArgumentError {
        final l10n = AppLocalizations.of(context);
        setState(() {
          _error = switch (widget.kind) {
            TrainingCatalogKind.muscles => l10n.trainingImageRequiredMuscle,
            TrainingCatalogKind.exercises => l10n.trainingImageRequiredExercise,
            TrainingCatalogKind.foods => l10n.trainingImageRequiredFood,
          };
        });
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      switch (widget.kind) {
        case TrainingCatalogKind.muscles:
          final input = TrainingMuscleInput(
            nameAr: _fields['nameAr']!.text,
            nameEn: _value('nameEn'),
            bodyPart: _value('bodyPart'),
            descriptionAr: _value('descriptionAr'),
            icon: _value('icon'),
            media: _media,
          );
          final initial = widget.initial;
          if (initial is TrainingMuscle) {
            await widget.repository.updateMuscle(id: initial.id, input: input);
          } else {
            await widget.repository.createMuscle(input);
          }
        case TrainingCatalogKind.foods:
          final input = TrainingFoodInput(
            nameAr: _fields['nameAr']!.text,
            nameEn: _value('nameEn'),
            category: _value('category'),
            servingSize: _number('servingSize'),
            servingUnit: _value('servingUnit'),
            calories: _number('calories'),
            protein: _number('protein'),
            carbs: _number('carbs'),
            fat: _number('fat'),
            fiber: _number('fiber'),
            sugar: _number('sugar'),
            sodium: _number('sodium'),
            media: _media,
          );
          final initial = widget.initial;
          if (initial is TrainingFood) {
            await widget.repository.updateFood(id: initial.id, input: input);
          } else {
            await widget.repository.createFood(input);
          }
        case TrainingCatalogKind.exercises:
          final input = TrainingExerciseInput(
            nameAr: _fields['nameAr']!.text,
            nameEn: _value('nameEn'),
            descriptionAr: _value('descriptionAr'),
            descriptionEn: _value('descriptionEn'),
            category: _value('category'),
            difficulty: _value('difficulty'),
            equipment: _value('equipment'),
            movementPattern: _value('movementPattern'),
            targetMuscleId: _muscleId,
            secondaryMusclesJson: _validJson('secondaryMusclesJson'),
            instructionsArJson: _validJson('instructionsArJson'),
            instructionsEnJson: _validJson('instructionsEnJson'),
            tipsArJson: _validJson('tipsArJson'),
            tipsEnJson: _validJson('tipsEnJson'),
            commonMistakesArJson: _validJson('commonMistakesArJson'),
            commonMistakesEnJson: _validJson('commonMistakesEnJson'),
            setsRange: _value('setsRange'),
            repsRange: _value('repsRange'),
            restSeconds: _integer('restSeconds'),
            tempo: _value('tempo'),
            videoUrl: _value('videoUrl'),
            icon: _value('icon'),
            isHighImpact: _highImpact,
            media: _media,
          );
          final initial = widget.initial;
          if (initial is TrainingExercise) {
            await widget.repository.updateExercise(
              id: initial.id,
              input: input,
            );
          } else {
            await widget.repository.createExercise(input);
          }
      }
      if (mounted) Navigator.pop(context, true);
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = L10n.tr(context, 'trainingSave');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initial != null;
    final viewport = MediaQuery.sizeOf(context);
    final widthLimit = switch (widget.kind) {
      TrainingCatalogKind.muscles => 640.0,
      TrainingCatalogKind.foods => 680.0,
      TrainingCatalogKind.exercises => 760.0,
    };
    final dialogWidth = math.min(widthLimit, viewport.width - 32);
    final preferredHeight = switch (widget.kind) {
      TrainingCatalogKind.muscles => 390.0,
      TrainingCatalogKind.foods => 520.0,
      TrainingCatalogKind.exercises => 620.0,
    };
    final dialogHeight = math.min(preferredHeight, viewport.height - 32);
    final heading = L10n.tr(
      context,
      editing
          ? 'trainingEdit'
          : switch (widget.kind) {
              TrainingCatalogKind.exercises => 'trainingAddExercise',
              TrainingCatalogKind.muscles => 'trainingAddMuscle',
              TrainingCatalogKind.foods => 'trainingAddFood',
            },
    );
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      constraints: BoxConstraints(maxWidth: widthLimit),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.large),
      ),
      child: SizedBox(
        key: const ValueKey('training-catalog-dialog-content'),
        width: dialogWidth,
        height: dialogHeight,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 10, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      heading,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: L10n.tr(context, 'trainingCancel'),
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              fit: FlexFit.loose,
              child: Form(
                key: _formKey,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final contentWidth = constraints.maxWidth - 56;
                    final twoColumns = contentWidth >= 520;
                    final fieldWidth = twoColumns
                        ? (contentWidth - 24) / 2
                        : contentWidth;
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_mediaLoading)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: LinearProgressIndicator(),
                            )
                          else
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.outlineVariant,
                                ),
                              ),
                              child: _imageSection(
                                context,
                                contentWidth,
                                AppLocalizations.of(context),
                              ),
                            ),
                          const SizedBox(height: 12),
                          _formSection(context, L10n.tr(context, 'basicInfo'), [
                            _field(
                              context,
                              'nameAr',
                              L10n.tr(context, 'trainingArabicName'),
                              required: true,
                              width: fieldWidth,
                            ),
                            _field(
                              context,
                              'nameEn',
                              L10n.tr(context, 'trainingEnglishName'),
                              width: fieldWidth,
                            ),
                            if (widget.kind == TrainingCatalogKind.muscles)
                              _field(
                                context,
                                'bodyPart',
                                L10n.tr(context, 'trainingBodyPart'),
                                width: fieldWidth,
                              ),
                            if (widget.kind == TrainingCatalogKind.muscles)
                              _field(
                                context,
                                'icon',
                                L10n.tr(context, 'trainingIcon'),
                                width: fieldWidth,
                              ),
                            if (widget.kind == TrainingCatalogKind.foods)
                              _field(
                                context,
                                'category',
                                L10n.tr(context, 'foodCategory'),
                                width: fieldWidth,
                              ),
                            if (widget.kind == TrainingCatalogKind.foods)
                              _field(
                                context,
                                'servingSize',
                                L10n.tr(context, 'foodServingSize'),
                                numeric: true,
                                width: fieldWidth,
                              ),
                            if (widget.kind == TrainingCatalogKind.foods)
                              _field(
                                context,
                                'servingUnit',
                                L10n.tr(context, 'foodServingUnit'),
                                width: fieldWidth,
                              ),
                          ]),
                          if (widget.kind == TrainingCatalogKind.muscles)
                            _formSection(
                              context,
                              L10n.tr(context, 'trainingDescriptions'),
                              [
                                _field(
                                  context,
                                  'descriptionAr',
                                  L10n.tr(context, 'trainingDescriptionArabic'),
                                  maxLines: 3,
                                  width: contentWidth,
                                ),
                              ],
                            ),
                          if (widget.kind == TrainingCatalogKind.foods)
                            _formSection(
                              context,
                              L10n.tr(context, 'foodNutritionValues'),
                              [
                                for (final field in [
                                  ('calories', 'foodCalories'),
                                  ('protein', 'foodProtein'),
                                  ('carbs', 'foodCarbs'),
                                  ('fat', 'foodFat'),
                                  ('fiber', 'foodFiber'),
                                  ('sugar', 'foodSugar'),
                                  ('sodium', 'foodSodium'),
                                ])
                                  _field(
                                    context,
                                    field.$1,
                                    L10n.tr(context, field.$2),
                                    numeric: true,
                                    width: fieldWidth,
                                  ),
                              ],
                            ),
                          if (widget.kind == TrainingCatalogKind.exercises)
                            _formSection(
                              context,
                              L10n.tr(context, 'trainingDetails'),
                              [
                                _field(
                                  context,
                                  'category',
                                  L10n.tr(context, 'trainingCategory'),
                                  width: fieldWidth,
                                ),
                                _field(
                                  context,
                                  'difficulty',
                                  L10n.tr(context, 'trainingDifficulty'),
                                  width: fieldWidth,
                                ),
                                _field(
                                  context,
                                  'equipment',
                                  L10n.tr(context, 'trainingEquipment'),
                                  width: fieldWidth,
                                ),
                                _field(
                                  context,
                                  'movementPattern',
                                  L10n.tr(context, 'trainingMovementPattern'),
                                  width: fieldWidth,
                                ),
                                SizedBox(
                                  width: fieldWidth,
                                  child: FutureBuilder<List<TrainingMuscle>>(
                                    future: _muscles,
                                    builder: (context, snapshot) {
                                      final choices =
                                          snapshot.data ??
                                          const <TrainingMuscle>[];
                                      return DropdownButtonFormField<String?>(
                                        initialValue: _muscleId,
                                        decoration: InputDecoration(
                                          labelText: L10n.tr(
                                            context,
                                            'trainingTargetMuscle',
                                          ),
                                        ),
                                        items: [
                                          DropdownMenuItem<String?>(
                                            value: null,
                                            child: Text(
                                              L10n.tr(
                                                context,
                                                'trainingNoMuscle',
                                              ),
                                            ),
                                          ),
                                          if (_muscleId != null &&
                                              choices.every(
                                                (muscle) =>
                                                    muscle.id != _muscleId,
                                              ))
                                            DropdownMenuItem<String?>(
                                              value: _muscleId,
                                              child: Text(
                                                L10n.tr(
                                                  context,
                                                  'trainingArchivedTargetMuscle',
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          for (final muscle in choices)
                                            DropdownMenuItem<String?>(
                                              value: muscle.id,
                                              child: Text(
                                                muscle.nameAr,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                        ],
                                        onChanged: snapshot.hasError
                                            ? null
                                            : (value) => setState(
                                                () => _muscleId = value,
                                              ),
                                      );
                                    },
                                  ),
                                ),
                                _field(
                                  context,
                                  'setsRange',
                                  L10n.tr(context, 'trainingSetsRange'),
                                  width: fieldWidth,
                                ),
                                _field(
                                  context,
                                  'repsRange',
                                  L10n.tr(context, 'trainingRepsRange'),
                                  width: fieldWidth,
                                ),
                                _field(
                                  context,
                                  'restSeconds',
                                  L10n.tr(context, 'trainingRestSeconds'),
                                  numeric: true,
                                  width: fieldWidth,
                                ),
                                _field(
                                  context,
                                  'tempo',
                                  L10n.tr(context, 'trainingTempo'),
                                  width: fieldWidth,
                                ),
                                _field(
                                  context,
                                  'icon',
                                  L10n.tr(context, 'trainingIcon'),
                                  width: fieldWidth,
                                ),
                                _field(
                                  context,
                                  'videoUrl',
                                  L10n.tr(context, 'trainingVideoUrl'),
                                  width: fieldWidth,
                                ),
                                SizedBox(
                                  width: contentWidth,
                                  child: Material(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.surfaceContainerLow,
                                    borderRadius: BorderRadius.circular(8),
                                    child: SwitchListTile.adaptive(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                      dense: true,
                                      visualDensity: VisualDensity.compact,
                                      title: Text(
                                        L10n.tr(context, 'trainingHighImpact'),
                                      ),
                                      value: _highImpact,
                                      onChanged: (value) =>
                                          setState(() => _highImpact = value),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          if (widget.kind == TrainingCatalogKind.exercises)
                            _formSection(
                              context,
                              L10n.tr(context, 'trainingDescriptions'),
                              [
                                _field(
                                  context,
                                  'descriptionAr',
                                  L10n.tr(context, 'trainingDescriptionArabic'),
                                  maxLines: 2,
                                  width: contentWidth,
                                ),
                                _field(
                                  context,
                                  'descriptionEn',
                                  L10n.tr(
                                    context,
                                    'trainingDescriptionEnglish',
                                  ),
                                  maxLines: 2,
                                  width: contentWidth,
                                ),
                              ],
                            ),
                          if (widget.kind == TrainingCatalogKind.exercises)
                            _formSection(
                              context,
                              L10n.tr(context, 'trainingInstructionsAndTips'),
                              [
                                for (final field in [
                                  (
                                    'secondaryMusclesJson',
                                    'trainingSecondaryMuscles',
                                  ),
                                  (
                                    'instructionsArJson',
                                    'trainingInstructionsArabic',
                                  ),
                                  (
                                    'instructionsEnJson',
                                    'trainingInstructionsEnglish',
                                  ),
                                  ('tipsArJson', 'trainingTipsArabic'),
                                  ('tipsEnJson', 'trainingTipsEnglish'),
                                  (
                                    'commonMistakesArJson',
                                    'trainingMistakesArabic',
                                  ),
                                  (
                                    'commonMistakesEnJson',
                                    'trainingMistakesEnglish',
                                  ),
                                ])
                                  _field(
                                    context,
                                    field.$1,
                                    L10n.tr(context, field.$2),
                                    maxLines: 2,
                                    json: field.$1.endsWith('Json'),
                                    width: contentWidth,
                                  ),
                              ],
                            ),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                _error!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _saving || _mediaLoading
                        ? null
                        : () => Navigator.pop(context),
                    child: Text(L10n.tr(context, 'trainingCancel')),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _saving || _mediaLoading ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(L10n.tr(context, 'trainingSave')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _formSection(
    BuildContext context,
    String title,
    List<Widget> children,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 12, runSpacing: 10, children: children),
        ],
      ),
    ),
  );

  Widget _field(
    BuildContext context,
    String key,
    String label, {
    bool required = false,
    bool numeric = false,
    bool json = false,
    int maxLines = 1,
    double? width,
  }) => SizedBox(
    width: width,
    child: TextFormField(
      controller: _controller(key),
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        helperText: json ? 'JSON' : null,
        isDense: true,
        contentPadding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
      ),
      validator: (value) {
        if (required && (value == null || value.trim().isEmpty)) {
          return L10n.tr(context, 'trainingArabicName');
        }
        if (json && value != null && value.trim().isNotEmpty) {
          try {
            jsonDecode(value);
          } on FormatException {
            return 'JSON';
          }
        }
        return null;
      },
    ),
  );
}

class _TrainingDetailsDialog extends StatelessWidget {
  const _TrainingDetailsDialog({
    required this.kind,
    required this.record,
    required this.mediaRepository,
  });
  final TrainingCatalogKind kind;
  final Object record;
  final TrainingMediaRepository mediaRepository;

  @override
  Widget build(BuildContext context) {
    final detailSections = switch (record) {
      TrainingExercise value => <(String, List<(String, String?)>)>[
        (
          L10n.tr(context, 'basicInfo'),
          [
            (L10n.tr(context, 'trainingArabicName'), value.nameAr),
            (L10n.tr(context, 'trainingEnglishName'), value.nameEn),
            (L10n.tr(context, 'trainingIcon'), value.icon),
            (L10n.tr(context, 'trainingCategory'), value.category),
          ],
        ),
        (
          L10n.tr(context, 'trainingDetails'),
          [
            (L10n.tr(context, 'trainingDifficulty'), value.difficulty),
            (L10n.tr(context, 'trainingEquipment'), value.equipment),
            (
              L10n.tr(context, 'trainingMovementPattern'),
              value.movementPattern,
            ),
            (L10n.tr(context, 'trainingSetsRange'), value.setsRange),
            (L10n.tr(context, 'trainingRepsRange'), value.repsRange),
            (
              L10n.tr(context, 'trainingRestSeconds'),
              value.restSeconds == null
                  ? null
                  : TopGymDisplayFormat.number(value.restSeconds),
            ),
            (L10n.tr(context, 'trainingTempo'), value.tempo),
            (L10n.tr(context, 'trainingVideoUrl'), value.videoUrl),
            (
              L10n.tr(context, 'trainingHighImpact'),
              L10n.tr(context, value.isHighImpact ? 'yes' : 'no'),
            ),
          ],
        ),
        (
          L10n.tr(context, 'trainingDescriptions'),
          [
            (
              L10n.tr(context, 'trainingDescriptionArabic'),
              value.descriptionAr,
            ),
            (
              L10n.tr(context, 'trainingDescriptionEnglish'),
              value.descriptionEn,
            ),
          ],
        ),
        (
          L10n.tr(context, 'trainingInstructionsAndTips'),
          [
            (
              L10n.tr(context, 'trainingSecondaryMuscles'),
              value.secondaryMusclesJson,
            ),
            (
              L10n.tr(context, 'trainingInstructionsArabic'),
              value.instructionsArJson,
            ),
            (
              L10n.tr(context, 'trainingInstructionsEnglish'),
              value.instructionsEnJson,
            ),
            (L10n.tr(context, 'trainingTipsArabic'), value.tipsArJson),
            (L10n.tr(context, 'trainingTipsEnglish'), value.tipsEnJson),
            (
              L10n.tr(context, 'trainingMistakesArabic'),
              value.commonMistakesArJson,
            ),
            (
              L10n.tr(context, 'trainingMistakesEnglish'),
              value.commonMistakesEnJson,
            ),
          ],
        ),
      ],
      TrainingFood value => <(String, List<(String, String?)>)>[
        (
          L10n.tr(context, 'basicInfo'),
          [
            (L10n.tr(context, 'trainingArabicName'), value.nameAr),
            (L10n.tr(context, 'trainingEnglishName'), value.nameEn),
            (L10n.tr(context, 'foodCategory'), value.category),
            (
              L10n.tr(context, 'foodServingSize'),
              value.servingSize == null
                  ? null
                  : TopGymDisplayFormat.number(value.servingSize),
            ),
            (L10n.tr(context, 'foodServingUnit'), value.servingUnit),
          ],
        ),
        (
          L10n.tr(context, 'foodNutritionValues'),
          [
            (
              L10n.tr(context, 'foodCalories'),
              value.calories == null
                  ? null
                  : TopGymDisplayFormat.number(value.calories),
            ),
            (
              L10n.tr(context, 'foodProtein'),
              value.protein == null
                  ? null
                  : TopGymDisplayFormat.number(value.protein),
            ),
            (
              L10n.tr(context, 'foodCarbs'),
              value.carbs == null
                  ? null
                  : TopGymDisplayFormat.number(value.carbs),
            ),
            (
              L10n.tr(context, 'foodFat'),
              value.fat == null ? null : TopGymDisplayFormat.number(value.fat),
            ),
            (
              L10n.tr(context, 'foodFiber'),
              value.fiber == null
                  ? null
                  : TopGymDisplayFormat.number(value.fiber),
            ),
            (
              L10n.tr(context, 'foodSugar'),
              value.sugar == null
                  ? null
                  : TopGymDisplayFormat.number(value.sugar),
            ),
            (
              L10n.tr(context, 'foodSodium'),
              value.sodium == null
                  ? null
                  : TopGymDisplayFormat.number(value.sodium),
            ),
          ],
        ),
      ],
      TrainingMuscle value => <(String, List<(String, String?)>)>[
        (
          L10n.tr(context, 'basicInfo'),
          [
            (L10n.tr(context, 'trainingArabicName'), value.nameAr),
            (L10n.tr(context, 'trainingEnglishName'), value.nameEn),
            (L10n.tr(context, 'trainingBodyPart'), value.bodyPart),
            (L10n.tr(context, 'trainingIcon'), value.icon),
          ],
        ),
        (
          L10n.tr(context, 'trainingDescriptions'),
          [
            (
              L10n.tr(context, 'trainingDescriptionArabic'),
              value.descriptionAr,
            ),
          ],
        ),
      ],
      _ => const <(String, List<(String, String?)>)>[],
    };
    final ownerId = switch (record) {
      TrainingExercise value => value.id,
      TrainingFood value => value.id,
      TrainingMuscle value => value.id,
      _ => '',
    };
    return AlertDialog(
      title: Text(switch (kind) {
        TrainingCatalogKind.exercises => L10n.tr(context, 'trainingExercises'),
        TrainingCatalogKind.muscles => L10n.tr(context, 'trainingMuscles'),
        TrainingCatalogKind.foods => L10n.tr(context, 'trainingFoods'),
      }),
      content: SizedBox(
        width: math.min(560.0, MediaQuery.sizeOf(context).width - 64),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var index = 0; index < detailSections.length; index++)
                _TrainingDetailSection(
                  title: detailSections[index].$1,
                  fields: detailSections[index].$2,
                  initiallyExpanded:
                      index == 0 ||
                      (kind == TrainingCatalogKind.exercises && index == 1) ||
                      (kind == TrainingCatalogKind.foods && index == 1) ||
                      (kind == TrainingCatalogKind.muscles && index == 1),
                ),
              const SizedBox(height: 14),
              const Divider(),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  L10n.tr(context, 'trainingImageLibrary'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              const SizedBox(height: 8),
              FutureBuilder<List<TrainingLinkedMedia>>(
                future: mediaRepository.listFor(kind: kind, ownerId: ownerId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(12),
                      child: LinearProgressIndicator(),
                    );
                  }
                  if (snapshot.hasError) {
                    return Text(L10n.tr(context, 'trainingLoadError'));
                  }
                  final images = snapshot.data ?? const <TrainingLinkedMedia>[];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (images.isEmpty)
                        Text(L10n.tr(context, 'trainingImageNoLicensedMatch'))
                      else
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final item in images)
                              _TrainingLinkedImageCard(
                                item: item,
                                repository: mediaRepository,
                                label: switch (item.role) {
                                  'start' => L10n.tr(
                                    context,
                                    'trainingImageStart',
                                  ),
                                  'end' => L10n.tr(context, 'trainingImageEnd'),
                                  'map' => L10n.tr(context, 'trainingImageMap'),
                                  'cover' => L10n.tr(
                                    context,
                                    'trainingImageCover',
                                  ),
                                  _ => L10n.tr(context, 'trainingImageGallery'),
                                },
                              ),
                          ],
                        ),
                      FutureBuilder<TrainingMediaCurationNoteView?>(
                        future: mediaRepository.curationNote(
                          kind: kind,
                          ownerId: ownerId,
                        ),
                        builder: (context, noteSnapshot) {
                          final note = noteSnapshot.data;
                          if (note == null) return const SizedBox.shrink();
                          final isEnglish =
                              Localizations.localeOf(context).languageCode ==
                              'en';
                          return Container(
                            margin: const EdgeInsets.only(top: 10),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${L10n.tr(context, 'trainingImageCurationReview')}: ${isEnglish ? note.reasonTextEn : note.reasonTextAr}',
                            ),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(L10n.tr(context, 'trainingCancel')),
        ),
      ],
    );
  }
}

class _TrainingDetailField extends StatelessWidget {
  const _TrainingDetailField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          SelectableText(value, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _TrainingDetailSection extends StatelessWidget {
  const _TrainingDetailSection({
    required this.title,
    required this.fields,
    required this.initiallyExpanded,
  });

  final String title;
  final List<(String, String?)> fields;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      color: colors.surfaceContainerLow,
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        tilePadding: const EdgeInsetsDirectional.fromSTEB(12, 0, 10, 0),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        title: Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final columnWidth = (constraints.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  for (final field in fields)
                    if (field.$2?.trim().isNotEmpty == true)
                      SizedBox(
                        width: field.$2!.length > 52 || field.$2!.contains('\n')
                            ? constraints.maxWidth
                            : columnWidth,
                        child: _TrainingDetailField(
                          label: field.$1,
                          value: _formatTrainingCatalogDetail(field.$2!),
                        ),
                      ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

String _formatTrainingCatalogDetail(String value) {
  try {
    final decoded = jsonDecode(value);
    if (decoded is List || decoded is Map) {
      return const JsonEncoder.withIndent('  ').convert(decoded);
    }
  } on FormatException {
    // Most catalog values are plain text; retain them exactly as stored.
  }
  return value;
}

class _TrainingLinkedImageCard extends StatelessWidget {
  const _TrainingLinkedImageCard({
    required this.item,
    required this.repository,
    required this.label,
  });

  final TrainingLinkedMedia item;
  final TrainingMediaRepository repository;
  final String label;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 180,
    height: 150,
    child: Tooltip(
      message: item.provenance == null
          ? L10n.tr(context, 'trainingImageLicenseUnverified')
          : <String>[
              '${L10n.tr(context, 'trainingImageSource')}: ${item.provenance!.sourceName}',
              if (item.provenance!.sourceUrl?.isNotEmpty == true)
                item.provenance!.sourceUrl!,
              '${L10n.tr(context, 'trainingImageLicense')}: ${item.provenance!.licenseName}',
              if (item.provenance!.licenseUrl?.isNotEmpty == true)
                item.provenance!.licenseUrl!,
              if (item.provenance!.credit?.isNotEmpty == true)
                item.provenance!.credit!,
              if (item.provenance!.attributionText?.isNotEmpty == true)
                item.provenance!.attributionText!,
            ].join('\n'),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: FutureBuilder<Uint8List>(
                future: repository.readImage(item.file),
                builder: (context, snapshot) {
                  if (snapshot.hasData) {
                    return Image.memory(snapshot.data!, fit: BoxFit.contain);
                  }
                  if (snapshot.hasError) {
                    return const Icon(Icons.broken_image_outlined);
                  }
                  return const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
