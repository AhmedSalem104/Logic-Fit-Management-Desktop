import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../data/local/app_database.dart';
import '../../../security/local_auth_service.dart';
import '../../../security/app_permission_catalog.dart';
import '../domain/system_settings.dart';

class SystemSettingsRepository {
  SystemSettingsRepository(this.db);

  final AppDatabase db;
  static const _uuid = Uuid();

  Future<SystemSettings> load() async {
    final rows = await db.select(db.appSettings).get();
    final values = <String, String>{
      for (final row in rows)
        if (row.key.startsWith('system_settings.')) row.key: row.value,
    };
    final decoded = SystemSettings.fromStorageMap(values);
    return decoded.isValid ? decoded : const SystemSettings();
  }

  Future<void> save({
    required String actorId,
    required SystemSettings settings,
  }) async {
    if (!settings.isValid) {
      throw const SettingsValidationException('راجع قيم الإعدادات قبل الحفظ.');
    }
    final values = settings.toStorageMap();
    await db.transaction(() async {
      final actor =
          await (db.select(db.localStaffAccounts)..where(
                (row) => row.id.equals(actorId) & row.enabled.equals(true),
              ))
              .getSingleOrNull();
      if (actor == null) {
        throw const SettingsValidationException(
          'انتهت جلسة الموظف؛ سجّل الدخول مرة أخرى.',
        );
      }
      final role = StaffRole.values.where((item) => item.name == actor.role);
      if (role.isEmpty) {
        throw const SettingsValidationException('دور الموظف غير صالح.');
      }
      final before = await load();
      final settingsChanged = !_same(before, settings);
      if (!settingsChanged) return;
      if (_protectedDifference(before, settings) &&
          !await PermissionAuthorizationService(db).hasPermission(
            actorId,
            AppPermissionCatalog.settingsManage,
          )) {
        throw const SettingsValidationException(
          'تعديل إعدادات النظام وبيانات النادي متاح للمالك فقط.',
        );
      }

      for (final entry in values.entries) {
        await db
            .into(db.appSettings)
            .insertOnConflictUpdate(
              AppSettingsCompanion.insert(key: entry.key, value: entry.value),
            );
      }

      // Settings remain device-local and deliberately do not generate an
      // outbox operation. Keep a local audit trail without syncing preferences.
      await db
          .into(db.auditLogs)
          .insert(
            AuditLogsCompanion.insert(
              id: _uuid.v4(),
              actorId: actorId,
              action: 'updated',
              entityType: 'system_settings',
              entityId: 'device',
              priorStateJson: Value(jsonEncode(before.toAuditMap())),
              nextStateJson: jsonEncode(settings.toAuditMap()),
              at: DateTime.now().toUtc(),
            ),
          );
    });
  }

  Future<int> pendingOperations() async =>
      (await db
              .customSelect(
                "SELECT count(*) AS value FROM sync_outbox WHERE state <> 'acknowledged'",
              )
              .getSingle())
          .read<int>('value');

  Future<int> repairRequiredOperations() async =>
      (await db
              .customSelect(
                "SELECT count(*) AS value FROM sync_outbox WHERE state = 'repair_required'",
              )
              .getSingle())
          .read<int>('value');

  Future<DateTime?> lastAcknowledgedAt() async {
    final row =
        await (db.select(db.syncOutbox)
              ..where((item) => item.acknowledgedAt.isNotNull())
              ..orderBy([(item) => OrderingTerm.desc(item.acknowledgedAt)])
              ..limit(1))
            .getSingleOrNull();
    return row?.acknowledgedAt;
  }

  bool _same(SystemSettings left, SystemSettings right) =>
      const DeepCollectionEquality().equals(
        left.toStorageMap(),
        right.toStorageMap(),
      );

  bool _protectedDifference(SystemSettings before, SystemSettings next) =>
      before.primaryColor != next.primaryColor ||
      before.secondaryColor != next.secondaryColor ||
      before.sidebarColor != next.sidebarColor ||
      before.navbarColor != next.navbarColor ||
      before.themePreset != next.themePreset ||
      before.clubName != next.clubName ||
      before.clubPhone != next.clubPhone ||
      before.clubAddress != next.clubAddress ||
      before.locale != next.locale ||
      before.dateFormat != next.dateFormat ||
      before.use24HourTime != next.use24HourTime ||
      before.defaultPageId != next.defaultPageId ||
      before.defaultPageSize != next.defaultPageSize ||
      before.density != next.density ||
      before.inAppNotifications != next.inAppNotifications ||
      before.confirmSensitiveOperations != next.confirmSensitiveOperations ||
      before.loginBackgroundImageData != next.loginBackgroundImageData;
}

class DeepCollectionEquality {
  const DeepCollectionEquality();
  bool equals(Map<String, String> left, Map<String, String> right) {
    if (left.length != right.length) return false;
    for (final entry in left.entries) {
      if (right[entry.key] != entry.value) return false;
    }
    return true;
  }
}
