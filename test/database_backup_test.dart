import 'dart:io';

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/local/database_backup_service.dart';
import 'package:top_gym_app/data/repositories/gym_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  test(
    'online backup restores safely and preserves a pre-restore copy',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'top-gym-backup-',
      );
      final databasePath = '${directory.path}${Platform.pathSeparator}local.db';
      final backupPath = '${directory.path}${Platform.pathSeparator}backup.db';
      var database = AppDatabase.forTesting(NativeDatabase(File(databasePath)));
      addTearDown(() async {
        try {
          await database.close();
        } catch (_) {
          // The successful path closes the reopened database explicitly.
        }
        await directory.delete(recursive: true);
      });
      await database.seedApprovedPlans();
      final owner = await LocalAuthService(database, iterations: 1000)
          .createFirstOwner(
            username: 'owner.backup',
            displayName: 'Backup Owner',
            password: 'backup-test-passphrase',
          );
      final repository = GymRepository(database);
      await repository.createMember(
        actor: owner.id,
        memberCode: 'TG-ORIGINAL',
        name: 'Original Member',
        phone: '01000000000',
      );
      final original =
          await (database.select(database.members)
                ..where((member) => member.memberCode.equals('TG-ORIGINAL')))
              .getSingle();
      await repository.updateMember(
        memberId: original.id,
        actor: owner.id,
        name: 'Original Member Updated',
        phone: original.phone,
        notes: 'Profile edit before partial sync backup',
      );
      await database.customStatement(
        "UPDATE sync_outbox SET state = 'acknowledged', acknowledged_at = ? WHERE sequence = 1",
        [DateTime.now().toUtc().millisecondsSinceEpoch],
      );
      final sourceOutbox = await (database.select(
        database.syncOutbox,
      )..orderBy([(row) => OrderingTerm.asc(row.sequence)])).get();
      expect(sourceOutbox.map((row) => row.state), ['acknowledged', 'pending']);

      final backup = await DatabaseBackupService.createBackup(
        database,
        destinationPath: backupPath,
      );
      expect(await backup.exists(), isTrue);
      await expectLater(
        DatabaseBackupService.createBackup(
          database,
          destinationPath: backupPath,
        ),
        throwsStateError,
      );

      await repository.createMember(
        actor: owner.id,
        memberCode: 'TG-AFTER-BACKUP',
        name: 'Later Member',
        phone: '01000000001',
      );
      await database.close();

      final restored = await DatabaseBackupService.restore(
        backupPath: backup.path,
        activeDatabasePath: databasePath,
      );
      expect(restored.preRestoreBackup, isNotNull);
      expect(await restored.preRestoreBackup!.exists(), isTrue);

      database = AppDatabase.forTesting(NativeDatabase(File(databasePath)));
      final members = await database.select(database.members).get();
      expect(members.map((member) => member.memberCode), ['TG-ORIGINAL']);
      expect(members.single.name, 'Original Member Updated');
      final restoredOutbox = await (database.select(
        database.syncOutbox,
      )..orderBy([(row) => OrderingTerm.asc(row.sequence)])).get();
      expect(restoredOutbox.map((row) => row.state), [
        'acknowledged',
        'pending',
      ]);
      expect(restoredOutbox.last.operationId, sourceOutbox.last.operationId);
      expect(
        await LocalAuthService(database, iterations: 1000).hasAccounts(),
        isTrue,
      );
      await database.close();

      // The safety copy represents the database that was active just before
      // restoration, so it retains the post-backup change for recovery.
      final safety = AppDatabase.forTesting(
        NativeDatabase(restored.preRestoreBackup!),
      );
      expect(await safety.select(safety.members).get(), hasLength(2));
      expect(await safety.select(safety.syncOutbox).get(), hasLength(3));
      await safety.close();
    },
  );
}
