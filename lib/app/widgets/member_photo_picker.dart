import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../l10n/logic_fit_localizations.dart';
import '../services/member_photo_storage.dart';
import '../theme/top_gym_theme.dart';
import 'user_avatar.dart';

class MemberPhotoSelection {
  const MemberPhotoSelection({
    this.bytes,
    this.remove = false,
    this.changed = false,
  });

  final Uint8List? bytes;
  final bool remove;
  final bool changed;
}

Future<MemberPhotoSelection?> showMemberPhotoPicker(
  BuildContext context, {
  required String? currentPath,
  Uint8List? currentBytes,
}) => showDialog<MemberPhotoSelection>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _MemberPhotoPickerDialog(
    currentPath: currentPath,
    currentBytes: currentBytes,
  ),
);

class _MemberPhotoPickerDialog extends StatefulWidget {
  const _MemberPhotoPickerDialog({
    required this.currentPath,
    this.currentBytes,
  });
  final String? currentPath;
  final Uint8List? currentBytes;

  @override
  State<_MemberPhotoPickerDialog> createState() =>
      _MemberPhotoPickerDialogState();
}

class _MemberPhotoPickerDialogState extends State<_MemberPhotoPickerDialog> {
  late Uint8List? _draft = widget.currentBytes;
  bool _remove = false;
  bool _changed = false;
  String? _error;
  bool _busy = false;

