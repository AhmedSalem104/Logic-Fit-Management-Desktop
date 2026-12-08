import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../domain/app_brand.dart';

enum ThemePreset {
  topGymOrange,
  premiumPurple,
  modernBlue,
  emeraldGreen,
  custom,
}

enum SettingsDensity { compact, comfortable }

/// Device-local settings. These values are deliberately not part of the sync
/// outbox; settings on one front-desk computer do not silently propagate.
class SystemSettings {
  const SystemSettings({
    this.schemaVersion = currentSchemaVersion,
    this.primaryColor = 0xFFE59500,
    this.secondaryColor = 0xFF4338CA,
    // 0 means follow the current theme surface until a custom sidebar color is
    // selected. This keeps existing installations visually unchanged.
    this.sidebarColor = 0x00000000,
    // Keep both workspace surfaces on the theme surface until the owner picks
    // coordinated custom colors in Settings.
    this.navbarColor = 0x00000000,
    this.themePreset = ThemePreset.topGymOrange,
    this.themeMode = 'system',
    this.clubName = AppBrand.name,
    this.clubPhone = '',
    this.clubAddress = '',
    this.locale = 'ar',
    this.dateFormat = 'dd/MM/yyyy',
    this.use24HourTime = true,
    this.defaultPageId = 'dashboard',
    this.defaultPageSize = 5,
    this.density = SettingsDensity.comfortable,
    this.inAppNotifications = true,
    this.reduceMotion = false,
    this.confirmSensitiveOperations = true,
    this.loginBackgroundImageData,
  });

  // Settings are stored as extensible key/value entries. New optional keys
  // use defaults when absent, so this version bump needs no SQLite migration.
  static const currentSchemaVersion = 4;

  final int schemaVersion;
  final int primaryColor;
  final int secondaryColor;
  final int sidebarColor;
  final int navbarColor;
  final ThemePreset themePreset;
  final String themeMode;
  final String clubName;
  final String clubPhone;
  final String clubAddress;
  final String locale;
  final String dateFormat;
  final bool use24HourTime;
  final String defaultPageId;
  final int defaultPageSize;
  final SettingsDensity density;
  final bool inAppNotifications;
  final bool reduceMotion;
  final bool confirmSensitiveOperations;

  /// Base64 encoded local image. Kept in device settings and excluded from
  /// synchronization and audit payloads.
  final String? loginBackgroundImageData;

  SystemSettings copyWith({
    int? primaryColor,
    int? secondaryColor,
    int? sidebarColor,
    int? navbarColor,
    ThemePreset? themePreset,
    String? themeMode,
    String? clubName,
    String? clubPhone,
    String? clubAddress,
    String? locale,
    String? dateFormat,
    bool? use24HourTime,
    String? defaultPageId,
    int? defaultPageSize,
    SettingsDensity? density,
    bool? inAppNotifications,
    bool? reduceMotion,
    bool? confirmSensitiveOperations,
    String? loginBackgroundImageData,
    bool clearLoginBackgroundImage = false,
  }) => SystemSettings(
    schemaVersion: currentSchemaVersion,
    primaryColor: primaryColor ?? this.primaryColor,
    secondaryColor: secondaryColor ?? this.secondaryColor,
    sidebarColor: sidebarColor ?? this.sidebarColor,
    navbarColor: navbarColor ?? this.navbarColor,
    themePreset: themePreset ?? this.themePreset,
    themeMode: themeMode ?? this.themeMode,
    clubName: clubName ?? this.clubName,
    clubPhone: clubPhone ?? this.clubPhone,
    clubAddress: clubAddress ?? this.clubAddress,
    locale: locale ?? this.locale,
    dateFormat: dateFormat ?? this.dateFormat,
    use24HourTime: use24HourTime ?? this.use24HourTime,
    defaultPageId: defaultPageId ?? this.defaultPageId,
    defaultPageSize: defaultPageSize ?? this.defaultPageSize,
    density: density ?? this.density,
    inAppNotifications: inAppNotifications ?? this.inAppNotifications,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    confirmSensitiveOperations:
        confirmSensitiveOperations ?? this.confirmSensitiveOperations,
    loginBackgroundImageData: clearLoginBackgroundImage
        ? null
        : loginBackgroundImageData ?? this.loginBackgroundImageData,
  );

