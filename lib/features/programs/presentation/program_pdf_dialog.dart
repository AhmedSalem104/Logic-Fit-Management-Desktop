import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../../app/navigation/app_route_registry.dart';
import '../../../app/navigation/guided_workflow_engine.dart';
import '../../../app/services/logic_fit_print_service.dart';
import '../../../app/services/training_image_storage.dart';
import '../../../features/settings/domain/system_settings.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../domain/program_print_models.dart';

Future<void> showProgramPdfDialog(
  BuildContext context, {
  required SystemSettings settings,
  required String title,
  required String subject,
  required String? personPhone,
  required String branchName,
  required String coachName,
  required int version,
  required DateTime? startDate,
  required DateTime? endDate,
  required List<(String, String)> details,
  required List<ProgramPrintSection> sections,
  bool initialLandscape = false,
  bool nutritionExportProfiles = false,
  bool workoutExportProfiles = false,
  String? assistantWorkflowPrefix,
  VoidCallback? onPdfOperationSucceeded,
  LogicFitPrintService? printService,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _ProgramPdfDialog(
    settings: settings,
    title: title,
    subject: subject,
    personPhone: personPhone,
    branchName: branchName,
    coachName: coachName,
    version: version,
    startDate: startDate,
    endDate: endDate,
    details: details,
    sections: sections,
    initialLandscape: initialLandscape,
    nutritionExportProfiles: nutritionExportProfiles,
    workoutExportProfiles: workoutExportProfiles,
    assistantWorkflowPrefix: assistantWorkflowPrefix,
    onPdfOperationSucceeded: onPdfOperationSucceeded,
    printService: printService ?? const LogicFitPrintService(),
  ),
);

class _ProgramPdfDialog extends StatefulWidget {
  const _ProgramPdfDialog({
    required this.settings,
    required this.title,
    required this.subject,
    required this.personPhone,
    required this.branchName,
    required this.coachName,
    required this.version,
    required this.startDate,
    required this.endDate,
    required this.details,
    required this.sections,
    required this.initialLandscape,
    required this.nutritionExportProfiles,
    required this.workoutExportProfiles,
    required this.assistantWorkflowPrefix,
    required this.onPdfOperationSucceeded,
    required this.printService,
  });

  final SystemSettings settings;
  final String title;
  final String subject;
  final String? personPhone;
  final String branchName;
  final String coachName;
  final int version;
  final DateTime? startDate;
  final DateTime? endDate;
  final List<(String, String)> details;
  final List<ProgramPrintSection> sections;
  final bool initialLandscape;
  final bool nutritionExportProfiles;
  final bool workoutExportProfiles;
  final String? assistantWorkflowPrefix;
  final VoidCallback? onPdfOperationSucceeded;
  final LogicFitPrintService printService;

  @override
  State<_ProgramPdfDialog> createState() => _ProgramPdfDialogState();
}

class _ProgramPdfDialogState extends State<_ProgramPdfDialog> {
  late final LogicFitPrintService _service;
  late final Set<int> _selected = widget.sections.indices.toSet();
  late bool _landscape;
  bool _includeImages = false;
  bool _professional = false;
  int _workoutProfile = 0;
  bool _busy = false;
  late Future<Uint8List> _pdf;
  bool _pdfInitialized = false;
  Locale? _pdfLocale;

  String t(String key) => L10n.tr(context, key);

  bool _isVisible(int index) {
    if (!widget.sections[index].professionalOnly) return true;
    if (widget.nutritionExportProfiles) return _professional;
    if (widget.workoutExportProfiles) return _workoutProfile == 2;
    return true;
  }

  @override
  void initState() {
    super.initState();
    _service = widget.printService;
    _landscape = widget.initialLandscape;
    _includeImages = widget.workoutExportProfiles;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context);
    if (!_pdfInitialized || locale != _pdfLocale) {
      _pdfInitialized = true;
      _pdfLocale = locale;
      _pdf = _buildPdf();
    }
  }

  bool get _hasImages => widget.sections.any(
    (section) =>
        section.images.any(
          (pair) =>
              pair.startPath != null ||
              pair.endPath != null ||
              pair.startBytes != null ||
              pair.endBytes != null,
        ) ||
        section.foodRows.any((row) => row.imagePath != null),
  );

  Future<List<ProgramPrintSection>> _sectionsWithImages() async {
    final storage = TrainingImageStorage.local();
    final result = <ProgramPrintSection>[];
    for (var index = 0; index < widget.sections.length; index++) {
      if (!_selected.contains(index) || !_isVisible(index)) continue;
      final section = widget.sections[index];
      final images = <ProgramPrintImagePair>[];
      for (final pair in _includeImages ? section.images : const []) {
        Uint8List? start;
        Uint8List? end;
        try {
          if (pair.startPath != null) {
            start = await storage.read(pair.startPath!);
          }
          if (pair.endPath != null) end = await storage.read(pair.endPath!);
        } on Object {
          // An unavailable local image is omitted; all text and tables remain.
        }
        images.add(pair.resolved(start: start, end: end));
      }
      final foodRows = <ProgramPrintFoodRow>[];
      for (final row in section.foodRows) {
        Uint8List? bytes;
        try {
          if (_includeImages && row.imagePath != null) {
            bytes = await storage.read(row.imagePath!);
          }
        } on Object {
          // Keep the meal table if an optional food image is unavailable.
        }
        foodRows.add(row.resolved(bytes));
      }
      result.add(section.resolvedImages(images).resolvedFoodRows(foodRows));
    }
    return result;
  }

  Future<Uint8List> _buildPdf() async => _service.buildProgramPdf(
    settings: widget.settings,
    title: widget.nutritionExportProfiles
        ? '${widget.title} — ${t(_professional ? 'nutritionProfessionalReport' : 'nutritionClientPlan')}'
        : widget.workoutExportProfiles
        ? '${widget.title} — ${t(_workoutProfile == 0
              ? 'workoutPdfIllustrated'
              : _workoutProfile == 1
              ? 'workoutPdfCompact'
              : 'workoutPdfCoach')}'
        : widget.title,
    subject: widget.subject,
    branchName: widget.branchName,
    coachName: widget.coachName,
    version: widget.version,
    details: [
      ...widget.details,
      if (widget.personPhone?.isNotEmpty == true)
        (t('programPhone'), widget.personPhone!),
      if (widget.startDate != null)
        (t('programStartDate'), _date(widget.startDate!)),
      if (widget.endDate != null) (t('programEndDate'), _date(widget.endDate!)),
    ],
    sections: await _sectionsWithImages(),
    landscape: _landscape,
  );

  String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  void _refresh() {
    setState(() => _pdf = _buildPdf());
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final path = await _service.savePdf(
        bytes: await _pdf,
        suggestedName:
            '${widget.title.replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '-')}-${widget.nutritionExportProfiles
                ? (_professional ? 'professional' : 'client')
                : widget.workoutExportProfiles
                ? (_workoutProfile == 0
                      ? 'illustrated'
                      : _workoutProfile == 1
                      ? 'compact'
                      : 'coach')
                : 'plan'}-v${widget.version}.pdf',
      );
      if (mounted && path != null) {
        widget.onPdfOperationSucceeded?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${t('programPdfSaved')}: $path')),
        );
      }
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(L10n.of(context).error(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _print() async {
    setState(() => _busy = true);
    try {
      final printed = await _service.printPdf(await _pdf);
      if (printed) widget.onPdfOperationSucceeded?.call();
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(L10n.of(context).error(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(18),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: size.width > 1250 ? 1180 : size.width - 36,
        height: size.height > 900 ? 820 : size.height - 36,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 10, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: t('programCancel'),
                        onPressed: _busy ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (widget.nutritionExportProfiles) ...[
                        SegmentedButton<bool>(
                          segments: [
                            ButtonSegment(
                              value: false,
                              icon: const Icon(Icons.restaurant_menu_rounded),
                              label: Text(t('nutritionClientPlan')),
                            ),
                            ButtonSegment(
                              value: true,
                              icon: const Icon(Icons.analytics_outlined),
                              label: Text(t('nutritionProfessionalReport')),
                            ),
                          ],
                          selected: {_professional},
                          onSelectionChanged: (value) {
                            setState(() {
                              _professional = value.first;
                              _pdf = _buildPdf();
                            });
                          },
                        ),
                      ],
                      if (widget.workoutExportProfiles)
                        SegmentedButton<int>(
                          key: const ValueKey('workout-pdf-profiles'),
                          segments: [
                            ButtonSegment(
                              value: 0,
                              icon: const Icon(Icons.image_outlined),
                              label: Text(t('workoutPdfIllustrated')),
                            ),
                            ButtonSegment(
                              value: 1,
                              icon: const Icon(Icons.table_rows_rounded),
                              label: Text(t('workoutPdfCompact')),
                            ),
                            ButtonSegment(
                              value: 2,
                              icon: const Icon(Icons.school_outlined),
                              label: Text(t('workoutPdfCoach')),
                            ),
                          ],
                          selected: {_workoutProfile},
                          onSelectionChanged: (value) {
                            setState(() {
                              _workoutProfile = value.first;
                              _includeImages = _workoutProfile != 1;
                              _pdf = _buildPdf();
                            });
                          },
                        ),
                      SegmentedButton<bool>(
                        segments: [
                          ButtonSegment(
                            value: false,
                            label: Text(t('programPdfPortrait')),
                          ),
                          ButtonSegment(
                            value: true,
                            label: Text(t('programPdfLandscape')),
                          ),
                        ],
                        selected: {_landscape},
                        onSelectionChanged: (value) {
                          _landscape = value.first;
                          _refresh();
                        },
                      ),
                      if (widget.assistantWorkflowPrefix == null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton.icon(
                              onPressed: _busy ? null : _save,
                              icon: const Icon(Icons.save_alt_rounded),
                              label: Text(t('programPdfSave')),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: _busy ? null : _print,
                              icon: const Icon(Icons.print_outlined),
                              label: Text(t('programPdfPrint')),
                            ),
                          ],
                        )
                      else
                        GuideTarget(
                          id: 'program.${widget.assistantWorkflowPrefix}.pdf.actions',
                          route: widget.assistantWorkflowPrefix == 'workout'
                              ? AppRouteId.workoutPlans
                              : AppRouteId.nutritionPlans,
                          explanationAr:
                              'احفظ نسخة PDF أو أرسلها للطباعة. يكتمل الإرشاد بعد نجاح العملية الفعلية.',
                          explanationEn:
                              'Save a PDF copy or send it to print. Guidance completes after the operation succeeds.',
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton.icon(
                                onPressed: _busy ? null : _save,
                                icon: const Icon(Icons.save_alt_rounded),
                                label: Text(t('programPdfSave')),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: _busy ? null : _print,
                                icon: const Icon(Icons.print_outlined),
                                label: Text(t('programPdfPrint')),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            ExpansionTile(
              dense: true,
              title: Text(t('programPdfSections')),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (
                        var index = 0;
                        index < widget.sections.length;
                        index++
                      )
                        if (_isVisible(index))
                          FilterChip(
                            label: Text(widget.sections[index].title),
                            selected: _selected.contains(index),
                            onSelected: (value) {
                              value
                                  ? _selected.add(index)
                                  : _selected.remove(index);
                              if (_selected.isEmpty) _selected.add(index);
                              _refresh();
                            },
                          ),
                    ],
                  ),
                ),
                if (_hasImages)
                  SwitchListTile.adaptive(
                    key: const ValueKey('program-pdf-include-images'),
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    title: Text(t('programPdfIncludeImages')),
                    value: _includeImages,
                    onChanged: (value) {
                      setState(() {
                        _includeImages = value;
                        _pdf = _buildPdf();
                      });
                    },
                  ),
              ],
            ),
            const Divider(height: 1),
            Expanded(
              child: widget.assistantWorkflowPrefix == null
                  ? PdfPreview(
                      build: (_) => _pdf,
                      canChangePageFormat: false,
                      canChangeOrientation: false,
                      allowSharing: false,
                      allowPrinting: false,
                      canDebug: false,
                      pdfFileName: 'LogicFit-Plan-v${widget.version}.pdf',
                      loadingWidget: const Center(
                        child: CircularProgressIndicator(),
                      ),
                    )
                  : GuideTarget(
                      id: 'program.${widget.assistantWorkflowPrefix}.pdf.preview',
                      route: widget.assistantWorkflowPrefix == 'workout'
                          ? AppRouteId.workoutPlans
                          : AppRouteId.nutritionPlans,
                      explanationAr:
                          'معاينة المستند قبل الحفظ أو الطباعة. راجع الاسم والمستفيد ورقم الإصدار ومحتوى الصفحات.',
                      explanationEn:
                          'Preview the document before saving or printing. Check the plan, beneficiary, version, and page contents.',
                      child: PdfPreview(
                        build: (_) => _pdf,
                        canChangePageFormat: false,
                        canChangeOrientation: false,
                        allowSharing: false,
                        allowPrinting: false,
                        canDebug: false,
                        pdfFileName: 'LogicFit-Plan-v${widget.version}.pdf',
                        loadingWidget: const Center(
                          child: CircularProgressIndicator(),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

extension on List<ProgramPrintSection> {
  Iterable<int> get indices sync* {
    for (var i = 0; i < length; i++) {
      yield i;
    }
  }
}