  Future<void> _chooseFile() async {
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: MemberPhotoPickerText.supportedImages(context),
          extensions: const ['jpg', 'jpeg', 'png', 'webp'],
        ),
      ],
    );
    if (file == null || !mounted) return;
    await _prepare(file.readAsBytes());
  }

  Future<void> _prepare(Future<Uint8List> bytesFuture) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final prepared = MemberPhotoStorage.prepare(await bytesFuture);
      if (!mounted) return;
      setState(() {
        _draft = prepared;
        _remove = false;
        _changed = true;
        _busy = false;
      });
    } on MemberPhotoException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = switch (error.failure) {
          MemberPhotoFailure.tooLarge => MemberPhotoPickerText.tooLargeMessage(
            context,
          ),
          MemberPhotoFailure.unsupportedFormat =>
            MemberPhotoPickerText.unsupportedMessage(context),
          MemberPhotoFailure.invalidImage =>
            MemberPhotoPickerText.invalidMessage(context),
        };
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = MemberPhotoPickerText.invalidMessage(context);
        _busy = false;
      });
    }
  }

  Future<void> _openCamera() async {
    final bytes = await showDialog<Uint8List>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _MemberCameraCaptureDialog(),
    );
    if (bytes == null || !mounted) return;
    await _prepare(Future.value(bytes));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = MemberPhotoPickerText(context);
    final theme = Theme.of(context);
    final hasPhoto = _draft != null || (!_remove && widget.currentPath != null);
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TopGymRadius.modal),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * .88,
          minWidth: MediaQuery.sizeOf(context).width < 600
              ? MediaQuery.sizeOf(context).width - 40
              : 420,
        ),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.title,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.cancel,
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_draft != null)
                ClipOval(
                  child: Image.memory(
                    _draft!,
                    width: 184,
                    height: 184,
                    fit: BoxFit.cover,
                  ),
                )
              else
                UserAvatar(
                  photoPath: _remove ? null : widget.currentPath,
                  size: 184,
                ),
              const SizedBox(height: 14),
              Text(
                hasPhoto ? l10n.preview : l10n.none,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.localStorage,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                ),
              ],
              if (_busy) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ],
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _chooseFile,
                    icon: const Icon(Icons.image_outlined),
                    label: Text(l10n.choose),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _openCamera,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(l10n.camera),
                  ),
                  if (hasPhoto)
                    TextButton.icon(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _draft = null;
                              _remove = true;
                              _changed = true;
                              _error = null;
                            }),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: Text(l10n.remove),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    child: Text(l10n.cancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.pop(
                            context,
                            MemberPhotoSelection(
                              bytes: _draft,
                              remove: _remove,
                              changed: _changed,
                            ),
                          ),
                    child: Text(l10n.save),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MemberCameraCaptureDialog extends StatefulWidget {
  const _MemberCameraCaptureDialog();

  @override
  State<_MemberCameraCaptureDialog> createState() =>
      _MemberCameraCaptureDialogState();
}

class _MemberCameraCaptureDialogState
    extends State<_MemberCameraCaptureDialog> {
  CameraController? _controller;
  Uint8List? _captured;
  String? _error;
  bool _starting = true;
  bool _capturing = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _error = MemberPhotoPickerText.cameraUnavailableMessage(context);
            _starting = false;
          });
        }
        return;
      }
      final controller = CameraController(
        cameras.first,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _starting = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = MemberPhotoPickerText.cameraErrorMessage(context);
          _starting = false;
        });
      }
    }
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || _capturing) return;
    setState(() => _capturing = true);
    try {
      final file = await controller.takePicture();
      final bytes = MemberPhotoStorage.prepare(await file.readAsBytes());
      if (mounted) {
        setState(() {
          _captured = bytes;
          _capturing = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _capturing = false;
          _error = MemberPhotoPickerText.cameraErrorMessage(context);
        });
      }
    }
  }

  Future<void> _close() async {
    final controller = _controller;
    _controller = null;
    if (controller != null) await controller.dispose();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _usePhoto() async {
    final bytes = _captured;
    if (bytes == null) return;
    final controller = _controller;
    _controller = null;
    if (controller != null) await controller.dispose();
    if (mounted) Navigator.pop(context, bytes);
  }

  @override
  void dispose() {
    final controller = _controller;
    if (controller != null) controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = MemberPhotoPickerText(context);
    final theme = Theme.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.camera,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.cancel,
                    onPressed: _capturing ? null : _close,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Center(
                  child: _starting
                      ? const CircularProgressIndicator()
                      : _captured != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.memory(_captured!, fit: BoxFit.contain),
                        )
                      : _controller?.value.isInitialized == true
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: CameraPreview(_controller!),
                        )
                      : Icon(
                          Icons.no_photography_outlined,
                          size: 64,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  if (_captured != null)
                    OutlinedButton.icon(
                      onPressed: _capturing
                          ? null
                          : () => setState(() => _captured = null),
                      icon: const Icon(Icons.replay_rounded),
                      label: Text(l10n.retake),
                    ),
                  if (_captured == null)
                    FilledButton.icon(
                      onPressed: _controller == null || _capturing
                          ? null
                          : _capture,
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(l10n.capture),
                    )
                  else
                    FilledButton.icon(
                      onPressed: _usePhoto,
                      icon: const Icon(Icons.check_rounded),
                      label: Text(l10n.save),
                    ),
                  TextButton(
                    onPressed: _capturing ? null : _close,
                    child: Text(l10n.cancel),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MemberPhotoPickerText {
  MemberPhotoPickerText(this.context);
  final BuildContext context;

  static String supportedImages(BuildContext context) =>
      MemberPhotoPickerText(context).supported;
  static String tooLargeMessage(BuildContext context) =>
      MemberPhotoPickerText(context).tooLarge;
  static String unsupportedMessage(BuildContext context) =>
      MemberPhotoPickerText(context).unsupported;
  static String invalidMessage(BuildContext context) =>
      MemberPhotoPickerText(context).invalid;
  static String cameraUnavailableMessage(BuildContext context) =>
      MemberPhotoPickerText(context).cameraUnavailable;
  static String cameraErrorMessage(BuildContext context) =>
      MemberPhotoPickerText(context).cameraError;

  String get title => L10n.tr(context, 'memberPhoto');
  String get supported => L10n.tr(context, 'supportedMemberPhotoFormats');
  String get choose => L10n.tr(context, 'choosePhotoFromDevice');
  String get camera => L10n.tr(context, 'takeMemberPhoto');
  String get remove => L10n.tr(context, 'removeMemberPhoto');
  String get save => L10n.tr(context, 'saveMemberPhoto');
  String get cancel => L10n.tr(context, 'cancelPhotoEditing');
  String get preview => L10n.tr(context, 'memberPhotoPreview');
  String get none => L10n.tr(context, 'memberPhotoNotSelected');
  String get localStorage => L10n.tr(context, 'memberPhotoStorageLocation');
  String get cameraUnavailable =>
      L10n.tr(context, 'memberPhotoCameraUnavailable');
  String get cameraError => L10n.tr(context, 'memberPhotoCameraError');
  String get unsupported => L10n.tr(context, 'memberPhotoUnsupportedFormat');
  String get invalid => L10n.tr(context, 'memberPhotoInvalidImage');
  String get tooLarge => L10n.tr(context, 'memberPhotoTooLarge');
  String get capture => L10n.tr(context, 'memberPhotoCapture');
  String get retake => L10n.tr(context, 'memberPhotoRetake');
}
