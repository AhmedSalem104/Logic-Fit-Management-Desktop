import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../../app/services/training_image_storage.dart';
import '../../../app/theme/top_gym_theme.dart';
import '../../../data/local/app_database.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/training_media_repository.dart';
import '../domain/training_catalog_models.dart';

Future<TrainingMediaFile?> showTrainingImageLibraryDialog(
  BuildContext context, {
  required TrainingMediaRepository repository,
  required TrainingCatalogKind kind,
  required bool allowUpload,
  required bool allowDelete,
  bool selectMode = false,
  String? uploadPermissionCode,
}) => showDialog<TrainingMediaFile>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _TrainingImageLibraryDialog(
    repository: repository,
    kind: kind,
    allowUpload: allowUpload,
    allowDelete: allowDelete,
    selectMode: selectMode,
    uploadPermissionCode:
        uploadPermissionCode ?? TrainingMediaRepository.createPermission(kind),
  ),
);

class _TrainingImageLibraryDialog extends StatefulWidget {
  const _TrainingImageLibraryDialog({
    required this.repository,
    required this.kind,
    required this.allowUpload,
    required this.allowDelete,
    required this.selectMode,
    required this.uploadPermissionCode,
  });

  final TrainingMediaRepository repository;
  final TrainingCatalogKind kind;
  final bool allowUpload;
  final bool allowDelete;
  final bool selectMode;
  final String uploadPermissionCode;

  @override
  State<_TrainingImageLibraryDialog> createState() =>
      _TrainingImageLibraryDialogState();
}

