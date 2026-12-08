import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/top_gym_theme.dart';
import '../../../app/widgets/top_gym_notification.dart';
import '../../../app/widgets/user_avatar.dart';
import '../../../app/widgets/member_photo_picker.dart';
import '../../../app/services/member_photo_storage.dart';
import '../../../domain/phone_validation_service.dart';
import '../data/users_access_repository.dart';
import '../../../l10n/logic_fit_localizations.dart';
import '../../../security/local_auth_service.dart';

Future<void> showMyProfileDialog({
  required BuildContext context,
  required WidgetRef ref,
  required LocalStaffSession actor,
  required ValueChanged<LocalStaffSession> onUpdated,
}) async {
  try {
    final account = await ref
        .read(usersAccessRepositoryProvider)
        .getOwnAccount(actor: actor);
    if (!context.mounted) return;
    final updated = await showDialog<LocalStaffSession>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _MyProfileDialog(
        actor: actor,
        account: account,
        auth: ref.read(localAuthServiceProvider),
      ),
    );
    if (updated != null) {
      onUpdated(updated);
      if (context.mounted) {
        TopGymNotification.show(
          context,
          L10n.tr(context, 'profileSaved'),
          type: TopGymNotificationType.success,
        );
      }
    }
  } on Object {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(L10n.tr(context, 'profileSaveFailed'))),
    );
  }
}

class _MyProfileDialog extends StatefulWidget {
  const _MyProfileDialog({
    required this.actor,
    required this.account,
    required this.auth,
  });
  final LocalStaffSession actor;
  final UserAccessIdentity account;
  final LocalAuthService auth;

  @override
  State<_MyProfileDialog> createState() => _MyProfileDialogState();
}

