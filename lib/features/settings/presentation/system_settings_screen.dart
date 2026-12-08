import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/navigation/assistant_local_preferences.dart';
import '../../../app/localization/top_gym_text.dart';
import '../../../app/theme/top_gym_motion.dart';
import '../../../app/theme/top_gym_theme.dart';
import '../../../app/widgets/top_gym_notification.dart';
import '../../../app/widgets/top_gym_text_form_field.dart';
import '../../../cloud/supabase_bootstrap.dart';
import '../../../design_system/formatters/top_gym_display_format.dart';
import '../../../domain/app_brand.dart';
import '../domain/system_settings.dart';

class SystemSettingsScreen extends ConsumerStatefulWidget {
  const SystemSettingsScreen({
    required this.actorId,
    required this.canManageProtected,
    this.pickLoginBackgroundImage,
    super.key,
  });

  final String actorId;
  final bool canManageProtected;
  @visibleForTesting
  final Future<XFile?> Function()? pickLoginBackgroundImage;

  @override
  ConsumerState<SystemSettingsScreen> createState() =>
      _SystemSettingsScreenState();
}

enum _SettingsSection {
  appearance,
  club,
  display,
  general,
  synchronization,
  assistant,
}

abstract final class _SettingsLayout {
  static const fieldGap = TopGymSpacing.base;
  static const sectionGap = TopGymSpacing.xl;
  static const cardPadding = TopGymSpacing.lg;
}

class _SystemSettingsScreenState extends ConsumerState<SystemSettingsScreen> {
  // The header and this screen share the same live settings preview. Keeping
  // a second copy here can overwrite a language/theme saved by the header.
  SystemSettings get _draft => ref.read(systemSettingsProvider);
  final _clubName = TextEditingController();
  final _clubPhone = TextEditingController();
  final _clubAddress = TextEditingController();
  bool _saving = false;
  bool _choosingLoginBackground = false;
  final AssistantLocalPreferences _assistantPreferences =
      AssistantLocalPreferences.instance;
  String? _error;
  String? _cachedBackgroundData;
  Uint8List? _cachedBackgroundBytes;
  _SettingsSection _selectedSection = _SettingsSection.appearance;

  bool get _canEditProtected => widget.canManageProtected;

  @override
  void initState() {
    super.initState();
    _assistantPreferences.addListener(_assistantPreferencesChanged);
    _assistantPreferences.load(
      userId: widget.actorId,
      reducedMotion: ref.read(systemSettingsProvider).reduceMotion,
    );
    _syncControllers();
  }