class _TrainingImageLibraryDialogState
    extends State<_TrainingImageLibraryDialog> {
  final _search = TextEditingController();
  final Map<String, Future<Uint8List>> _imageBytes = {};
  late Future<List<TrainingMediaAssetView>> _assets;
  String? _error;
  bool _busy = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    _assets = widget.repository.listAssets(kind: widget.kind);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _error = null;
      _assets = widget.repository.listAssets(
        kind: widget.kind,
        query: _search.text,
      );
    });
  }

  Future<void> _upload() async {
    if (!widget.allowUpload || _busy) return;
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Images', extensions: ['jpg', 'jpeg', 'png', 'webp']),
      ],
    );
    if (file == null || !mounted) return;
    final name = file.name.replaceFirst(RegExp(r'\.[^.]+$'), '').trim();
    final metadata = await showDialog<_TrainingImageUploadMetadata>(
      context: context,
      builder: (dialogContext) => _ImageMetadataDialog(
        initialName: name.isEmpty ? _l10n.trainingImageLibrary : name,
      ),
    );
    if (metadata == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final asset = await widget.repository.importImage(
        bytes: await file.readAsBytes(),
        nameAr: metadata.nameAr,
        nameEn: metadata.nameEn,
        attribution: metadata.attribution,
        kind: widget.kind,
        permissionCode: widget.uploadPermissionCode,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _assets = widget.repository.listAssets(
          kind: widget.kind,
          query: _search.text,
        );
      });
      if (widget.selectMode) Navigator.pop(context, asset);
    } on TrainingImageException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = switch (error.failure) {
          TrainingImageFailure.tooLarge => _l10n.trainingImageTooLarge,
          TrainingImageFailure.unsupportedFormat =>
            _l10n.trainingImageUnsupported,
          TrainingImageFailure.invalidImage => _l10n.trainingImageInvalid,
        };
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _l10n.trainingImageUploadError;
      });
    }
  }

  Future<void> _delete(TrainingMediaAssetView item) async {
    if (!widget.allowDelete || item.references > 0 || _busy) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_l10n.trainingImageDeleteUnused),
        content: Text(_l10n.trainingImageDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_l10n.trainingCancel),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_l10n.trainingImageDeleteUnused),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.deleteUnused(
        mediaFileId: item.file.id,
        kind: widget.kind,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _assets = widget.repository.listAssets(
          kind: widget.kind,
          query: _search.text,
        );
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _l10n.trainingImageUploadError;
      });
    }
  }

  Future<void> _preview(TrainingMediaFile file) async {
    try {
      final bytes = await widget.repository.readImage(file);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 900,
              maxHeight: MediaQuery.sizeOf(context).height * .86,
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          file.nameAr,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: _l10n.trainingCancel,
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Flexible(child: Image.memory(bytes, fit: BoxFit.contain)),
                ],
              ),
            ),
          ),
        ),
      );
    } on Object {
      if (mounted) setState(() => _error = _l10n.trainingImageOpenError);
    }
  }

  Future<Uint8List> _loadBytes(TrainingMediaFile file) =>
      _imageBytes.putIfAbsent(file.id, () => widget.repository.readImage(file));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.modal),
      ),
      child: SizedBox(
        width: size.width < 650 ? size.width - 32 : 940,
        height: size.height < 580 ? size.height - 32 : 640,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _l10n.trainingImageLibrary,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _l10n.trainingImageLibrarySubtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.allowUpload)
                    FilledButton.icon(
                      onPressed: _busy ? null : _upload,
                      icon: const Icon(Icons.upload_file_rounded),
                      label: Text(_l10n.trainingImageUpload),
                    ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: _l10n.trainingCancel,
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _search,
                onChanged: (_) => _reload(),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: _l10n.trainingImageSearch,
                  suffixIcon: IconButton(
                    tooltip: _l10n.trainingRefresh,
                    onPressed: () {
                      _search.clear();
                      _reload();
                    },
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _l10n.trainingImageStorageInfo,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ],
              if (_busy) const LinearProgressIndicator(minHeight: 2),
              const SizedBox(height: 8),
              Expanded(
                child: FutureBuilder<List<TrainingMediaAssetView>>(
                  future: _assets,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(child: Text(_l10n.trainingLoadError));
                    }
                    final items = snapshot.data ?? const [];
                    if (items.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.photo_library_outlined,
                              size: 42,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 8),
                            Text(_l10n.trainingImageNoResults),
                          ],
                        ),
                      );
                    }
                    return GridView.builder(
                      key: const ValueKey('training-image-library-grid'),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 220,
                            mainAxisExtent: 270,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                      itemCount: items.length,
                      itemBuilder: (context, index) => _assetCard(items[index]),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _assetCard(TrainingMediaAssetView item) {
    final theme = Theme.of(context);
    final file = item.file;
    final label = item.references == 0
        ? _l10n.trainingImageUnused
        : _l10n.trainingImageUsedCount(item.references);
    final provenance = item.provenance;
    final provenanceLabel = provenance == null
        ? _l10n.trainingImageLicenseUnverified
        : '${provenance.sourceName} · ${provenance.licenseName}';
    final provenanceDetails = provenance == null
        ? _l10n.trainingImageLicenseUnverified
        : <String>[
            '${_l10n.trainingImageSource}: ${provenance.sourceName}',
            if (provenance.sourceUrl?.isNotEmpty == true) provenance.sourceUrl!,
            '${_l10n.trainingImageLicense}: ${provenance.licenseName}',
            if (provenance.licenseUrl?.isNotEmpty == true)
              provenance.licenseUrl!,
            if (provenance.credit?.isNotEmpty == true) provenance.credit!,
            if (provenance.attributionText?.isNotEmpty == true)
              provenance.attributionText!,
          ].join('\n');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: InkWell(
              onTap: () => _preview(file),
              child: FutureBuilder<Uint8List>(
                future: _loadBytes(file),
                builder: (context, snapshot) {
                  if (snapshot.hasData) {
                    return Image.memory(snapshot.data!, fit: BoxFit.contain);
                  }
                  if (snapshot.hasError) {
                    return const Center(
                      child: Icon(Icons.broken_image_outlined, size: 36),
                    );
                  }
                  return const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 10, 2),
            child: Text(
              file.nameAr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              '$label · ${_l10n.trainingImageDimensions(file.width, file.height)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 4, 10, 0),
            child: Tooltip(
              message: provenanceDetails,
              child: Text(
                provenanceLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                if (widget.selectMode)
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: _busy
                          ? null
                          : () => Navigator.pop(context, file),
                      child: Text(_l10n.trainingImageSelect),
                    ),
                  )
                else
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => _preview(file),
                      icon: const Icon(Icons.visibility_outlined, size: 18),
                      label: Text(_l10n.trainingImagePreview),
                    ),
                  ),
                if (widget.allowDelete && item.references == 0)
                  IconButton(
                    tooltip: _l10n.trainingImageDeleteUnused,
                    onPressed: _busy ? null : () => _delete(item),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: theme.colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageMetadataDialog extends StatefulWidget {
  const _ImageMetadataDialog({required this.initialName});
  final String initialName;

  @override
  State<_ImageMetadataDialog> createState() => _ImageMetadataDialogState();
}

class _ImageMetadataDialogState extends State<_ImageMetadataDialog> {
  late final _nameAr = TextEditingController(text: widget.initialName);
  final _nameEn = TextEditingController();
  final _sourceName = TextEditingController();
  final _sourceUrl = TextEditingController();
  final _licenseName = TextEditingController();
  final _licenseUrl = TextEditingController();
  final _credit = TextEditingController();
  final _attribution = TextEditingController();

  @override
  void dispose() {
    _nameAr.dispose();
    _nameEn.dispose();
    _sourceName.dispose();
    _sourceUrl.dispose();
    _licenseName.dispose();
    _licenseUrl.dispose();
    _credit.dispose();
    _attribution.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.trainingImageUpload),
      content: SizedBox(
        width: 480,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 570),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameAr,
                  autofocus: true,
                  maxLength: 180,
                  decoration: InputDecoration(
                    labelText: l10n.trainingImageNameAr,
                  ),
                ),
                TextFormField(
                  controller: _nameEn,
                  maxLength: 180,
                  decoration: InputDecoration(
                    labelText: l10n.trainingImageNameEn,
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    l10n.trainingImageProvenance,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Text(
                  l10n.trainingImageSelectSource,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                TextFormField(
                  controller: _sourceName,
                  maxLength: 240,
                  decoration: InputDecoration(
                    labelText: l10n.trainingImageSource,
                  ),
                ),
                TextFormField(
                  controller: _sourceUrl,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: l10n.trainingImageSourceUrl,
                  ),
                ),
                TextFormField(
                  controller: _licenseName,
                  maxLength: 120,
                  decoration: InputDecoration(
                    labelText: l10n.trainingImageLicense,
                  ),
                ),
                TextFormField(
                  controller: _licenseUrl,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: l10n.trainingImageLicenseUrl,
                  ),
                ),
                TextFormField(
                  controller: _credit,
                  decoration: InputDecoration(
                    labelText: l10n.trainingImageCredit,
                  ),
                ),
                TextFormField(
                  controller: _attribution,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: l10n.trainingImageAttribution,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.trainingCancel),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameAr.text.trim();
            if (name.isEmpty) return;
            Navigator.pop<_TrainingImageUploadMetadata>(
              context,
              _TrainingImageUploadMetadata(
                nameAr: name,
                nameEn: _nameEn.text.trim().isEmpty
                    ? null
                    : _nameEn.text.trim(),
                attribution: TrainingMediaAttribution(
                  sourceName: _sourceName.text.trim().isEmpty
                      ? 'User-provided image'
                      : _sourceName.text.trim(),
                  sourceUrl: _sourceUrl.text.trim().isEmpty
                      ? null
                      : _sourceUrl.text.trim(),
                  licenseName: _licenseName.text.trim().isEmpty
                      ? 'Unverified user-supplied rights'
                      : _licenseName.text.trim(),
                  licenseUrl: _licenseUrl.text.trim().isEmpty
                      ? null
                      : _licenseUrl.text.trim(),
                  credit: _credit.text.trim().isEmpty
                      ? null
                      : _credit.text.trim(),
                  attributionText: _attribution.text.trim().isEmpty
                      ? 'Source and usage rights have not been independently verified.'
                      : _attribution.text.trim(),
                ),
              ),
            );
          },
          child: Text(l10n.trainingSave),
        ),
      ],
    );
  }
}

class _TrainingImageUploadMetadata {
  const _TrainingImageUploadMetadata({
    required this.nameAr,
    required this.nameEn,
    required this.attribution,
  });

  final String nameAr;
  final String? nameEn;
  final TrainingMediaAttribution attribution;
}