class _MyProfileDialogState extends State<_MyProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _saving = false;
  String? _error;
  Uint8List? _photoBytes;
  bool _photoChanged = false;
  bool _removePhoto = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.account.displayName);
    _phone = TextEditingController(text: widget.account.phone ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _currentPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    if (_saving) return;
    final selection = await showMemberPhotoPicker(
      context,
      currentPath: _photoChanged ? null : widget.account.photoPath,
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
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    StoredMemberPhoto? savedPhoto;
    try {
      final nextPassword = _newPassword.text.isEmpty ? null : _newPassword.text;
      if (_photoChanged && _photoBytes != null) {
        savedPhoto = await MemberPhotoStorage.local().save(_photoBytes!);
      }
      final updated = await widget.auth.updateOwnProfile(
        actor: widget.actor,
        displayName: _name.text.trim(),
        phone: _phone.text,
        currentPassword: _currentPassword.text,
        newPassword: nextPassword,
        photoChanged: _photoChanged,
        photoPath: _removePhoto ? null : savedPhoto?.path,
        photoSizeBytes: _removePhoto ? null : savedPhoto?.sizeBytes,
      );
      if (_photoChanged && widget.account.photoPath != null) {
        try {
          await MemberPhotoStorage.local().delete(widget.account.photoPath!);
        } on Object {
          // The account's committed local path is authoritative.
        }
      }
      if (mounted) Navigator.pop(context, updated);
    } on Object catch (error) {
      if (savedPhoto != null) {
        try {
          await MemberPhotoStorage.local().delete(savedPhoto.path);
        } on Object {
          // Keep the existing account photo available for retry.
        }
      }
      if (!mounted) return;
      final message = error.toString().toLowerCase();
      setState(() {
        _error = message.contains('current password')
            ? L10n.tr(context, 'profileSaveFailed')
            : message.contains('phone') || message.contains('الهاتف')
            ? L10n.tr(context, 'egyptianPhoneInvalid')
            : L10n.tr(context, 'profileSaveFailed');
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.all(22),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(TopGymRadius.modal),
    ),
    child: SizedBox(
      width: 560,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  UserAvatar(
                    photoPath: _photoChanged
                        ? (_removePhoto ? null : widget.account.photoPath)
                        : widget.account.photoPath,
                    imageBytes: _photoChanged && !_removePhoto
                        ? _photoBytes
                        : null,
                    size: 32,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      L10n.tr(context, 'profile'),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: L10n.tr(context, 'cancel'),
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  UserAvatar(
                    photoPath: _photoChanged
                        ? (_removePhoto ? null : widget.account.photoPath)
                        : widget.account.photoPath,
                    imageBytes: _photoChanged && !_removePhoto
                        ? _photoBytes
                        : null,
                    size: 56,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      L10n.tr(context, 'memberPhotoStorageLocation'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _pickPhoto,
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: Text(L10n.tr(context, 'choosePhotoFromDevice')),
                  ),
                  if (_photoChanged
                      ? !_removePhoto
                      : widget.account.photoPath != null)
                    IconButton(
                      tooltip: L10n.tr(context, 'removeMemberPhoto'),
                      onPressed: _saving
                          ? null
                          : () => setState(() {
                              _photoChanged = true;
                              _photoBytes = null;
                              _removePhoto = true;
                            }),
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _name,
                enabled: !_saving,
                decoration: InputDecoration(
                  labelText: L10n.tr(context, 'accountName'),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? L10n.tr(context, 'nameIsRequired0925fc')
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: widget.account.username,
                readOnly: true,
                decoration: InputDecoration(
                  labelText: L10n.tr(context, 'loginName'),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                enabled: !_saving,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: L10n.tr(context, 'phoneOptional'),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) return null;
                  return PhoneValidationService.validate(value) == null
                      ? null
                      : L10n.tr(context, 'egyptianPhoneInvalid');
                },
              ),
              const SizedBox(height: 18),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  L10n.tr(context, 'changePassword'),
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _currentPassword,
                enabled: !_saving,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: L10n.tr(context, 'currentPassword'),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _newPassword,
                enabled: !_saving,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: L10n.tr(context, 'newPassword'),
                  helperText: L10n.tr(context, 'passwordStrengthHint'),
                ),
                validator: (value) =>
                    value != null && value.isNotEmpty && value.length < 12
                    ? L10n.tr(context, 'passwordMustBeAtLeastCharactersa72123')
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _confirmPassword,
                enabled: !_saving,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: L10n.tr(context, 'confirmPassword'),
                ),
                validator: (value) =>
                    _newPassword.text.isNotEmpty && value != _newPassword.text
                    ? L10n.tr(context, 'passwordsDoNotMatch')
                    : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: Text(L10n.tr(context, 'cancel')),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    key: const ValueKey('my-profile-save'),
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox.square(
                            dimension: 17,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(L10n.tr(context, 'saveProfile')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class RequiredPasswordChangePage extends StatefulWidget {
  const RequiredPasswordChangePage({
    required this.busy,
    required this.error,
    required this.onSubmit,
    super.key,
  });

  final bool busy;
  final String? error;
  final Future<void> Function(String temporary, String next) onSubmit;

  @override
  State<RequiredPasswordChangePage> createState() =>
      _RequiredPasswordChangePageState();
}

class _RequiredPasswordChangePageState
    extends State<RequiredPasswordChangePage> {
  final _formKey = GlobalKey<FormState>();
  final _temporary = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _temporary.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock_reset_rounded,
                      size: 44,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      L10n.tr(context, 'requiredPasswordTitle'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      L10n.tr(context, 'requiredPasswordText'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    TextFormField(
                      controller: _temporary,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: L10n.tr(context, 'temporaryPassword'),
                      ),
                      validator: (value) => value == null || value.isEmpty
                          ? L10n.tr(context, 'passwordIsRequired0f7b7b')
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _next,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: L10n.tr(context, 'newPassword'),
                        helperText: L10n.tr(context, 'passwordStrengthHint'),
                      ),
                      validator: (value) => value == null || value.length < 12
                          ? L10n.tr(
                              context,
                              'passwordMustBeAtLeastCharactersa72123',
                            )
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _confirm,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: L10n.tr(context, 'confirmPassword'),
                      ),
                      validator: (value) => value != _next.text
                          ? L10n.tr(context, 'passwordsDoNotMatch')
                          : null,
                    ),
                    if (widget.error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        widget.error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      key: const ValueKey('required-password-submit'),
                      onPressed: widget.busy
                          ? null
                          : () {
                              if (_formKey.currentState!.validate()) {
                                widget.onSubmit(_temporary.text, _next.text);
                              }
                            },
                      icon: widget.busy
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.lock_open_rounded),
                      label: Text(L10n.tr(context, 'continueAction')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