  void _assistantPreferencesChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant SystemSettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.actorId != widget.actorId) {
      _assistantPreferences.load(
        userId: widget.actorId,
        reducedMotion: ref.read(systemSettingsProvider).reduceMotion,
      );
    }
  }

  @override
  void dispose() {
    _assistantPreferences.removeListener(_assistantPreferencesChanged);
    _clubName.dispose();
    _clubPhone.dispose();
    _clubAddress.dispose();
    super.dispose();
  }

  void _syncControllers() {
    _clubName.text = _draft.clubName;
    _clubPhone.text = _draft.clubPhone;
    _clubAddress.text = _draft.clubAddress;
  }

  void _update(SystemSettings value) {
    setState(() {
      _error = null;
    });
    ref.read(systemSettingsProvider.notifier).preview(value);
  }

  Future<void> _save() async {
    if (_saving) return;
    final candidate = _draft.copyWith(
      clubName: _clubName.text.trim(),
      clubPhone: _clubPhone.text.trim(),
      clubAddress: _clubAddress.text.trim(),
    );
    if (!candidate.isValid) {
      setState(() => _error = L10n.tr(context, 'enterAClubNameAndChecke8ed15'));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(systemSettingsProvider.notifier)
          .save(actorId: widget.actorId, value: candidate);
      if (mounted) {
        _syncControllers();
        TopGymNotification.show(
          context,
          L10n.tr(context, 'settingsSavedOnThisDevice9a1438'),
          type: TopGymNotificationType.success,
        );
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error = _readableError(error));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _cancel() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref.read(systemSettingsRepositoryProvider).load();
      if (!mounted) return;
      ref.read(systemSettingsProvider.notifier).preview(saved);
      _syncControllers();
    } on Object catch (error) {
      if (mounted) setState(() => _error = _readableError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _reset() {
    if (!_canEditProtected) return;
    const defaults = SystemSettings();
    _syncControllersFor(defaults);
    _update(defaults);
  }

  Future<void> _chooseLoginBackground() async {
    if (!_canEditProtected || _saving || _choosingLoginBackground) return;
    setState(() {
      _choosingLoginBackground = true;
      _error = null;
    });
    try {
      final selected = widget.pickLoginBackgroundImage != null
          ? await widget.pickLoginBackgroundImage!()
          : await openFile(
              acceptedTypeGroups: const [
                XTypeGroup(
                  label: 'Login background image',
                  extensions: ['jpg', 'jpeg', 'png', 'webp'],
                ),
              ],
              confirmButtonText: L10n.tr(context, 'choosee08ca2'),
            );
      if (selected == null || !mounted) return;
      const maxBytes = 6 * 1024 * 1024;
      final length = await selected.length();
      if (length <= 0 || length > maxBytes) {
        throw const _LoginBackgroundSelectionException('size');
      }
      final bytes = await selected.readAsBytes();
      if (!_isSupportedImage(bytes)) {
        throw const _LoginBackgroundSelectionException('format');
      }
      final encoded = base64Encode(bytes);
      _update(_draft.copyWith(loginBackgroundImageData: encoded));
    } on _LoginBackgroundSelectionException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error.code == 'size'
            ? L10n.tr(context, 'chooseAnImageSmallerThanMbcd9de3')
            : L10n.tr(context, 'chooseAValidJpgPngOr88880c'),
      );
    } on Object {
      if (mounted) {
        setState(
          () => _error = L10n.tr(context, 'couldNotLoadTheSelectedImagef171ba'),
        );
      }
    } finally {
      if (mounted) setState(() => _choosingLoginBackground = false);
    }
  }

  static bool _isSupportedImage(Uint8List bytes) {
    const pngSignature = [137, 80, 78, 71, 13, 10, 26, 10];
    final isPng =
        bytes.length >= pngSignature.length &&
        Iterable<int>.generate(
          pngSignature.length,
        ).every((index) => bytes[index] == pngSignature[index]);
    final isJpeg =
        bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF;
    final isWebp =
        bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP';
    return isPng || isJpeg || isWebp;
  }

  Uint8List? _backgroundBytes(String? encoded) {
    if (encoded == _cachedBackgroundData) return _cachedBackgroundBytes;
    _cachedBackgroundData = encoded;
    try {
      _cachedBackgroundBytes = encoded == null ? null : base64Decode(encoded);
    } on FormatException {
      _cachedBackgroundBytes = null;
    }
    return _cachedBackgroundBytes;
  }

  void _syncControllersFor(SystemSettings settings) {
    _clubName.text = settings.clubName;
    _clubPhone.text = settings.clubPhone;
    _clubAddress.text = settings.clubAddress;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = ref.watch(systemSettingsProvider);
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 840;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          compact ? 14 : 22,
          10,
          compact ? 14 : 22,
          10,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) => Wrap(
                alignment: WrapAlignment.spaceBetween,
                runAlignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: constraints.maxWidth < 720
                        ? constraints.maxWidth
                        : 340,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          L10n.tr(context, 'settings90b6c8'),
                          key: const ValueKey('page-title-settings'),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          L10n.tr(
                            context,
                            'configureThisDeviceAndTheLocal951ffc',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        key: const ValueKey('settings-save'),
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(L10n.tr(context, 'saveSettingsa5b447')),
                      ),
                      OutlinedButton(
                        key: const ValueKey('settings-cancel'),
                        onPressed: _saving ? null : _cancel,
                        child: Text(L10n.tr(context, 'cancele776b0')),
                      ),
                      if (_canEditProtected)
                        TextButton.icon(
                          key: const ValueKey('settings-reset'),
                          onPressed: _saving ? null : _reset,
                          icon: const Icon(Icons.restart_alt_rounded),
                          label: Text(
                            L10n.tr(context, 'restoreDefaultsbdf450'),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              _InlineError(message: _error!),
            ],
            SizedBox(height: compact ? 10 : 12),
            _sectionTabs(context),
            const SizedBox(height: 16),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  key: const ValueKey('settings-scroll-body'),
                  child: AnimatedSwitcher(
                    duration: TopGymMotion.duration(context, TopGymMotion.page),
                    switchInCurve: TopGymMotion.enterCurve,
                    switchOutCurve: TopGymMotion.exitCurve,
                    child: Padding(
                      key: ValueKey(_selectedSection),
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _sectionCard(context, settings, compact),
                    ),
                  ),
                ),
              ),
            ),
            if (!_canEditProtected)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  L10n.tr(context, 'brandAndClubDetailsAreOwnere177f7'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTabs(BuildContext context) {
    final sections = <(_SettingsSection, String, String, IconData)>[
      (
        _SettingsSection.appearance,
        L10n.tr(context, 'appearanceBrandingf64005'),
        'Appearance & identity',
        Icons.palette_outlined,
      ),
      (
        _SettingsSection.club,
        L10n.tr(context, 'clubInformationf7e4f3'),
        'Club details',
        Icons.business_outlined,
      ),
      (
        _SettingsSection.display,
        L10n.tr(context, 'languageDisplayd3a0e6'),
        'Language & display',
        Icons.display_settings_outlined,
      ),
      (
        _SettingsSection.general,
        L10n.tr(context, 'generalPreferencese36b37'),
        'General preferences',
        Icons.tune_rounded,
      ),
      (
        _SettingsSection.synchronization,
        L10n.tr(context, 'synchronizationStatus13ede8'),
        'Sync status',
        Icons.sync_rounded,
      ),
      (
        _SettingsSection.assistant,
        L10n.of(context).isEnglish ? 'AI Assistant' : 'المساعد الذكي',
        'AI Assistant',
        Icons.auto_awesome_rounded,
      ),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: .04),
        borderRadius: BorderRadius.circular(TopGymRadius.medium),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < sections.length; i++) ...[
              Tooltip(
                message: L10n.tr(context, 'settings516bd3', [sections[i].$2]),
                child: ChoiceChip(
                  key: ValueKey('settings-section-${sections[i].$1.name}'),
                  avatar: Icon(sections[i].$4, size: 16),
                  label: Text(sections[i].$2),
                  selected: _selectedSection == sections[i].$1,
                  showCheckmark: false,
                  selectedColor: Theme.of(context).colorScheme.primary,
                  side: BorderSide(
                    color: _selectedSection == sections[i].$1
                        ? Theme.of(context).colorScheme.primary
                        : Colors.transparent,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  visualDensity: VisualDensity.compact,
                  labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: _selectedSection == sections[i].$1
                        ? Theme.of(context).colorScheme.onPrimary
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  mouseCursor: WidgetStateMouseCursor.clickable,
                  onSelected: _saving
                      ? null
                      : (_) =>
                            setState(() => _selectedSection = sections[i].$1),
                ),
              ),
              if (i != sections.length - 1) const SizedBox(width: 4),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionCard(
    BuildContext context,
    SystemSettings value,
    bool compact,
  ) => switch (_selectedSection) {
    _SettingsSection.appearance => _appearanceFields(value, compact),
    _SettingsSection.club => _SettingsCard(
      title: L10n.tr(context, 'clubInformationa779c6'),
      subtitle: L10n.tr(context, 'localClubDetailsAppearInThed49b58'),
      icon: Icons.business_outlined,
      child: _clubFields(value, compact),
    ),
    _SettingsSection.display => _displayFields(value, compact),
    _SettingsSection.general => _generalFields(value, compact),
    _SettingsSection.synchronization => _syncCard(context),
    _SettingsSection.assistant => _assistantCard(context, compact),
  };

  Widget _assistantCard(BuildContext context, bool compact) {
    final prefs = _assistantPreferences;
    final english = L10n.of(context).isEnglish;
    Widget row({
      required String title,
      required String description,
      required bool value,
      required ValueChanged<bool> onChanged,
      IconData? icon,
    }) => SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      secondary: icon == null ? null : Icon(icon),
      title: Text(title),
      subtitle: Text(description),
      value: value,
      onChanged: onChanged,
    );
    return _SettingsCard(
      title: english ? 'Assistant and navigation' : 'المساعد والتنقل',
      subtitle: english
          ? 'Local preferences are saved per user on this device. They do not change permissions or sync data.'
          : 'تُحفظ التفضيلات محليًا لكل مستخدم على هذا الجهاز، ولا تغيّر الصلاحيات أو بيانات المزامنة.',
      icon: Icons.auto_awesome_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingsCardGrid(
            compact: compact,
            children: [
              row(
                title: english
                    ? 'Enable local assistant'
                    : 'تفعيل المساعد المحلي',
                description: english
                    ? 'Screen help and authorized navigation remain available offline.'
                    : 'شرح الشاشات والتنقل المصرح به يظلان متاحين دون إنترنت.',
                value: prefs.localHelpEnabled,
                icon: Icons.support_agent_rounded,
                onChanged: prefs.setLocalHelpEnabled,
              ),
              row(
                title: english
                    ? 'Show floating launcher'
                    : 'إظهار زر المساعد العائم',
                description: english
                    ? 'The sidebar entry remains available when this button is hidden.'
                    : 'يبقى مدخل القائمة الجانبية متاحًا عند إخفاء الزر العائم.',
                value: prefs.launcherVisible,
                icon: Icons.smart_button_outlined,
                onChanged: prefs.setLauncherVisible,
              ),
              row(
                title: english
                    ? 'Launcher attention motion'
                    : 'حركة زر المساعد',
                description: english
                    ? 'A subtle pulse; reduced motion always takes precedence.'
                    : 'نبضة هادئة، مع أولوية إعداد تقليل الحركة.',
                value: prefs.launcherMotion,
                icon: Icons.motion_photos_on_outlined,
                onChanged: prefs.setLauncherMotion,
              ),
              row(
                title: english
                    ? 'Contextual suggestions'
                    : 'اقتراحات حسب الشاشة',
                description: english
                    ? 'Show relevant local help and authorized shortcuts.'
                    : 'عرض مساعدة محلية واختصارات مرتبطة بالسياق.',
                value: prefs.contextualSuggestions,
                icon: Icons.lightbulb_outline_rounded,
                onChanged: prefs.setContextualSuggestions,
              ),
              row(
                title: english
                    ? 'Keep assistant conversation history'
                    : 'حفظ سجل محادثات المساعد',
                description: english
                    ? 'Store conversations securely on this device, scoped to your account, branch, and current permissions.'
                    : 'يحفظ المحادثات بشكل آمن على هذا الجهاز ضمن حسابك والفرع والصلاحيات الحالية.',
                value: prefs.conversationPersistenceEnabled,
                icon: Icons.lock_outline_rounded,
                onChanged: prefs.setConversationPersistenceEnabled,
              ),
              row(
                title: english
                    ? 'Show Favorites in sidebar'
                    : 'إظهار المفضلة في القائمة',
                description: english
                    ? 'User-specific destinations stored locally.'
                    : 'وجهات مفضلة خاصة بالمستخدم ومحفوظة محليًا.',
                value: prefs.showFavorites,
                icon: Icons.star_outline_rounded,
                onChanged: prefs.setShowFavorites,
              ),
              row(
                title: english
                    ? 'Show Recently Visited'
                    : 'إظهار الصفحات الأخيرة',
                description: english
                    ? 'Keeps up to ten route names; no record IDs.'
                    : 'يحفظ أسماء عشر وجهات كحد أقصى دون معرفات سجلات.',
                value: prefs.showRecent,
                icon: Icons.history_rounded,
                onChanged: prefs.setShowRecent,
              ),
              row(
                title: english
                    ? 'Expand sidebar on hover'
                    : 'توسيع القائمة عند المرور',
                description: english
                    ? 'Desktop hover only; touch devices use tap.'
                    : 'على أجهزة سطح المكتب فقط؛ اللمس يستخدم النقر.',
                value: prefs.hoverExpansion,
                icon: Icons.view_sidebar_outlined,
                onChanged: prefs.setHoverExpansion,
              ),
              row(
                title: english
                    ? 'Compact navigation density'
                    : 'كثافة تنقّل مدمجة',
                description: english
                    ? 'Use shorter navigation rows while keeping the same destinations.'
                    : 'تقليل ارتفاع عناصر القائمة مع الإبقاء على الوجهات نفسها.',
                value: prefs.compact,
                icon: Icons.density_small_rounded,
                onChanged: prefs.setCompact,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.width_normal_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  english
                      ? 'Expanded sidebar width'
                      : 'عرض القائمة عند التثبيت',
                ),
              ),
              Text(
                '${prefs.sidebarWidth.round()} px',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
          Slider(
            key: const ValueKey('assistant-sidebar-width'),
            min: 240,
            max: 340,
            divisions: 20,
            value: prefs.sidebarWidth.clamp(240, 340),
            onChanged: prefs.setSidebarWidth,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              english
                  ? 'Cloud AI is not configured. This assistant uses the verified local route registry and does not send application or member data externally.'
                  : 'لم يتم إعداد مزوّد AI سحابي. يعتمد المساعد على سجل المسارات المحلي الموثق ولا يرسل بيانات التطبيق أو الأعضاء إلى جهة خارجية.',
            ),
          ),
        ],
      ),
    );
  }

  Widget _appearanceFields(SystemSettings value, bool compact) {
    final presets = <(ThemePreset, String, Color, Color)>[
      (
        ThemePreset.topGymOrange,
        'Logic Fit Orange',
        TopGymPresetColors.topGymOrange,
        TopGymColors.brandPressed,
      ),
      (
        ThemePreset.premiumPurple,
        'Premium Purple',
        TopGymPresetColors.premiumPurple,
        TopGymPresetColors.topGymOrange,
      ),
      (
        ThemePreset.modernBlue,
        'Modern Blue',
        TopGymPresetColors.modernBlue,
        TopGymPresetColors.emeraldGreen,
      ),
      (
        ThemePreset.emeraldGreen,
        'Emerald Green',
        TopGymPresetColors.emeraldGreen,
        TopGymPresetColors.modernBlue,
      ),
    ];
    final chromeColors = <(String, String, int)>[
      (L10n.t('softCharcoal3e85c8'), 'Soft charcoal', 0xFF252A32),
      (L10n.t('deepNavy1a0fc0'), 'Deep navy', 0xFF27364A),
      (L10n.t('warmIvoryfe77de'), 'Warm ivory', 0xFFF1EEE8),
      (L10n.t('brandOrangee42a49'), 'Brand orange', 0xFFE59500),
    ];

    final presetControls = _SettingsOptionGrid(
      children: presets.map((preset) {
        final selected = value.themePreset == preset.$1;
        return _ThemePresetCard(
          key: ValueKey('settings-preset-${preset.$1.name}'),
          label: preset.$2,
          primary: preset.$3,
          secondary: preset.$4,
          selected: selected,
          enabled: _canEditProtected,
          onTap: !_canEditProtected
              ? null
              : () => _update(
                  value.copyWith(
                    themePreset: preset.$1,
                    primaryColor: preset.$3.toARGB32(),
                    secondaryColor: preset.$4.toARGB32(),
                  ),
                ),
        );
      }).toList(),
    );
    final colorControls = _SettingsOptionGrid(
      children: [
        _ColorChoice(
          label: L10n.tr(context, 'primaryColorf5a58e'),
          color: Color(value.primaryColor),
          enabled: _canEditProtected,
          onChanged: (color) => _update(
            value.copyWith(
              primaryColor: color.toARGB32(),
              themePreset: ThemePreset.custom,
            ),
          ),
        ),
        _ColorChoice(
          label: L10n.tr(context, 'secondaryColorfca9ef'),
          color: Color(value.secondaryColor),
          enabled: _canEditProtected,
          onChanged: (color) => _update(
            value.copyWith(
              secondaryColor: color.toARGB32(),
              themePreset: ThemePreset.custom,
            ),
          ),
        ),
        _ColorChoice(
          key: const ValueKey('settings-sidebar-color'),
          label: L10n.tr(context, 'sidebarColor0cec4b'),
          color: value.sidebarColor == 0
              ? Theme.of(context).colorScheme.surface
              : Color(value.sidebarColor),
          enabled: _canEditProtected,
          onChanged: (color) =>
              _update(value.copyWith(sidebarColor: color.toARGB32())),
        ),
        _ColorChoice(
          key: const ValueKey('settings-navbar-color'),
          label: L10n.tr(context, 'topBarColor86a0ad'),
          color: value.navbarColor == 0
              ? value.sidebarColor == 0
                    ? Theme.of(context).colorScheme.surface
                    : Color(value.sidebarColor)
              : Color(value.navbarColor),
          enabled: _canEditProtected,
          onChanged: (color) =>
              _update(value.copyWith(navbarColor: color.toARGB32())),
        ),
      ],
    );
    final navigationControls = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ChoiceChip(
          key: const ValueKey('settings-chrome-colors-match'),
          mouseCursor: WidgetStateMouseCursor.clickable,
          label: Text(L10n.tr(context, 'matchTopBarToSidebar93c0d0')),
          selected: value.navbarColor == 0,
          onSelected: _canEditProtected
              ? (_) => _update(value.copyWith(navbarColor: 0))
              : null,
        ),
        for (final swatch in chromeColors)
          ActionChip(
            key: ValueKey(
              'settings-chrome-color-${swatch.$3.toRadixString(16)}',
            ),
            mouseCursor: WidgetStateMouseCursor.clickable,
            avatar: CircleAvatar(backgroundColor: Color(swatch.$3), radius: 8),
            label: Text(swatch.$1),
            onPressed: _canEditProtected
                ? () => _update(
                    value.copyWith(
                      sidebarColor: swatch.$3,
                      navbarColor: swatch.$3,
                    ),
                  )
                : null,
          ),
      ],
    );
    final templates = _SettingsCard(
      key: const ValueKey('settings-group-appearance-presets'),
      title: L10n.tr(context, 'brandAppearancePresetsfa8694'),
      subtitle: L10n.tr(context, 'chooseAPaletteAndTheDefault7cdaf9'),
      icon: Icons.auto_awesome_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          presetControls,
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 8),
          Wrap(
            key: const ValueKey('settings-theme-mode'),
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                L10n.tr(context, 'defaultAppearance94d85f'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              for (final mode in [
                ('system', L10n.t('followSystem88528b'), 'System'),
                ('light', L10n.t('light1dccac'), 'Light'),
                ('dark', L10n.t('dark7766dc'), 'Dark'),
              ])
                ChoiceChip(
                  key: ValueKey('settings-theme-${mode.$1}'),
                  label: Text(mode.$2),
                  selected: value.themeMode == mode.$1,
                  showCheckmark: false,
                  onSelected: _saving
                      ? null
                      : (_) => _update(value.copyWith(themeMode: mode.$1)),
                ),
            ],
          ),
        ],
      ),
    );
    final colorsCard = _SettingsCard(
      key: const ValueKey('settings-group-appearance-colors'),
      title: L10n.tr(context, 'systemNavigationColors41145b'),
      subtitle: L10n.tr(context, 'customizeBrandSidebarAndTopBarcf4a23'),
      icon: Icons.palette_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          colorControls,
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 8),
          KeyedSubtree(
            key: const ValueKey('settings-group-appearance-navigation'),
            child: navigationControls,
          ),
        ],
      ),
    );
    final preview = _SettingsCard(
      key: const ValueKey('settings-group-appearance-preview'),
      title: L10n.tr(context, 'livePreviewb0cb8e'),
      subtitle: L10n.tr(context, 'reviewColorsAndContrastBeforeSavingce28e9'),
      icon: Icons.visibility_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LivePreview(
            primary: Color(value.primaryColor),
            secondary: Color(value.secondaryColor),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          _SettingsGroupHeading(
            key: const ValueKey('settings-group-appearance-login-background'),
            icon: Icons.image_outlined,
            title: L10n.tr(context, 'loginBackgroundce6368'),
            subtitle: L10n.tr(context, 'deviceLocalImageUpToMb3dd7b3'),
          ),
          const SizedBox(height: 8),
          _loginBackgroundField(value.loginBackgroundImageData),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final controls = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            templates,
            const SizedBox(height: _SettingsLayout.sectionGap),
            colorsCard,
          ],
        );
        final scale = MediaQuery.textScalerOf(context).scale(1);
        if (constraints.maxWidth < 720 * scale.clamp(1, 1.3)) {
          return Column(
            key: const ValueKey('settings-appearance-stacked'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              controls,
              const SizedBox(height: _SettingsLayout.sectionGap),
              preview,
            ],
          );
        }
        return Row(
          key: const ValueKey('settings-appearance-columns'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: controls),
            const SizedBox(width: _SettingsLayout.sectionGap),
            Expanded(flex: 2, child: preview),
          ],
        );
      },
    );
  }

  Widget _loginBackgroundField(String? imageData) {
    final theme = Theme.of(context);
    final bytes = _backgroundBytes(imageData);
    Widget image() => bytes == null
        ? Image.asset(
            'assets/images/login_gym_background_v2.jpg',
            fit: BoxFit.cover,
          )
        : Image.memory(
            bytes,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Image.asset(
              'assets/images/login_gym_background_v2.jpg',
              fit: BoxFit.cover,
            ),
          );

    final preview = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            image(),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0x990D1117)],
                ),
              ),
            ),
            PositionedDirectional(
              start: 12,
              bottom: 10,
              child: Text(
                L10n.tr(context, 'loginBackgroundPreview6bd0a6'),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('settings-login-background-choose'),
              onPressed:
                  !_canEditProtected || _saving || _choosingLoginBackground
                  ? null
                  : _chooseLoginBackground,
              icon: _choosingLoginBackground
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.upload_file_rounded),
              label: Text(L10n.tr(context, 'uploadImage8ebd6c')),
            ),
            TextButton.icon(
              key: const ValueKey('settings-login-background-reset'),
              onPressed: !_canEditProtected || _saving || imageData == null
                  ? null
                  : () => _update(
                      _draft.copyWith(clearLoginBackgroundImage: true),
                    ),
              icon: const Icon(Icons.restore_rounded),
              label: Text(L10n.tr(context, 'useDefaultImagef0d4fa')),
            ),
          ],
        ),
      ],
    );

    return Column(
      key: const ValueKey('settings-login-background-field'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [preview, const SizedBox(height: 8), controls],
    );
  }

  Widget _clubFields(SystemSettings value, bool compact) => _ResponsiveFields(
    compact: compact,
    fullWidthIndexes: const {2},
    children: [
      _SettingsField(
        label: L10n.tr(context, 'clubNamef628b2'),
        child: TextField(
          key: const ValueKey('settings-club-name'),
          controller: _clubName,
          enabled: _canEditProtected,
          maxLength: 120,
          decoration: const InputDecoration(),
          onChanged: (text) => _update(_draft.copyWith(clubName: text)),
        ),
      ),
      _SettingsField(
        label: L10n.tr(context, 'contactPhone3175e2'),
        child: TextField(
          key: const ValueKey('settings-club-phone'),
          controller: _clubPhone,
          enabled: _canEditProtected,
          maxLength: 30,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(),
          onChanged: (text) => _update(_draft.copyWith(clubPhone: text)),
        ),
      ),
      _SettingsField(
        label: L10n.tr(context, 'addressbaffa4'),
        child: TextField(
          key: const ValueKey('settings-club-address'),
          controller: _clubAddress,
          enabled: _canEditProtected,
          maxLength: 240,
          decoration: const InputDecoration(),
          onChanged: (text) => _update(_draft.copyWith(clubAddress: text)),
        ),
      ),
    ],
  );

  Widget _displayFields(SystemSettings value, bool compact) {
    final languageAndLocale = _SettingsCard(
      key: const ValueKey('settings-display-locale-card'),
      title: L10n.tr(context, 'applicationLanguage9a6e57'),
      subtitle: L10n.tr(
        context,
        'theInterfaceDirectionChangesImmediatelyWith20a2ac',
      ),
      icon: Icons.translate_rounded,
      child: _SettingsFormColumn(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            key: const ValueKey('settings-group-display-language'),
            label: L10n.tr(context, 'applicationLanguaged76522'),
            child: InputDecorator(
              key: const ValueKey('settings-language'),
              decoration: const InputDecoration(
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              child: Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    key: const ValueKey('settings-language-ar'),
                    mouseCursor: WidgetStateMouseCursor.clickable,
                    selected: value.locale == 'ar',
                    label: Text(L10n.t('arabic997063')),
                    onSelected: _canEditProtected
                        ? (_) => _update(value.copyWith(locale: 'ar'))
                        : null,
                  ),
                  ChoiceChip(
                    key: const ValueKey('settings-language-en'),
                    mouseCursor: WidgetStateMouseCursor.clickable,
                    selected: value.locale == 'en',
                    label: const Text('English'),
                    onSelected: _canEditProtected
                        ? (_) => _update(value.copyWith(locale: 'en'))
                        : null,
                  ),
                ],
              ),
            ),
          ),
          _SettingsGroupHeading(
            key: const ValueKey('settings-group-display-date-time'),
            icon: Icons.schedule_rounded,
            title: L10n.tr(context, 'dateTimea7bc8a'),
            subtitle: L10n.tr(context, 'chooseFormatsThatFitYourDaily528c7c'),
          ),
          _SettingsField(
            label: L10n.tr(context, 'dateFormat61b1ec'),
            child: DropdownButtonFormField<String>(
              key: const ValueKey('settings-date-format'),
              initialValue: value.dateFormat,
              decoration: const InputDecoration(),
              items: [
                DropdownMenuItem(
                  value: 'dd/MM/yyyy',
                  child: Text(L10n.tr(context, 'dayMonthYear239f89')),
                ),
                DropdownMenuItem(
                  value: 'yyyy/MM/dd',
                  child: Text(L10n.tr(context, 'yearMonthDay3278ea')),
                ),
              ],
              onChanged: !_canEditProtected
                  ? null
                  : (format) => format == null
                        ? null
                        : _update(value.copyWith(dateFormat: format)),
            ),
          ),
          _SwitchField(
            title: L10n.tr(context, 'useHourTimefcf102'),
            value: value.use24HourTime,
            enabled: _canEditProtected,
            onChanged: (enabled) =>
                _update(value.copyWith(use24HourTime: enabled)),
          ),
        ],
      ),
    );
    final tableAndMotion = _SettingsCard(
      key: const ValueKey('settings-display-tables-card'),
      title: L10n.tr(context, 'tablesListsbf61f6'),
      subtitle: L10n.tr(context, 'setTheDefaultPageSizeAnd9659d9'),
      icon: Icons.table_rows_outlined,
      child: _SettingsFormColumn(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingsField(
            label: L10n.tr(context, 'defaultRowsPerPage3a6147'),
            child: DropdownButtonFormField<int>(
              key: const ValueKey('settings-default-page-size'),
              initialValue: value.defaultPageSize,
              decoration: const InputDecoration(),
              items: const [5, 10, 25, 50]
                  .map(
                    (size) => DropdownMenuItem(
                      value: size,
                      child: Text(TopGymDisplayFormat.number(size)),
                    ),
                  )
                  .toList(),
              onChanged: !_canEditProtected
                  ? null
                  : (size) => size == null
                        ? null
                        : _update(value.copyWith(defaultPageSize: size)),
            ),
          ),
          _SettingsField(
            label: L10n.tr(context, 'displayDensity54b4ce'),
            child: DropdownButtonFormField<SettingsDensity>(
              key: const ValueKey('settings-density'),
              initialValue: value.density,
              decoration: const InputDecoration(),
              items: [
                DropdownMenuItem(
                  value: SettingsDensity.compact,
                  child: Text(L10n.tr(context, 'compact388058')),
                ),
                DropdownMenuItem(
                  value: SettingsDensity.comfortable,
                  child: Text(L10n.tr(context, 'comfortable924e7a')),
                ),
              ],
              onChanged: !_canEditProtected
                  ? null
                  : (density) => density == null
                        ? null
                        : _update(value.copyWith(density: density)),
            ),
          ),
          _SettingsGroupHeading(
            key: const ValueKey('settings-group-display-motion'),
            icon: Icons.accessibility_new_rounded,
            title: L10n.tr(context, 'accessibilityMotione3bcee'),
            subtitle: L10n.tr(
              context,
              'reduceTransitionsAndRespectTheWindowsb3b85b',
            ),
          ),
          _SwitchField(
            key: const ValueKey('settings-reduce-motion'),
            title: L10n.tr(context, 'reduceMotionf0efe7'),
            description: L10n.tr(
              context,
              'reduceNonEssentialLogicFitInterface2ab804',
            ),
            value: value.reduceMotion,
            enabled: _canEditProtected,
            onChanged: (enabled) =>
                _update(value.copyWith(reduceMotion: enabled)),
          ),
        ],
      ),
    );
    return _SettingsCardGrid(
      compact: compact,
      children: [languageAndLocale, tableAndMotion],
    );
  }

  Widget _generalFields(SystemSettings value, bool compact) {
    final startup = _SettingsCard(
      key: const ValueKey('settings-general-startup-card'),
      title: L10n.tr(context, 'startupb7c33d'),
      subtitle: L10n.tr(context, 'chooseTheFirstScreenAfterSigningd78787'),
      icon: Icons.home_work_outlined,
      child: _SettingsFormColumn(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingsField(
            label: L10n.tr(context, 'startupScreenca5c36'),
            child: DropdownButtonFormField<String>(
              key: const ValueKey('settings-start-page'),
              initialValue: value.defaultPageId,
              decoration: const InputDecoration(),
              items: [
                for (final id in [
                  'dashboard',
                  'members',
                  'attendance',
                  'packages',
                  'prices',
                  'membership-types',
                  'settings',
                ])
                  DropdownMenuItem(
                    value: id,
                    child: Text(topGymRouteLabel(context, id)),
                  ),
              ],
              onChanged: !_canEditProtected
                  ? null
                  : (page) => page == null
                        ? null
                        : _update(value.copyWith(defaultPageId: page)),
            ),
          ),
          _SwitchField(
            title: L10n.tr(context, 'inAppNotificationsec0eb1'),
            value: value.inAppNotifications,
            enabled: _canEditProtected,
            onChanged: (enabled) =>
                _update(value.copyWith(inAppNotifications: enabled)),
          ),
        ],
      ),
    );
    final confirmations = _SettingsCard(
      key: const ValueKey('settings-general-confirmations-card'),
      title: L10n.tr(context, 'confirmations517da1'),
      subtitle: L10n.tr(
        context,
        'askForConfirmationBeforeSensitiveActions33a86d',
      ),
      icon: Icons.security_outlined,
      child: _SettingsFormColumn(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SwitchField(
            title: L10n.tr(
              context,
              'confirmBeforeDeletionOrCancellationa232dc',
            ),
            value: value.confirmSensitiveOperations,
            enabled: _canEditProtected,
            onChanged: (enabled) =>
                _update(value.copyWith(confirmSensitiveOperations: enabled)),
          ),
        ],
      ),
    );
    final about = _SettingsCard(
      key: const ValueKey('settings-general-about-card'),
      title: L10n.tr(context, 'aboutThisApp152594'),
      subtitle: L10n.tr(
        context,
        'versionAndDeviceLocalConfigurationInformation912619',
      ),
      icon: Icons.info_outline_rounded,
      child: ListTile(
        key: const ValueKey('settings-group-general-about'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.info_outline_rounded),
        title: const Text(AppBrand.name),
        subtitle: Text(L10n.tr(context, 'versionDeviceLocalSettingsb638c1')),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SettingsCardGrid(compact: compact, children: [startup, confirmations]),
        const SizedBox(height: _SettingsLayout.sectionGap),
        about,
      ],
    );
  }

  Widget _syncCard(BuildContext context) {
    final repository = ref.watch(systemSettingsRepositoryProvider);
    final client = ref.watch(supabaseSyncServiceProvider);
    final clock = ref.watch(businessClockProvider);
    final environment = SupabaseBootstrap.isConfigured
        ? 'Development'
        : L10n.tr(context, 'notConfigured09498f');
    return _SettingsCard(
      title: L10n.tr(context, 'synchronizationStatus13ede8'),
      subtitle: L10n.tr(context, 'monitoringOnlyThisScreenDoesNot2b955a'),
      icon: Icons.sync_rounded,
      child: FutureBuilder<List<Object?>>(
        future: Future.wait<Object?>([
          repository.pendingOperations(),
          repository.repairRequiredOperations(),
          repository.lastAcknowledgedAt(),
        ]),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: LinearProgressIndicator(),
            );
          }
          final pending = snapshot.data![0] as int;
          final repair = snapshot.data![1] as int;
          final last = snapshot.data![2] as DateTime?;
          final configured = client != null;
          final status = !configured
              ? L10n.tr(context, 'localSyncNotConfigured612a72')
              : repair > 0
              ? L10n.tr(context, 'needsReviewa02b82')
              : pending > 0
              ? L10n.tr(context, 'pendingOperations9d38e1')
              : L10n.tr(context, 'configuredLiveConnectionUnconfirmed54fc8a');
          final colors = Theme.of(context).colorScheme;
          final statusColor = !configured
              ? colors.onSurfaceVariant
              : repair > 0
              ? colors.error
              : pending > 0
              ? colors.tertiary
              : colors.primary;
          final received = last == null
              ? L10n.tr(context, 'none87e8e1')
              : '${TopGymDisplayFormat.date(clock.cairoDate(last))} ${TopGymDisplayFormat.time(clock.cairoLocalDateTime(last))}';
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SettingsStatusGrid(
                children: [
                  _SyncStatusCard(
                    key: const ValueKey('settings-sync-status'),
                    label: L10n.tr(context, 'statusd63704'),
                    value: status,
                    icon: configured
                        ? Icons.sync_rounded
                        : Icons.cloud_off_outlined,
                    color: statusColor,
                  ),
                  _SyncStatusCard(
                    key: const ValueKey('settings-sync-pending'),
                    label: L10n.tr(context, 'pendingOperations9d38e1'),
                    value: TopGymDisplayFormat.number(pending),
                    icon: Icons.pending_actions_rounded,
                    color: pending > 0 ? colors.tertiary : colors.primary,
                  ),
                  _SyncStatusCard(
                    key: const ValueKey('settings-sync-review'),
                    label: L10n.tr(context, 'needsReviewa02b82'),
                    value: TopGymDisplayFormat.number(repair),
                    icon: Icons.rate_review_outlined,
                    color: repair > 0 ? colors.error : colors.primary,
                  ),
                  _SyncStatusCard(
                    key: const ValueKey('settings-sync-last-receipt'),
                    label: L10n.tr(context, 'lastServerReceiptf95583'),
                    value: received,
                    icon: Icons.schedule_rounded,
                    color: colors.onSurfaceVariant,
                  ),
                  _SyncStatusCard(
                    key: const ValueKey('settings-sync-environment'),
                    label: L10n.tr(context, 'cloudEnvironmentb28ad6'),
                    value: environment,
                    icon: Icons.cloud_outlined,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        L10n.tr(context, 'aServerReceiptConfirmsThatAn55d53f'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _readableError(Object error) {
    if (error is SettingsValidationException) {
      return L10n.of(context).error(error.message);
    }
    return L10n.tr(context, 'couldNotSaveSettingsLocallyYour0f481e');
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(_SettingsLayout.cardPadding),
        child: Theme(
          data: theme.copyWith(
            inputDecorationTheme: theme.inputDecorationTheme.copyWith(
              isDense: false,
              contentPadding: const EdgeInsetsDirectional.fromSTEB(
                12,
                12,
                12,
                12,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: _SettingsLayout.sectionGap),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsField extends StatelessWidget {
  const _SettingsField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      TopGymFormFieldLayout(label: label, child: child);
}

class _SettingsFormColumn extends StatelessWidget {
  const _SettingsFormColumn({
    required this.children,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
  });

  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: crossAxisAlignment,
    children: [
      for (var index = 0; index < children.length; index++) ...[
        if (index != 0) const SizedBox(height: _SettingsLayout.fieldGap),
        children[index],
      ],
    ],
  );
}

class _SettingsGroupHeading extends StatelessWidget {
  const _SettingsGroupHeading({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 8, bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              icon,
              size: 17,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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

class _ResponsiveFields extends StatelessWidget {
  const _ResponsiveFields({
    required this.children,
    required this.compact,
    this.fullWidthIndexes = const {},
  });
  final List<Widget> children;
  final bool compact;
  final Set<int> fullWidthIndexes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = compact
          ? 1
          : constraints.maxWidth > 760
          ? 2
          : 1;
      final childWidth =
          (constraints.maxWidth - (columns - 1) * TopGymSpacing.base) / columns;
      return Wrap(
        spacing: TopGymSpacing.base,
        runSpacing: _SettingsLayout.fieldGap,
        children: [
          for (var index = 0; index < children.length; index++)
            Builder(
              builder: (context) {
                final child = children[index];
                final width =
                    child is _SettingsGroupHeading ||
                        fullWidthIndexes.contains(index)
                    ? constraints.maxWidth
                    : childWidth;
                return SizedBox(width: width, child: child);
              },
            ),
        ],
      );
    },
  );
}

class _SettingsCardGrid extends StatelessWidget {
  const _SettingsCardGrid({required this.children, required this.compact});

  final List<Widget> children;
  final bool compact;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final columns = !compact && constraints.maxWidth >= 760 * scale ? 2 : 1;
      final width =
          (constraints.maxWidth - (columns - 1) * _SettingsLayout.sectionGap) /
          columns;
      return Wrap(
        spacing: _SettingsLayout.sectionGap,
        runSpacing: _SettingsLayout.sectionGap,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

class _SettingsStatusGrid extends StatelessWidget {
  const _SettingsStatusGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final columns = constraints.maxWidth >= 900 * scale
          ? 3
          : constraints.maxWidth >= 560 * scale
          ? 2
          : 1;
      final gap = TopGymSpacing.sm;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

class _SyncStatusCard extends StatelessWidget {
  const _SyncStatusCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 92),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: .7)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: color,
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

/// Two balanced columns, reverting to one for narrow cards or enlarged text.
class _SettingsOptionGrid extends StatelessWidget {
  const _SettingsOptionGrid({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final columns = constraints.maxWidth >= 380 * scale ? 2 : 1;
      final width =
          (constraints.maxWidth - (columns - 1) * TopGymSpacing.sm) / columns;
      return Wrap(
        spacing: TopGymSpacing.sm,
        runSpacing: TopGymSpacing.sm,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

class _ThemePresetCard extends StatelessWidget {
  const _ThemePresetCard({
    super.key,
    required this.label,
    required this.primary,
    required this.secondary,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final Color primary;
  final Color secondary;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final outline = selected ? primary : scheme.outlineVariant;

    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: label,
      child: Tooltip(
        message: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            mouseCursor: enabled ? SystemMouseCursors.click : null,
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: TopGymMotion.duration(context, TopGymMotion.selection),
              curve: TopGymMotion.sidebarFlowCurve,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: selected
                    ? primary.withValues(alpha: .075)
                    : scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: outline.withValues(alpha: selected ? 1 : .65),
                  width: selected ? 2 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ThemePresetPreview(
                    primary: primary,
                    secondary: secondary,
                    surface: scheme.surface,
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: selected ? primary : scheme.onSurface,
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedContainer(
                        duration: TopGymMotion.duration(
                          context,
                          TopGymMotion.selection,
                        ),
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: selected ? scheme.surface : Colors.transparent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected ? primary : scheme.outlineVariant,
                          ),
                        ),
                        child: selected
                            ? Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: primary,
                              )
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemePresetPreview extends StatelessWidget {
  const _ThemePresetPreview({
    required this.primary,
    required this.secondary,
    required this.surface,
  });

  final Color primary;
  final Color secondary;
  final Color surface;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(9),
    child: SizedBox(
      height: 52,
      child: ColoredBox(
        color: surface,
        child: Row(
          children: [
            SizedBox(
              width: 35,
              child: ColoredBox(
                color: primary,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(7, 9, 7, 9),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _PreviewLine(color: Colors.white.withValues(alpha: .9)),
                      _PreviewLine(color: Colors.white.withValues(alpha: .55)),
                      _PreviewLine(color: Colors.white.withValues(alpha: .55)),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(9, 7, 9, 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Container(
                        width: 43,
                        height: 7,
                        decoration: BoxDecoration(
                          color: secondary,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(
                          child: _PreviewLine(
                            color: primary.withValues(alpha: .22),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: _PreviewLine(
                            color: secondary.withValues(alpha: .42),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: _PreviewLine(
                            color: primary.withValues(alpha: .72),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PreviewLine extends StatelessWidget {
  const _PreviewLine({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    height: 5,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(5),
    ),
  );
}

class _ColorChoice extends StatelessWidget {
  const _ColorChoice({
    super.key,
    required this.label,
    required this.color,
    required this.enabled,
    required this.onChanged,
  });
  final String label;
  final Color color;
  final bool enabled;
  final ValueChanged<Color> onChanged;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    key: key,
    onPressed: enabled
        ? () async {
            final selected = await showTopGymDialog<Color>(
              context: context,
              builder: (_) =>
                  _ColorPickerDialog(initialColor: color, title: label),
            );
            if (selected != null) onChanged(selected);
          }
        : null,
    style: OutlinedButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.onSurface,
      backgroundColor: Theme.of(
        context,
      ).colorScheme.primary.withValues(alpha: .025),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    ),
    child: Row(
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(width: 8),
        Text(
          '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
          textDirection: TextDirection.ltr,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ],
    ),
  );
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.initialColor, required this.title});
  final Color initialColor;
  final String title;
  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late HSVColor _color;
  @override
  void initState() {
    super.initState();
    _color = HSVColor.fromColor(widget.initialColor);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SizedBox(
      width: 360,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 40,
            decoration: BoxDecoration(
              color: _color.toColor(),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          _slider(
            L10n.tr(context, 'huecc6596'),
            _color.hue,
            0,
            360,
            (v) => _color = _color.withHue(v),
          ),
          _slider(
            L10n.tr(context, 'saturationecb252'),
            _color.saturation,
            0,
            1,
            (v) => _color = _color.withSaturation(v),
          ),
          _slider(
            L10n.tr(context, 'lightnessb4b4d3'),
            _color.value,
            .2,
            1,
            (v) => _color = _color.withValue(v),
          ),
          Text(L10n.tr(context, 'textContrastAutomaticallyUsesBlackOr3bccd0')),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(L10n.tr(context, 'cancele776b0')),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _color.toColor()),
        child: Text(L10n.tr(context, 'chooseColor9d7bba')),
      ),
    ],
  );

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> update,
  ) => Row(
    children: [
      SizedBox(width: 72, child: Text(label)),
      Expanded(
        child: Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onChanged: (next) => setState(() => update(next)),
        ),
      ),
    ],
  );
}

class _LivePreview extends StatelessWidget {
  const _LivePreview({required this.primary, required this.secondary});
  final Color primary;
  final Color secondary;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(L10n.tr(context, 'buttonPreview07d9be')),
        DecoratedBox(
          decoration: BoxDecoration(
            color: primary,
            borderRadius: BorderRadius.circular(TopGymRadius.medium),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              L10n.tr(context, 'primary1e7603'),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color:
                    ThemeData.estimateBrightnessForColor(primary) ==
                        Brightness.dark
                    ? Colors.white
                    : Colors.black,
              ),
            ),
          ),
        ),
        Chip(
          label: Text(L10n.tr(context, 'secondary68604c')),
          backgroundColor: secondary.withValues(alpha: .14),
        ),
      ],
    ),
  );
}

class _SwitchField extends StatelessWidget {
  const _SwitchField({
    super.key,
    required this.title,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.description,
  });
  final String title;
  final String? description;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
    contentPadding: EdgeInsets.zero,
    dense: false,
    visualDensity: VisualDensity.standard,
    horizontalTitleGap: 12,
    minTileHeight: description == null ? 56 : 68,
    title: Text(title),
    subtitle: description == null ? null : Text(description!),
    value: value,
    onChanged: enabled ? onChanged : null,
  );
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      L10n.of(context).feedback(message),
      style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
    ),
  );
}

class _LoginBackgroundSelectionException implements Exception {
  const _LoginBackgroundSelectionException(this.code);

  final String code;
}