  Map<String, String> toStorageMap() => {
    'system_settings.schema_version': '$currentSchemaVersion',
    'system_settings.primary_color': _hex(primaryColor),
    'system_settings.secondary_color': _hex(secondaryColor),
    'system_settings.sidebar_color': _hex(sidebarColor),
    'system_settings.navbar_color': _hex(navbarColor),
    'system_settings.theme_preset': themePreset.name,
    'system_settings.theme_mode': themeMode,
    'system_settings.club_name': clubName.trim(),
    'system_settings.club_phone': clubPhone.trim(),
    'system_settings.club_address': clubAddress.trim(),
    'system_settings.locale': locale,
    'system_settings.date_format': dateFormat,
    'system_settings.time_24h': '$use24HourTime',
    'system_settings.default_page': defaultPageId,
    'system_settings.default_page_size': '$defaultPageSize',
    'system_settings.density': density.name,
    'system_settings.notifications': '$inAppNotifications',
    'system_settings.reduce_motion': '$reduceMotion',
    'system_settings.confirm_sensitive': '$confirmSensitiveOperations',
    'system_settings.login_background_image_data':
        loginBackgroundImageData ?? '',
  };

  /// Avoid copying the full image into audit JSON; record only its hash.
  Map<String, String> toAuditMap() {
    final values = toStorageMap();
    final imageData = values.remove(
      'system_settings.login_background_image_data',
    );
    values['system_settings.login_background_image_sha256'] =
        imageData == null || imageData.isEmpty
        ? ''
        : sha256.convert(base64Decode(imageData)).toString();
    return values;
  }

  factory SystemSettings.fromStorageMap(Map<String, String> values) {
    T read<T>(String key, T fallback, T Function(String) parse) {
      try {
        final value = values['system_settings.$key'];
        return value == null ? fallback : parse(value);
      } on Object {
        return fallback;
      }
    }

    final defaults = const SystemSettings();
    final result = SystemSettings(
      schemaVersion: currentSchemaVersion,
      primaryColor: read('primary_color', defaults.primaryColor, _parseColor),
      secondaryColor: read(
        'secondary_color',
        defaults.secondaryColor,
        _parseColor,
      ),
      sidebarColor: read('sidebar_color', defaults.sidebarColor, _parseColor),
      navbarColor: read('navbar_color', defaults.navbarColor, _parseColor),
      themePreset: read(
        'theme_preset',
        defaults.themePreset,
        (value) => ThemePreset.values.byName(value),
      ),
      themeMode: read('theme_mode', defaults.themeMode, (value) => value),
      clubName: read(
        'club_name',
        defaults.clubName,
        (value) => value.trim() == 'TOP GYM' ? AppBrand.name : value,
      ),
      clubPhone: read('club_phone', defaults.clubPhone, (value) => value),
      clubAddress: read('club_address', defaults.clubAddress, (value) => value),
      locale: read('locale', defaults.locale, (value) => value),
      dateFormat: read('date_format', defaults.dateFormat, (value) => value),
      use24HourTime: read('time_24h', defaults.use24HourTime, _parseBool),
      defaultPageId: read(
        'default_page',
        defaults.defaultPageId,
        (value) => value,
      ),
      defaultPageSize: read(
        'default_page_size',
        defaults.defaultPageSize,
        int.parse,
      ),
      density: read(
        'density',
        defaults.density,
        (value) => SettingsDensity.values.byName(value),
      ),
      inAppNotifications: read(
        'notifications',
        defaults.inAppNotifications,
        _parseBool,
      ),
      reduceMotion: read('reduce_motion', defaults.reduceMotion, _parseBool),
      confirmSensitiveOperations: read(
        'confirm_sensitive',
        defaults.confirmSensitiveOperations,
        _parseBool,
      ),
      loginBackgroundImageData: read<String?>(
        'login_background_image_data',
        null,
        _parseOptionalBase64,
      ),
    );
    return result.isValid ? result : defaults;
  }

