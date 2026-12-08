import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/features/training_catalog/data/legacy_tenant_import_service.dart';

void main() {
  final sourcePath = Platform.environment['TOP_GYM_IMPORT_SOURCE'];
  final databasePath = Platform.environment['TOP_GYM_IMPORT_DATABASE'];

  test(
    'one-time tenant import is atomic and idempotent on an explicitly selected database',
    () async {
      final database = AppDatabase.forTesting(
        NativeDatabase(
          File(databasePath!),
          setup: (sqlite) => sqlite.execute('PRAGMA foreign_keys = ON'),
        ),
      );
      try {
        final preexistingMembers = await database
            .select(database.members)
            .get();
        // Counts are safe diagnostics; never print member data or its path.
        // ignore: avoid_print
        print(
          'Tenant import isolated preexisting members: ${preexistingMembers.length}',
        );
        final owner =
            await (database.select(database.localStaffAccounts)..where(
                  (row) => row.role.equals('owner') & row.enabled.equals(true),
                ))
                .getSingleOrNull();
        expect(
          owner != null,
          isTrue,
          reason: 'Import requires an enabled owner.',
        );
        final actorId = owner!.id;

        final importer = LegacyTenantImportService(database);
        final source = await File(sourcePath!).readAsBytes();
        await expectLater(
          importer.importCompressedJson(source, actorId: 'missing-owner'),
          throwsA(isA<StateError>()),
        );
        expect(
          await database.select(database.members).get(),
          preexistingMembers,
          reason: 'A non-owner import attempt must not write records.',
        );
        final preexistingSubscriptions = await database
            .select(database.subscriptions)
            .get();
        final preexistingPayments = await database
            .select(database.payments)
            .get();
        final preexistingOutbox = await database
            .select(database.syncOutbox)
            .get();
        if (Platform.environment['TOP_GYM_IMPORT_TEST_ROLLBACK'] == 'true') {
          await database.customStatement('''
            CREATE TRIGGER fail_legacy_member_insert
            BEFORE INSERT ON members WHEN NEW.member_code LIKE 'TG-%'
            BEGIN SELECT RAISE(ABORT, 'forced import rollback'); END
          ''');
          await expectLater(
            importer.importCompressedJson(source, actorId: actorId),
            throwsA(anything),
          );
          await database.customStatement(
            'DROP TRIGGER fail_legacy_member_insert',
          );
          expect(
            await database.select(database.members).get(),
            preexistingMembers,
          );
          expect(
            await database.select(database.subscriptions).get(),
            preexistingSubscriptions,
          );
          expect(
            await database.select(database.payments).get(),
            preexistingPayments,
          );
          expect(
            await database.select(database.trainingMuscles).get(),
            isEmpty,
          );
          expect(await database.select(database.trainingFoods).get(), isEmpty);
          expect(
            await database.select(database.trainingExercises).get(),
            isEmpty,
          );
          expect(
            await database.select(database.legacyImportBatches).get(),
            isEmpty,
          );
          expect(
            await database.select(database.syncOutbox).get(),
            preexistingOutbox,
          );
        }
        final first = await importer.importCompressedJson(
          source,
          actorId: actorId,
        );
        expect(first.alreadyImported, isFalse);
        expect(first.counts['members'], greaterThan(0));
        expect(first.counts['subscriptions'], greaterThan(0));
        final membersAfterFirst = await database.select(database.members).get();
        final subscriptionsAfterFirst = await database
            .select(database.subscriptions)
            .get();
        final paymentsAfterFirst = await database
            .select(database.payments)
            .get();
        final outboxAfterFirst = await database
            .select(database.syncOutbox)
            .get();

        final replay = await importer.importCompressedJson(
          source,
          actorId: actorId,
        );
        expect(replay.alreadyImported, isTrue);
        expect(replay.sourceFingerprint, first.sourceFingerprint);
        expect(
          await database.select(database.members).get(),
          membersAfterFirst,
        );
        expect(
          await database.select(database.subscriptions).get(),
          subscriptionsAfterFirst,
        );
        expect(
          await database.select(database.payments).get(),
          paymentsAfterFirst,
        );
        expect(
          await database.select(database.syncOutbox).get(),
          outboxAfterFirst,
        );
        expect(
          await database.select(database.legacyImportBatches).get(),
          hasLength(1),
        );
        expect(
          (await database.customSelect('PRAGMA integrity_check').getSingle())
              .read<String>('integrity_check'),
          'ok',
        );
        expect(
          await database.customSelect('PRAGMA foreign_key_check').get(),
          isEmpty,
        );
      } finally {
        await database.close();
      }
    },
    skip: sourcePath == null || databasePath == null
        ? 'Set both explicit tenant import paths to run this data migration test.'
        : false,
  );
}
