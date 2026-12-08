import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../features/branches/domain/branch_constants.dart';
import '../../features/store/data/store_schema.dart';
import '../../features/expenses/data/expense_schema.dart';
import 'alpha_database_path_stub.dart'
    if (dart.library.io) 'alpha_database_path_io.dart'
    as alpha_path;
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Branches,
    BranchSections,
    Members,
    MemberPhotos,
    MembershipPlans,
    MembershipTypes,
    PlanPrices,
    Subscriptions,
    Payments,
    Refunds,
    FinancialAdjustments,
    MembershipFreezes,
    AttendanceOverrideReasons,
    AttendanceVisits,
    AuditLogs,
    SyncOutbox,
    AppSettings,
    LocalStaffAccounts,
    UserBranchAssignments,
    UserPermissionOverrides,
    SessionPrices,
    SessionPriceChanges,
    SingleSessions,
    TrainingMuscles,
    TrainingFoods,
    TrainingExercises,
    TrainingMediaFiles,
    TrainingMediaProvenance,
    TrainingMediaCurationNotes,
    TrainingMuscleMedia,
    TrainingExerciseMedia,
    TrainingFoodMedia,
    ProgramPeople,
    ProgramMeasurements,
    WorkoutPlans,
    WorkoutPlanVersions,
    WorkoutPlanDays,
    WorkoutPlanExercises,
    NutritionPlans,
    NutritionPlanVersions,
    NutritionPlanMeals,
    NutritionPlanItems,
    ProgramTemplates,
    LegacyImportBatches,
    LegacyImportMappings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase()
    : super(
        driftDatabase(
          name: 'top_gym',
          native: DriftNativeOptions(
            databasePath: const bool.fromEnvironment('TOP_GYM_ALPHA_TEST_DB')
                ? alpha_path.alphaTestDatabaseFilePath
                : const bool.fromEnvironment('TOP_GYM_ALPHA')
                ? alpha_path.alphaDatabaseFilePath
                : null,
          ),
        ),
      );
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 18;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _seedMainBranchRows();
      await StoreSchema.create(this);
      await ExpenseSchema.create(this);
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.createTable(localStaffAccounts);
      if (from >= 2 && from < 3) {
        await m.addColumn(
          localStaffAccounts,
          localStaffAccounts.hashIterations,
        );
      }
      if (from < 4) {
        await m.renameColumn(
          membershipPlans,
          'active',
          membershipPlans.isActive,
        );
        await m.addColumn(membershipPlans, membershipPlans.description);
        await m.addColumn(membershipPlans, membershipPlans.createdAt);
        await m.addColumn(membershipPlans, membershipPlans.updatedAt);
        await m.addColumn(membershipPlans, membershipPlans.archivedAt);
        await m.createTable(membershipTypes);
        await m.createTable(planPrices);
        await m.addColumn(subscriptions, subscriptions.planPriceId);
        await m.addColumn(subscriptions, subscriptions.membershipTypeId);
        await m.addColumn(
          subscriptions,
          subscriptions.membershipTypeNameSnapshot,
        );
        await m.addColumn(
          subscriptions,
          subscriptions.membershipTypeCodeSnapshot,
        );
        await m.addColumn(subscriptions, subscriptions.durationUnitSnapshot);
        await m.addColumn(subscriptions, subscriptions.durationValueSnapshot);
        await customStatement(
          "UPDATE membership_plans SET code = 'gym_only' WHERE code = 'gym' AND NOT EXISTS (SELECT 1 FROM membership_plans WHERE code = 'gym_only')",
        );
        final migratedAt = DateTime.now().toUtc().millisecondsSinceEpoch;
        await customStatement(
          'UPDATE membership_plans SET created_at = ?, updated_at = ? WHERE created_at = 0 OR updated_at = 0',
          [migratedAt, migratedAt],
        );
      }
      if (from < 5) {
        await m.addColumn(members, members.qrToken);
        await customStatement(
          "UPDATE members SET qr_token = lower(hex(randomblob(16))) WHERE qr_token IS NULL",
        );
      }
      if (from < 6) {
        await customStatement(
          "UPDATE members SET qr_token = lower(hex(randomblob(16))) WHERE qr_token IS NULL OR trim(qr_token) = ''",
        );
      }
      if (from < 7) {
        final now = DateTime.now().toUtc().millisecondsSinceEpoch;
        final existingTables = (await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table'",
        ).get()).map((row) => row.read<String>('name')).toSet();
        if (!existingTables.contains('branches')) await m.createTable(branches);
        if (!existingTables.contains('branch_sections')) {
          await m.createTable(branchSections);
          existingTables.add('branch_sections');
        }
        if (!existingTables.contains('local_staff_accounts')) {
          await m.createTable(localStaffAccounts);
          existingTables.add('local_staff_accounts');
        }
        if (!existingTables.contains('user_branch_assignments') &&
            existingTables.contains('local_staff_accounts')) {
          await m.createTable(userBranchAssignments);
        }
        final columnCache = <String, Set<String>>{};
        Future<void> addColumnIfMissing(
          String table,
          String columnName,
          Future<void> Function() addColumn,
        ) async {
          if (!existingTables.contains(table)) return;
          final columns = columnCache.putIfAbsent(table, () => <String>{});
          if (columns.isEmpty) {
            final info = await customSelect('PRAGMA table_info($table)').get();
            columns.addAll(info.map((row) => row.read<String>('name')));
          }
          if (!columns.contains(columnName)) {
            await addColumn();
            columns.add(columnName);
          }
        }

        await addColumnIfMissing(
          'members',
          'branch_id',
          () => m.addColumn(members, members.branchId),
        );
        await addColumnIfMissing(
          'members',
          'section_id',
          () => m.addColumn(members, members.sectionId),
        );
        await addColumnIfMissing(
          'subscriptions',
          'branch_id',
          () => m.addColumn(subscriptions, subscriptions.branchId),
        );
        await addColumnIfMissing(
          'payments',
          'branch_id',
          () => m.addColumn(payments, payments.branchId),
        );
        await addColumnIfMissing(
          'refunds',
          'branch_id',
          () => m.addColumn(refunds, refunds.branchId),
        );
        await addColumnIfMissing(
          'financial_adjustments',
          'branch_id',
          () =>
              m.addColumn(financialAdjustments, financialAdjustments.branchId),
        );
        await addColumnIfMissing(
          'membership_freezes',
          'branch_id',
          () => m.addColumn(membershipFreezes, membershipFreezes.branchId),
        );
        await addColumnIfMissing(
          'attendance_visits',
          'branch_id',
          () => m.addColumn(attendanceVisits, attendanceVisits.branchId),
        );
        await addColumnIfMissing(
          'audit_logs',
          'branch_id',
          () => m.addColumn(auditLogs, auditLogs.branchId),
        );
        await addColumnIfMissing(
          'sync_outbox',
          'branch_id',
          () => m.addColumn(syncOutbox, syncOutbox.branchId),
        );

        await customStatement(
          '''INSERT OR IGNORE INTO branches
             (id, code, name, is_active, created_at, updated_at)
             VALUES (?, ?, ?, 1, ?, ?)''',
          [
            BranchBootstrap.mainId,
            BranchBootstrap.mainCode,
            BranchBootstrap.mainName,
            now,
            now,
          ],
        );
        for (final section in BranchSectionCode.values) {
          await customStatement(
            '''INSERT OR IGNORE INTO branch_sections
               (id, branch_id, code, is_enabled, created_at, updated_at)
               VALUES (?, ?, ?, 1, ?, ?)''',
            [
              BranchBootstrap.sectionIds[section],
              BranchBootstrap.mainId,
              section.name,
              now,
              now,
            ],
          );
        }

        // The user confirmed that this one local club database contains only
        // the historical records for MAIN. Existing members intentionally
        // remain unclassified; assigning a branch does not infer a section.
        for (final table in const [
          'members',
          'subscriptions',
          'payments',
          'refunds',
          'financial_adjustments',
          'membership_freezes',
          'attendance_visits',
          'audit_logs',
          'sync_outbox',
        ]) {
          if (existingTables.contains(table)) {
            await customStatement(
              'UPDATE $table SET branch_id = ? WHERE branch_id IS NULL',
              [BranchBootstrap.mainId],
            );
          }
        }
        if (existingTables.contains('local_staff_accounts')) {
          await customStatement(
            '''INSERT OR IGNORE INTO user_branch_assignments
               (user_id, branch_id, is_preferred, created_at, granted_by)
               SELECT id, ?, 1, created_at, NULL FROM local_staff_accounts''',
            [BranchBootstrap.mainId],
          );
        }
        if (existingTables.contains('audit_logs')) {
          await customStatement(
            '''INSERT OR IGNORE INTO audit_logs
               (id, branch_id, actor_id, action, entity_type, entity_id,
                prior_state_json, next_state_json, at)
               VALUES (?, ?, 'system:migration-v7', 'branch.bootstrap',
                       'branch', ?, NULL,
                       '{"code":"MAIN","legacy_records_assigned":true}', ?)''',
            [
              BranchBootstrap.migrationAuditId,
              BranchBootstrap.mainId,
              BranchBootstrap.mainId,
              now,
            ],
          );
        }
      }
      if (from < 8) {
        final names = (await customSelect(
          "SELECT name FROM sqlite_master WHERE type='table'",
        ).get()).map((r) => r.read<String>('name')).toSet();
        // An older Alpha executable can lower only PRAGMA user_version while
        // leaving the forward schema intact. Recover without replacing any
        // existing session IDs, receipts or price history.
        if (!names.contains('session_prices')) {
          await m.createTable(sessionPrices);
        }
        if (!names.contains('session_price_changes')) {
          await m.createTable(sessionPriceChanges);
        }
        if (!names.contains('single_sessions')) {
          await m.createTable(singleSessions);
        }
        // Rebuild only changed column constraints, copying every original row.
        // Reinstall branch triggers from the versioned definitions below.
        await customStatement('PRAGMA foreign_keys = OFF');
        final triggers = await customSelect(
          "SELECT name FROM sqlite_master WHERE type='trigger' AND (tbl_name='payments' OR tbl_name='refunds')",
        ).get();
        for (final trigger in triggers) {
          final name = trigger.read<String>('name');
          await customStatement('DROP TRIGGER "$name"');
        }
        await transaction(() async {
          if (names.contains('payments')) {
            final columns = await customSelect(
              'PRAGMA table_info(payments)',
            ).get();
            final hasSession = columns.any(
              (r) => r.read<String>('name') == 'session_id',
            );
            final subscriptionRequired = columns.any(
              (r) =>
                  r.read<String>('name') == 'subscription_id' &&
                  r.read<int>('notnull') == 1,
            );
            if (!hasSession || subscriptionRequired) {
              await m.alterTable(
                TableMigration(
                  payments,
                  newColumns: [if (!hasSession) payments.sessionId],
                ),
              );
            }
          }
          if (names.contains('refunds')) {
            final columns = await customSelect(
              'PRAGMA table_info(refunds)',
            ).get();
            if (columns.any(
              (r) =>
                  r.read<String>('name') == 'subscription_id' &&
                  r.read<int>('notnull') == 1,
            )) {
              await m.alterTable(TableMigration(refunds));
            }
          }
        });
        await customStatement('PRAGMA foreign_keys = ON');
      }
      if (from < 9) await StoreSchema.create(this);
      if (from < 10) {
        final columns = await customSelect(
          'PRAGMA table_info(local_staff_accounts)',
        ).get();
        final names = columns.map((row) => row.read<String>('name')).toSet();
        if (!names.contains('phone')) {
          await m.addColumn(localStaffAccounts, localStaffAccounts.phone);
        }
        if (!names.contains('must_change_password')) {
          await m.addColumn(
            localStaffAccounts,
            localStaffAccounts.mustChangePassword,
          );
        }
        if (!names.contains('last_sign_in_at')) {
          await m.addColumn(
            localStaffAccounts,
            localStaffAccounts.lastSignInAt,
          );
        }
      }
      if (from < 11) await m.createTable(userPermissionOverrides);
      if (from < 12) await ExpenseSchema.create(this);
      if (from < 13) await m.createTable(memberPhotos);
      if (from < 14) {
        final accountColumns = (await customSelect(
          'PRAGMA table_info(local_staff_accounts)',
        ).get()).map((row) => row.read<String>('name')).toSet();
        if (!accountColumns.contains('photo_path')) {
          await m.addColumn(localStaffAccounts, localStaffAccounts.photoPath);
        }
        if (!accountColumns.contains('photo_size_bytes')) {
          await m.addColumn(
            localStaffAccounts,
            localStaffAccounts.photoSizeBytes,
          );
        }
      }
      if (from < 15) {
        await m.createTable(trainingMuscles);
        await m.createTable(trainingFoods);
        await m.createTable(trainingExercises);
        await m.createTable(legacyImportBatches);
        await m.createTable(legacyImportMappings);
      }
      if (from < 16) {
        await m.createTable(trainingMediaFiles);
        await m.createTable(trainingMuscleMedia);
        await m.createTable(trainingExerciseMedia);
        await m.createTable(trainingFoodMedia);
      }
      if (from < 17) {
        await m.createTable(trainingMediaProvenance);
        await m.createTable(trainingMediaCurationNotes);
      }
      if (from < 18) {
        await m.createTable(programPeople);
        await m.createTable(programMeasurements);
        await m.createTable(workoutPlans);
        await m.createTable(workoutPlanVersions);
        await m.createTable(workoutPlanDays);
        await m.createTable(workoutPlanExercises);
        await m.createTable(nutritionPlans);
        await m.createTable(nutritionPlanVersions);
        await m.createTable(nutritionPlanMeals);
        await m.createTable(nutritionPlanItems);
        await m.createTable(programTemplates);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement('PRAGMA journal_mode = WAL');
      // A few supported Alpha migration fixtures intentionally contain only
      // the legacy tables present at that schema version. Create optional
      // reporting indexes only after their source table exists so startup
      // remains forward-compatible with sparse but valid old databases.
      final tables = (await customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      ).get()).map((row) => row.read<String>('name')).toSet();
      Future<void> index(String table, String statement) async {
        if (tables.contains(table)) await customStatement(statement);
      }

      await index(
        'plan_prices',
        'CREATE UNIQUE INDEX IF NOT EXISTS plan_prices_one_active_pair ON plan_prices(plan_id, membership_type_id) WHERE is_active = 1 AND archived_at IS NULL',
      );
      await index(
        'members',
        'CREATE UNIQUE INDEX IF NOT EXISTS members_qr_token_unique ON members(qr_token) WHERE qr_token IS NOT NULL',
      );
      await index(
        'members',
        'CREATE INDEX IF NOT EXISTS members_unarchived_idx ON members(archived_at, name)',
      );
      await index(
        'training_muscles',
        'CREATE INDEX IF NOT EXISTS training_muscles_active_name_idx ON training_muscles(is_active, archived_at, name_ar)',
      );
      await index(
        'training_foods',
        'CREATE INDEX IF NOT EXISTS training_foods_active_name_idx ON training_foods(is_active, archived_at, name_ar)',
      );
      await index(
        'training_exercises',
        'CREATE INDEX IF NOT EXISTS training_exercises_active_name_idx ON training_exercises(is_active, archived_at, name_ar)',
      );
      await index(
        'program_people',
        'CREATE INDEX IF NOT EXISTS program_people_branch_name_idx ON program_people(branch_id, display_name)',
      );
      await index(
        'program_measurements',
        'CREATE INDEX IF NOT EXISTS program_measurements_person_recent_idx ON program_measurements(person_id, measured_at DESC)',
      );
      await index(
        'workout_plans',
        'CREATE INDEX IF NOT EXISTS workout_plans_branch_status_idx ON workout_plans(branch_id, archived_at, status, updated_at DESC)',
      );
      await index(
        'nutrition_plans',
        'CREATE INDEX IF NOT EXISTS nutrition_plans_branch_status_idx ON nutrition_plans(branch_id, archived_at, status, updated_at DESC)',
      );
      await index(
        'training_exercises',
        'CREATE INDEX IF NOT EXISTS training_exercises_muscle_idx ON training_exercises(target_muscle_id, is_active, archived_at)',
      );
      await index(
        'training_muscle_media',
        'CREATE INDEX IF NOT EXISTS training_muscle_media_asset_idx ON training_muscle_media(media_file_id)',
      );
      await index(
        'training_exercise_media',
        'CREATE INDEX IF NOT EXISTS training_exercise_media_asset_idx ON training_exercise_media(media_file_id)',
      );
      await index(
        'training_exercise_media',
        "CREATE UNIQUE INDEX IF NOT EXISTS training_exercise_media_unique_start ON training_exercise_media(exercise_id) WHERE role = 'start'",
      );
      await index(
        'training_exercise_media',
        "CREATE UNIQUE INDEX IF NOT EXISTS training_exercise_media_unique_end ON training_exercise_media(exercise_id) WHERE role = 'end'",
      );
      await index(
        'training_food_media',
        'CREATE INDEX IF NOT EXISTS training_food_media_asset_idx ON training_food_media(media_file_id)',
      );
      await index(
        'legacy_import_mappings',
        'CREATE INDEX IF NOT EXISTS legacy_import_mapping_target_idx ON legacy_import_mappings(entity_type, target_id)',
      );
      await index(
        'subscriptions',
        'CREATE INDEX IF NOT EXISTS subscriptions_member_dates_idx ON subscriptions(member_id, start_date, end_date_inclusive, status)',
      );
      await index(
        'subscriptions',
        'CREATE INDEX IF NOT EXISTS subscriptions_reporting_created_idx ON subscriptions(created_at, previous_subscription_id)',
      );
      await index(
        'payments',
        'CREATE INDEX IF NOT EXISTS payments_reporting_paid_at_idx ON payments(paid_at, voided_at, method)',
      );
      await index(
        'refunds',
        'CREATE INDEX IF NOT EXISTS refunds_reporting_refunded_at_idx ON refunds(refunded_at, payment_id, method)',
      );
      await index(
        'attendance_visits',
        'CREATE INDEX IF NOT EXISTS attendance_reporting_day_idx ON attendance_visits(business_date, member_id, check_out_at, checkout_type)',
      );
      await index(
        'membership_freezes',
        'CREATE INDEX IF NOT EXISTS membership_freezes_member_period_idx ON membership_freezes(member_id, status, start_date, end_date)',
      );
      await index(
        'members',
        'CREATE INDEX IF NOT EXISTS members_branch_archive_idx ON members(branch_id, archived_at, name)',
      );
      await index(
        'subscriptions',
        'CREATE INDEX IF NOT EXISTS subscriptions_branch_member_idx ON subscriptions(branch_id, member_id, created_at)',
      );
      await index(
        'payments',
        'CREATE INDEX IF NOT EXISTS payments_branch_date_idx ON payments(branch_id, paid_at)',
      );
      await index(
        'refunds',
        'CREATE INDEX IF NOT EXISTS refunds_branch_date_idx ON refunds(branch_id, refunded_at)',
      );
      await index(
        'financial_adjustments',
        'CREATE INDEX IF NOT EXISTS adjustments_branch_date_idx ON financial_adjustments(branch_id, created_at)',
      );
      await index(
        'membership_freezes',
        'CREATE INDEX IF NOT EXISTS freezes_branch_member_idx ON membership_freezes(branch_id, member_id, status)',
      );
      await index(
        'attendance_visits',
        'CREATE INDEX IF NOT EXISTS attendance_branch_day_idx ON attendance_visits(branch_id, business_date, member_id)',
      );
      await index(
        'audit_logs',
        'CREATE INDEX IF NOT EXISTS audit_branch_time_idx ON audit_logs(branch_id, at)',
      );
      await index(
        'sync_outbox',
        'CREATE INDEX IF NOT EXISTS outbox_branch_sequence_idx ON sync_outbox(branch_id, sequence)',
      );
      await index(
        'expenses',
        'CREATE INDEX IF NOT EXISTS expenses_branch_date_idx ON expenses(branch_id, expense_at DESC, voided_at)',
      );
      await index(
        'expenses',
        'CREATE INDEX IF NOT EXISTS expenses_branch_method_idx ON expenses(branch_id, method, expense_at DESC)',
      );
      await index(
        'user_branch_assignments',
        'CREATE UNIQUE INDEX IF NOT EXISTS user_branch_one_preferred_idx ON user_branch_assignments(user_id) WHERE is_preferred = 1',
      );
      if (tables.contains('single_sessions')) {
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS session_default_idx ON session_prices(branch_id) WHERE is_default=1',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS sessions_branch_date_idx ON single_sessions(branch_id, created_at, plan_id)',
        );
        if (tables.contains('payments')) {
          await customStatement(
            'CREATE UNIQUE INDEX IF NOT EXISTS session_payment_idx ON payments(session_id) WHERE session_id IS NOT NULL',
          );
          await customStatement(
            '''CREATE TRIGGER IF NOT EXISTS payments_source_guard BEFORE INSERT ON payments
            WHEN (NEW.subscription_id IS NULL) = (NEW.session_id IS NULL)
            BEGIN SELECT RAISE(ABORT, 'payment requires exactly one source'); END''',
          );
        }
      }
      if (tables.contains('membership_types')) {
        await customStatement('''
        CREATE TRIGGER IF NOT EXISTS membership_types_valid_duration_insert
        BEFORE INSERT ON membership_types
        WHEN NEW.duration_unit NOT IN ('days', 'months') OR NEW.duration_value <= 0
        BEGIN SELECT RAISE(ABORT, 'invalid membership type duration'); END
      ''');
      }
      if (tables.contains('membership_types')) {
        await customStatement('''
        CREATE TRIGGER IF NOT EXISTS membership_types_valid_duration_update
        BEFORE UPDATE OF duration_unit, duration_value ON membership_types
        WHEN NEW.duration_unit NOT IN ('days', 'months') OR NEW.duration_value <= 0
        BEGIN SELECT RAISE(ABORT, 'invalid membership type duration'); END
      ''');
      }
      if (tables.contains('branches') && tables.contains('members')) {
        await _installBranchIntegrityTriggers(tables);
      }
    },
  );

  /// Creates the deterministic default branch and optional sections for a
  /// fresh database, and safely repairs missing MAIN grants on startup.
  Future<void> ensureMainBranch() => transaction(() async {
    final now = DateTime.now().toUtc();
    final byCode =
        await (select(branches)
              ..where((row) => row.code.equals(BranchBootstrap.mainCode)))
            .getSingleOrNull();
    final byId = await (select(
      branches,
    )..where((row) => row.id.equals(BranchBootstrap.mainId))).getSingleOrNull();
    if (byCode != null && byCode.id != BranchBootstrap.mainId) {
      throw StateError(
        'The MAIN branch code is already assigned to another branch.',
      );
    }
    if (byId != null && byId.code != BranchBootstrap.mainCode) {
      throw StateError('The default branch identifier is already in use.');
    }
    if (byId == null) {
      await into(branches).insert(
        BranchesCompanion.insert(
          id: BranchBootstrap.mainId,
          code: BranchBootstrap.mainCode,
          name: BranchBootstrap.mainName,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    for (final section in BranchSectionCode.values) {
      final id = BranchBootstrap.sectionIds[section]!;
      final existing =
          await (select(branchSections)..where(
                (row) =>
                    row.branchId.equals(BranchBootstrap.mainId) &
                    row.code.equals(section.name),
              ))
              .getSingleOrNull();
      if (existing != null && existing.id != id) {
        throw StateError(
          'A default branch section has an unexpected identifier.',
        );
      }
      if (existing == null) {
        await into(branchSections).insert(
          BranchSectionsCompanion.insert(
            id: id,
            branchId: BranchBootstrap.mainId,
            code: section.name,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
    }
    await customStatement(
      '''INSERT OR IGNORE INTO user_branch_assignments
         (user_id, branch_id, is_preferred, created_at, granted_by)
         SELECT id, ?, 1, ?, NULL FROM local_staff_accounts''',
      [BranchBootstrap.mainId, now.millisecondsSinceEpoch],
    );
  });

  Future<void> _seedMainBranchRows() async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await customStatement(
      '''INSERT INTO branches
         (id, code, name, is_active, created_at, updated_at)
         VALUES (?, ?, ?, 1, ?, ?)''',
      [
        BranchBootstrap.mainId,
        BranchBootstrap.mainCode,
        BranchBootstrap.mainName,
        now,
        now,
      ],
    );
    for (final section in BranchSectionCode.values) {
      await customStatement(
        '''INSERT INTO branch_sections
           (id, branch_id, code, is_enabled, created_at, updated_at)
           VALUES (?, ?, ?, 1, ?, ?)''',
        [
          BranchBootstrap.sectionIds[section],
          BranchBootstrap.mainId,
          section.name,
          now,
          now,
        ],
      );
    }
  }

  Future<void> _installBranchIntegrityTriggers(Set<String> tables) async {
    const statements = <String>[
      '''CREATE TRIGGER IF NOT EXISTS members_branch_default_insert
         AFTER INSERT ON members WHEN NEW.branch_id IS NULL
         BEGIN UPDATE members SET branch_id = '${BranchBootstrap.mainId}' WHERE id = NEW.id; END''',
      '''CREATE TRIGGER IF NOT EXISTS members_section_branch_guard_insert
         BEFORE INSERT ON members
         WHEN NEW.section_id IS NOT NULL AND NOT EXISTS (
           SELECT 1 FROM branch_sections
           WHERE id = NEW.section_id
             AND branch_id = COALESCE(NEW.branch_id, '${BranchBootstrap.mainId}')
         )
         BEGIN SELECT RAISE(ABORT, 'member section does not belong to branch'); END''',
      '''CREATE TRIGGER IF NOT EXISTS members_section_branch_guard_update
         BEFORE UPDATE OF section_id, branch_id ON members
         WHEN NEW.section_id IS NOT NULL AND NOT EXISTS (
           SELECT 1 FROM branch_sections
           WHERE id = NEW.section_id AND branch_id = NEW.branch_id
         )
         BEGIN SELECT RAISE(ABORT, 'member section does not belong to branch'); END''',
      '''CREATE TRIGGER IF NOT EXISTS subscriptions_branch_insert_guard
         BEFORE INSERT ON subscriptions
         WHEN NEW.branch_id IS NOT NULL AND NEW.branch_id IS NOT
           (SELECT branch_id FROM members WHERE id = NEW.member_id)
         BEGIN SELECT RAISE(ABORT, 'subscription branch differs from member branch'); END''',
      '''CREATE TRIGGER IF NOT EXISTS subscriptions_branch_default_insert
         AFTER INSERT ON subscriptions WHEN NEW.branch_id IS NULL
         BEGIN UPDATE subscriptions SET branch_id =
           (SELECT branch_id FROM members WHERE id = NEW.member_id)
           WHERE id = NEW.id; END''',
      '''CREATE TRIGGER IF NOT EXISTS payments_branch_insert_guard
         BEFORE INSERT ON payments
         WHEN NEW.branch_id IS NOT NULL AND NEW.branch_id IS NOT
           COALESCE((SELECT branch_id FROM subscriptions WHERE id = NEW.subscription_id),
                    (SELECT branch_id FROM single_sessions WHERE id = NEW.session_id))
         BEGIN SELECT RAISE(ABORT, 'payment branch differs from subscription branch'); END''',
      '''CREATE TRIGGER IF NOT EXISTS payments_branch_default_insert
         AFTER INSERT ON payments WHEN NEW.branch_id IS NULL
         BEGIN UPDATE payments SET branch_id =
           COALESCE((SELECT branch_id FROM subscriptions WHERE id = NEW.subscription_id),
                    (SELECT branch_id FROM single_sessions WHERE id = NEW.session_id))
           WHERE id = NEW.id; END''',
      '''CREATE TRIGGER IF NOT EXISTS refunds_branch_insert_guard
         BEFORE INSERT ON refunds
         WHEN (NEW.branch_id IS NOT NULL AND NEW.branch_id IS NOT
                 (SELECT branch_id FROM payments WHERE id = NEW.payment_id))
           OR NEW.subscription_id IS NOT (SELECT subscription_id FROM payments WHERE id = NEW.payment_id)
         BEGIN SELECT RAISE(ABORT, 'refund branch differs from payment or subscription'); END''',
      '''CREATE TRIGGER IF NOT EXISTS refunds_branch_default_insert
         AFTER INSERT ON refunds WHEN NEW.branch_id IS NULL
         BEGIN UPDATE refunds SET branch_id =
           (SELECT branch_id FROM payments WHERE id = NEW.payment_id)
           WHERE id = NEW.id; END''',
      '''CREATE TRIGGER IF NOT EXISTS financial_adjustments_branch_insert_guard
         BEFORE INSERT ON financial_adjustments
         WHEN NEW.branch_id IS NOT NULL AND NEW.branch_id IS NOT
           (SELECT branch_id FROM subscriptions WHERE id = NEW.subscription_id)
         BEGIN SELECT RAISE(ABORT, 'adjustment branch differs from subscription branch'); END''',
      '''CREATE TRIGGER IF NOT EXISTS financial_adjustments_branch_default_insert
         AFTER INSERT ON financial_adjustments WHEN NEW.branch_id IS NULL
         BEGIN UPDATE financial_adjustments SET branch_id =
           (SELECT branch_id FROM subscriptions WHERE id = NEW.subscription_id)
           WHERE id = NEW.id; END''',
      '''CREATE TRIGGER IF NOT EXISTS membership_freezes_branch_insert_guard
         BEFORE INSERT ON membership_freezes
         WHEN (NEW.branch_id IS NOT NULL AND NEW.branch_id IS NOT
                 (SELECT branch_id FROM members WHERE id = NEW.member_id))
           OR (SELECT branch_id FROM members WHERE id = NEW.member_id)
                 IS NOT (SELECT branch_id FROM subscriptions WHERE id = NEW.subscription_id)
         BEGIN SELECT RAISE(ABORT, 'freeze branch differs from member or subscription'); END''',
      '''CREATE TRIGGER IF NOT EXISTS membership_freezes_branch_default_insert
         AFTER INSERT ON membership_freezes WHEN NEW.branch_id IS NULL
         BEGIN UPDATE membership_freezes SET branch_id =
           (SELECT branch_id FROM members WHERE id = NEW.member_id)
           WHERE id = NEW.id; END''',
      '''CREATE TRIGGER IF NOT EXISTS attendance_visits_branch_insert_guard
         BEFORE INSERT ON attendance_visits
         WHEN (NEW.branch_id IS NOT NULL AND NEW.branch_id IS NOT
                 (SELECT branch_id FROM members WHERE id = NEW.member_id))
           OR (NEW.subscription_id IS NOT NULL AND
               (SELECT branch_id FROM members WHERE id = NEW.member_id)
                 IS NOT (SELECT branch_id FROM subscriptions WHERE id = NEW.subscription_id))
         BEGIN SELECT RAISE(ABORT, 'attendance branch differs from member or subscription'); END''',
      '''CREATE TRIGGER IF NOT EXISTS attendance_visits_branch_default_insert
         AFTER INSERT ON attendance_visits WHEN NEW.branch_id IS NULL
         BEGIN UPDATE attendance_visits SET branch_id =
           (SELECT branch_id FROM members WHERE id = NEW.member_id)
           WHERE id = NEW.id; END''',
      '''CREATE TRIGGER IF NOT EXISTS audit_logs_branch_default_insert
         AFTER INSERT ON audit_logs WHEN NEW.branch_id IS NULL
         BEGIN UPDATE audit_logs SET branch_id = '${BranchBootstrap.mainId}' WHERE id = NEW.id; END''',
      '''CREATE TRIGGER IF NOT EXISTS sync_outbox_branch_default_insert
         AFTER INSERT ON sync_outbox WHEN NEW.branch_id IS NULL
         BEGIN UPDATE sync_outbox SET branch_id = '${BranchBootstrap.mainId}' WHERE operation_id = NEW.operation_id; END''',
      '''CREATE TRIGGER IF NOT EXISTS members_branch_immutable
         BEFORE UPDATE OF branch_id ON members
         WHEN OLD.branch_id IS NOT NULL AND NEW.branch_id IS NOT OLD.branch_id
         BEGIN SELECT RAISE(ABORT, 'member branch is immutable'); END''',
      '''CREATE TRIGGER IF NOT EXISTS subscriptions_branch_immutable
         BEFORE UPDATE OF branch_id ON subscriptions
         WHEN OLD.branch_id IS NOT NULL AND NEW.branch_id IS NOT OLD.branch_id
         BEGIN SELECT RAISE(ABORT, 'subscription branch is immutable'); END''',
      '''CREATE TRIGGER IF NOT EXISTS payments_branch_immutable
         BEFORE UPDATE OF branch_id ON payments
         WHEN OLD.branch_id IS NOT NULL AND NEW.branch_id IS NOT OLD.branch_id
         BEGIN SELECT RAISE(ABORT, 'payment branch is immutable'); END''',
      '''CREATE TRIGGER IF NOT EXISTS refunds_branch_immutable
         BEFORE UPDATE OF branch_id ON refunds
         WHEN OLD.branch_id IS NOT NULL AND NEW.branch_id IS NOT OLD.branch_id
         BEGIN SELECT RAISE(ABORT, 'refund branch is immutable'); END''',
      '''CREATE TRIGGER IF NOT EXISTS financial_adjustments_branch_immutable
         BEFORE UPDATE OF branch_id ON financial_adjustments
         WHEN OLD.branch_id IS NOT NULL AND NEW.branch_id IS NOT OLD.branch_id
         BEGIN SELECT RAISE(ABORT, 'financial adjustment branch is immutable'); END''',
      '''CREATE TRIGGER IF NOT EXISTS membership_freezes_branch_immutable
         BEFORE UPDATE OF branch_id ON membership_freezes
         WHEN OLD.branch_id IS NOT NULL AND NEW.branch_id IS NOT OLD.branch_id
         BEGIN SELECT RAISE(ABORT, 'freeze branch is immutable'); END''',
      '''CREATE TRIGGER IF NOT EXISTS attendance_visits_branch_immutable
         BEFORE UPDATE OF branch_id ON attendance_visits
         WHEN OLD.branch_id IS NOT NULL AND NEW.branch_id IS NOT OLD.branch_id
         BEGIN SELECT RAISE(ABORT, 'attendance branch is immutable'); END''',
      '''CREATE TRIGGER IF NOT EXISTS audit_logs_branch_immutable
         BEFORE UPDATE OF branch_id ON audit_logs
         WHEN OLD.branch_id IS NOT NULL AND NEW.branch_id IS NOT OLD.branch_id
         BEGIN SELECT RAISE(ABORT, 'audit branch is immutable'); END''',
      '''CREATE TRIGGER IF NOT EXISTS sync_outbox_branch_immutable
         BEFORE UPDATE OF branch_id ON sync_outbox
         WHEN OLD.branch_id IS NOT NULL AND NEW.branch_id IS NOT OLD.branch_id
         BEGIN SELECT RAISE(ABORT, 'outbox branch is immutable'); END''',
    ];
    for (final statement in statements) {
      final triggerName = RegExp(
        r'CREATE TRIGGER IF NOT EXISTS ([a-z_]+)',
      ).firstMatch(statement)?.group(1);
      if (triggerName == null) continue;
      final requiredTables = switch (triggerName) {
        _ when triggerName.startsWith('members_') => {
          'members',
          'branches',
          'branch_sections',
        },
        _ when triggerName.startsWith('subscriptions_') => {
          'subscriptions',
          'members',
        },
        _ when triggerName.startsWith('payments_') => {
          'payments',
          'subscriptions',
        },
        _ when triggerName.startsWith('refunds_') => {
          'refunds',
          'payments',
          'subscriptions',
        },
        _ when triggerName.startsWith('financial_adjustments_') => {
          'financial_adjustments',
          'subscriptions',
        },
        _ when triggerName.startsWith('membership_freezes_') => {
          'membership_freezes',
          'members',
          'subscriptions',
        },
        _ when triggerName.startsWith('attendance_visits_') => {
          'attendance_visits',
          'members',
          'subscriptions',
        },
        _ when triggerName.startsWith('audit_logs_') => {'audit_logs'},
        _ when triggerName.startsWith('sync_outbox_') => {'sync_outbox'},
        _ => const <String>{},
      };
      if (tables.containsAll(requiredTables)) {
        await customStatement(statement);
      }
    }
  }

  Future<void> seedApprovedPlans() => transaction(() async {
    final now = DateTime.now().toUtc();
    const overrideReasons = <({String code, String label})>[
      (code: 'expired_membership', label: 'موافقة على عضوية منتهية'),
      (code: 'frozen_membership', label: 'موافقة أثناء تجميد العضوية'),
      (code: 'management_approval', label: 'موافقة إدارية أخرى'),
    ];
    for (var i = 0; i < overrideReasons.length; i++) {
      final reason = overrideReasons[i];
      await into(attendanceOverrideReasons).insert(
        AttendanceOverrideReasonsCompanion.insert(
          code: reason.code,
          labelAr: reason.label,
          enabled: const Value(true),
          sortOrder: Value(i + 1),
        ),
        mode: InsertMode.insertOrIgnore,
      );
    }
    const uuid = Uuid();
    const types =
        <({String code, String name, String unit, int value, String id})>[
          (
            code: 'monthly',
            name: 'شهرية',
            unit: 'months',
            value: 1,
            id: '7f341854-36a8-5fca-88e4-33be0d25c101',
          ),
          (
            code: 'half_month',
            name: 'نصف شهر',
            unit: 'days',
            value: 15,
            id: '7f341854-36a8-5fca-88e4-33be0d25c102',
          ),
          (
            code: 'quarterly',
            name: 'ربع سنوية',
            unit: 'months',
            value: 3,
            id: '7f341854-36a8-5fca-88e4-33be0d25c103',
          ),
          (
            code: 'semiannual',
            name: 'نصف سنوية',
            unit: 'months',
            value: 6,
            id: '7f341854-36a8-5fca-88e4-33be0d25c104',
          ),
          (
            code: 'annual',
            name: 'سنوية',
            unit: 'months',
            value: 12,
            id: '7f341854-36a8-5fca-88e4-33be0d25c105',
          ),
          (
            code: 'two_month',
            name: 'شهرين',
            unit: 'days',
            value: 60,
            id: '7f341854-36a8-5fca-88e4-33be0d25c106',
          ),
        ];
    for (final type in types) {
      await into(membershipTypes).insert(
        MembershipTypesCompanion.insert(
          id: type.id,
          code: type.code,
          nameAr: type.name,
          durationUnit: type.unit,
          durationValue: type.value,
          createdAt: now,
          updatedAt: now,
        ),
        mode: InsertMode.insertOrIgnore,
      );
    }

    const plans = <({String code, String name, int monthlyMinor, String id})>[
      (
        code: 'gym_only',
        name: 'جيم',
        monthlyMinor: 35000,
        id: 'c7c63f90-635d-5a58-a2dc-15446f8ce10a',
      ),
      (
        code: 'gym_cardio',
        name: 'جيم وكارديو',
        monthlyMinor: 40000,
        id: '54bd02f8-7d0e-5a83-bd6c-6dfbbd97ad45',
      ),
    ];
    final seededPlans = <MembershipPlan>[];
    for (final plan in plans) {
      var existing = await (select(
        membershipPlans,
      )..where((row) => row.code.equals(plan.code))).getSingleOrNull();
      if (existing == null && plan.code == 'gym_only') {
        existing = await (select(
          membershipPlans,
        )..where((row) => row.code.equals('gym'))).getSingleOrNull();
        if (existing != null) {
          await (update(
            membershipPlans,
          )..where((row) => row.id.equals(existing!.id))).write(
            MembershipPlansCompanion(
              code: const Value('gym_only'),
              updatedAt: Value(now),
            ),
          );
          existing = await (select(
            membershipPlans,
          )..where((row) => row.id.equals(existing!.id))).getSingle();
        }
      }
      final row =
          existing ??
          (await into(membershipPlans).insertReturning(
            MembershipPlansCompanion.insert(
              id: plan.id,
              code: plan.code,
              nameAr: plan.name,
              defaultPriceMinor: plan.monthlyMinor,
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
            mode: InsertMode.insertOrIgnore,
          ));
      seededPlans.add(row);
    }

    const prices = <String, List<int>>{
      'gym_only': [35000, 18000, 105000, 210000, 420000, 70000],
      'gym_cardio': [40000, 20000, 120000, 240000, 480000, 80000],
    };
    for (final plan in seededPlans) {
      for (var i = 0; i < types.length; i++) {
        final type = await (select(
          membershipTypes,
        )..where((row) => row.code.equals(types[i].code))).getSingle();
        // Catalog prices are historical records: a pair may legitimately have
        // several inactive/archived rows. Seed only a pair with no price
        // history at all, and never reactivate or rewrite existing prices.
        final priceHistory =
            await (select(planPrices)..where(
                  (row) =>
                      row.planId.equals(plan.id) &
                      row.membershipTypeId.equals(type.id),
                ))
                .get();
        if (priceHistory.isEmpty) {
          await into(planPrices).insert(
            PlanPricesCompanion.insert(
              id: uuid.v5(Namespace.url.value, '${plan.code}:${types[i].code}'),
              planId: plan.id,
              membershipTypeId: type.id,
              priceMinor: prices[plan.code]![i],
              createdAt: now,
              updatedAt: now,
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }
      }
    }

    final legacyRows = await (select(
      subscriptions,
    )..where((row) => row.membershipTypeId.isNull())).get();
    for (final subscription in legacyRows) {
      final type = await (select(
        membershipTypes,
      )..where((row) => row.code.equals('monthly'))).getSingle();
      final price =
          await (select(planPrices)..where(
                (row) =>
                    row.planId.equals(subscription.planId) &
                    row.membershipTypeId.equals(type.id),
              ))
              .getSingleOrNull();
      await (update(
        subscriptions,
      )..where((row) => row.id.equals(subscription.id))).write(
        SubscriptionsCompanion(
          planPriceId: Value(price?.id),
          membershipTypeId: Value(type.id),
          membershipTypeNameSnapshot: Value(type.nameAr),
          membershipTypeCodeSnapshot: const Value('monthly'),
          durationUnitSnapshot: const Value('months'),
          durationValueSnapshot: const Value(1),
        ),
      );
    }
  });
}