  bool get isValid =>
      schemaVersion == currentSchemaVersion &&
      primaryColor >= 0xFF000000 &&
      primaryColor <= 0xFFFFFFFF &&
      secondaryColor >= 0xFF000000 &&
      secondaryColor <= 0xFFFFFFFF &&
      (sidebarColor == 0 ||
          (sidebarColor >= 0xFF000000 && sidebarColor <= 0xFFFFFFFF)) &&
      (navbarColor == 0 ||
          (navbarColor >= 0xFF000000 && navbarColor <= 0xFFFFFFFF)) &&
      const {'system', 'light', 'dark'}.contains(themeMode) &&
      clubName.trim().isNotEmpty &&
      clubName.trim().length <= 120 &&
      clubPhone.length <= 30 &&
      clubAddress.length <= 240 &&
      const {'ar', 'en'}.contains(locale) &&
      const {'dd/MM/yyyy', 'yyyy/MM/dd'}.contains(dateFormat) &&
      const {
        'dashboard',
        'members',
        'attendance',
        'packages',
        'prices',
        'membership-types',
        'settings',
      }.contains(defaultPageId) &&
      const {5, 10, 25, 50}.contains(defaultPageSize) &&
      (loginBackgroundImageData == null ||
          (loginBackgroundImageData!.isNotEmpty &&
              loginBackgroundImageData!.length <= 8 * 1024 * 1024));

  bool get protectedSettingsDifferFromDefaults =>
      primaryColor != const SystemSettings().primaryColor ||
      secondaryColor != const SystemSettings().secondaryColor ||
      sidebarColor != const SystemSettings().sidebarColor ||
      navbarColor != const SystemSettings().navbarColor ||
      themePreset != const SystemSettings().themePreset ||
      clubName != const SystemSettings().clubName ||
      clubPhone != const SystemSettings().clubPhone ||
      clubAddress != const SystemSettings().clubAddress ||
      locale != const SystemSettings().locale ||
      dateFormat != const SystemSettings().dateFormat ||
      use24HourTime != const SystemSettings().use24HourTime ||
      defaultPageId != const SystemSettings().defaultPageId ||
      defaultPageSize != const SystemSettings().defaultPageSize ||
      density != const SystemSettings().density ||
      inAppNotifications != const SystemSettings().inAppNotifications ||
      confirmSensitiveOperations !=
          const SystemSettings().confirmSensitiveOperations ||
      loginBackgroundImageData !=
          const SystemSettings().loginBackgroundImageData;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SystemSettings &&
          schemaVersion == other.schemaVersion &&
          primaryColor == other.primaryColor &&
          secondaryColor == other.secondaryColor &&
          sidebarColor == other.sidebarColor &&
          navbarColor == other.navbarColor &&
          themePreset == other.themePreset &&
          themeMode == other.themeMode &&
          clubName == other.clubName &&
          clubPhone == other.clubPhone &&
          clubAddress == other.clubAddress &&
          locale == other.locale &&
          dateFormat == other.dateFormat &&
          use24HourTime == other.use24HourTime &&
          defaultPageId == other.defaultPageId &&
          defaultPageSize == other.defaultPageSize &&
          density == other.density &&
          inAppNotifications == other.inAppNotifications &&
          reduceMotion == other.reduceMotion &&
          confirmSensitiveOperations == other.confirmSensitiveOperations &&
          loginBackgroundImageData == other.loginBackgroundImageData;

  @override
  int get hashCode => Object.hashAll([
    schemaVersion,
    primaryColor,
    secondaryColor,
    sidebarColor,
    navbarColor,
    themePreset,
    themeMode,
    clubName,
    clubPhone,
    clubAddress,
    locale,
    dateFormat,
    use24HourTime,
    defaultPageId,
    defaultPageSize,
    density,
    inAppNotifications,
    reduceMotion,
    confirmSensitiveOperations,
    loginBackgroundImageData,
  ]);

  static int _parseColor(String value) {
    final normalized = value.replaceFirst('#', '');
    final parsed = int.parse(normalized, radix: 16);
    return normalized.length == 6 ? 0xFF000000 | parsed : parsed;
  }

  static String? _parseOptionalBase64(String value) {
    if (value.isEmpty) return null;
    base64Decode(value);
    return value;
  }

  static String _hex(int value) => value.toRadixString(16).padLeft(8, '0');
  static bool _parseBool(String value) =>
      const {'true': true, 'false': false}[value]!;
}

class SettingsValidationException implements Exception {
  const SettingsValidationException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Decode arbitrary persisted values defensively; malformed JSON is never
/// exposed in UI or allowed to prevent application startup.
Map<String, String> settingsMapFromJson(String value) {
  final decoded = jsonDecode(value);
  if (decoded is! Map<String, dynamic>) return const {};
  return decoded.map((key, item) => MapEntry(key, '$item'));
}
