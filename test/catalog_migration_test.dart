import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:top_gym_app/data/local/app_database.dart';

void main() {
  test(
    'version 3 upgrade preserves member and subscription snapshots while adding catalog tables',
    () async {
      final directory = await Directory.systemTemp.createTemp('top-gym-v3-');
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}${Platform.pathSeparator}legacy.db');
      final raw = sqlite3.open(file.path);
      raw.execute('''
      CREATE TABLE members (
        id TEXT PRIMARY KEY, member_code TEXT NOT NULL UNIQUE, name TEXT NOT NULL,
        phone TEXT NOT NULL, notes TEXT, created_at INTEGER NOT NULL,
        archived_at INTEGER, row_version INTEGER NOT NULL DEFAULT 1
      )
    ''');
      raw.execute('''
      CREATE TABLE membership_plans (
        id TEXT PRIMARY KEY, code TEXT NOT NULL UNIQUE, name_ar TEXT NOT NULL,
        duration_months INTEGER NOT NULL DEFAULT 1, default_price_minor INTEGER NOT NULL,
        active INTEGER NOT NULL DEFAULT 1
      )
    ''');
      raw.execute('''
      CREATE TABLE subscriptions (
        id TEXT PRIMARY KEY, member_id TEXT NOT NULL, plan_id TEXT NOT NULL,
        previous_subscription_id TEXT, plan_name_snapshot TEXT NOT NULL,
        plan_code_snapshot TEXT NOT NULL, start_date TEXT NOT NULL,
        end_date_inclusive TEXT NOT NULL, original_price_minor INTEGER NOT NULL,
        discount_type TEXT, discount_value INTEGER NOT NULL DEFAULT 0,
        final_price_minor INTEGER NOT NULL, status TEXT NOT NULL DEFAULT 'active',
        cancelled_effective_at INTEGER, cancellation_reason TEXT,
        created_at INTEGER NOT NULL, row_version INTEGER NOT NULL DEFAULT 1
      )
    ''');
      raw.execute('''
      CREATE TABLE attendance_override_reasons (
        code TEXT PRIMARY KEY, label_ar TEXT NOT NULL,
        enabled INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');
      raw.execute(
        "INSERT INTO members(id, member_code, name, phone, created_at) VALUES ('member-1', 'TG-OLD', 'Historical Member', '0100', 123)",
      );
      raw.execute(
        "INSERT INTO membership_plans(id, code, name_ar, default_price_minor) VALUES ('plan-1', 'gym', 'جيم فقط', 33300)",
      );
      raw.execute('''
      INSERT INTO subscriptions(id, member_id, plan_id, plan_name_snapshot,
        plan_code_snapshot, start_date, end_date_inclusive, original_price_minor,
        final_price_minor, created_at)
      VALUES ('sub-1', 'member-1', 'plan-1', 'جيم فقط', 'gym',
        '2026-01-31', '2026-02-27', 33300, 33300, 456)
    ''');
      raw.execute('PRAGMA user_version = 3');
      raw.close();

      final executor = NativeDatabase(file);

      final db = AppDatabase.forTesting(executor);
      addTearDown(db.close);
      expect((await db.select(db.members).get()).single.memberCode, 'TG-OLD');
      final beforeSeed = (await db.select(db.subscriptions).get()).single;
      expect(beforeSeed.originalPriceMinor, 33300);
      expect(beforeSeed.startDate, DateTime(2026, 1, 31));
      expect(beforeSeed.endDateInclusive, DateTime(2026, 2, 27));

      await db.seedApprovedPlans();
      final afterSeed = (await db.select(db.subscriptions).get()).single;
      expect(afterSeed.originalPriceMinor, 33300);
      expect(afterSeed.finalPriceMinor, 33300);
      expect(afterSeed.planCodeSnapshot, 'gym');
      expect(afterSeed.planCodeSnapshot, isNot('gym_only'));
      expect(afterSeed.membershipTypeCodeSnapshot, 'monthly');
      expect(afterSeed.durationValueSnapshot, 1);
      expect(afterSeed.planPriceId, isNotNull);
      expect(
        (await db.select(db.members).get()).single.name,
        'Historical Member',
      );
      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
    },
  );
}
