import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:top_gym_app/data/local/app_database.dart';
import 'package:top_gym_app/data/local/database_backup_service.dart';
import 'package:top_gym_app/features/branches/domain/branch_constants.dart';
import 'package:top_gym_app/features/store/data/store_repository.dart';
import 'package:top_gym_app/security/local_auth_service.dart';

void main() {
  test(
    'file-backed attachment backup/restore preserves audit and partially acknowledged outbox',
    () async {
      final directory = Directory.systemTemp.createTempSync(
            'logic-fit-store-backup-',
          ),
          file = File('${directory.path}/store.sqlite');
      var db = AppDatabase.forTesting(NativeDatabase(file));
      final owner = await LocalAuthService(db, iterations: 1000)
          .createFirstOwner(
            username: 'backup.owner',
            displayName: 'Owner',
            password: 'store-backup-password',
          );
      var repo = StoreRepository(
        db,
        actorId: owner.id,
        branchId: BranchBootstrap.mainId,
      );
      final id = await repo.saveProduct(
        operationId: 'product-operation',
        nameAr: 'Backup product',
      );
      final image = File('${directory.path}/image.png');
      image.writeAsBytesSync(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
        ),
      );
      final attachment = await repo.attach(
        operationId: 'attachment-operation',
        path: image.path,
        productId: id,
      );
      // Explicitly acknowledged only in this synthetic fixture to test restoration.
      await db.customStatement(
        "UPDATE sync_outbox SET state='acknowledged',acknowledged_at=1 WHERE operation_id='product-operation'",
      );
      final before = (await db.select(db.syncOutbox).get())
          .map((r) => r.toJson())
          .toList();
      final backup = await DatabaseBackupService.createBackup(
        db,
        destinationPath: '${directory.path}/backup.sqlite',
      );
      final restored = File('${directory.path}/restored.sqlite');
      await db.close();
      await DatabaseBackupService.restore(
        backupPath: backup.path,
        activeDatabasePath: restored.path,
      );
      db = AppDatabase.forTesting(NativeDatabase(restored));
      repo = StoreRepository(
        db,
        actorId: owner.id,
        branchId: BranchBootstrap.mainId,
      );
      expect(
        (await db.select(db.syncOutbox).get()).map((r) => r.toJson()).toList(),
        before,
      );
      expect(
        await repo.saveProduct(
          operationId: 'product-operation',
          nameAr: 'Backup product',
        ),
        id,
      );
      expect(
        (await db.select(db.syncOutbox).get()).map((r) => r.toJson()).toList(),
        before,
      );
      expect(
        await (await repo.attachment(attachment)).readAsBytes(),
        image.readAsBytesSync(),
      );
      await db.close();
      final attachmentFiles = Directory(
        '${backup.path}.store-files',
      ).listSync().whereType<File>().where((f) => f.path.endsWith('.png'));
      attachmentFiles.single.writeAsStringSync('corrupt');
      await expectLater(
        DatabaseBackupService.restore(
          backupPath: backup.path,
          activeDatabasePath: restored.path,
        ),
        throwsA(isA<StateError>()),
      );
      db = AppDatabase.forTesting(NativeDatabase(restored));
      expect(await db.select(db.localStaffAccounts).get(), hasLength(1));
      await db.close();
    },
  );
  final source = Platform.environment['LOGIC_FIT_V8_BACKUP'];
  test(
    'real v8 backup copy migrates additively without changing any historical cell or outbox',
    () async {
      final folder = Directory.systemTemp.createTempSync('logic-fit-store-v9-'),
          copy = File('${folder.path}/copy.sqlite');
      File(source!).copySync(copy.path);
      Map<String, Object?> snapshot(sqlite.Database raw) {
        final result = <String, Object?>{};
        for (final r in raw.select(
          "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'store_%'",
        )) {
          final table = r['name'] as String;
          final rows =
              raw
                  .select('SELECT * FROM "$table"')
                  .map((r) => jsonEncode(r.values.toList()))
                  .toList()
                ..sort();
          result[table] = {
            'rows': rows.length,
            'hash': sha256.convert(utf8.encode(jsonEncode(rows))).toString(),
          };
        }
        return result;
      }

      var raw = sqlite.sqlite3.open(copy.path);
      expect(raw.select('PRAGMA user_version').single.values.single, 8);
      final before = snapshot(raw);
      raw.close();
      final db = AppDatabase.forTesting(NativeDatabase(copy));
      expect(
        (await db.customSelect('PRAGMA user_version').getSingle())
            .data
            .values
            .single,
        18,
      );
      await db.close();
      raw = sqlite.sqlite3.open(copy.path, mode: sqlite.OpenMode.readOnly);
      expect(snapshot(raw), before);
      expect(raw.select('PRAGMA integrity_check').single.values.single, 'ok');
      expect(raw.select('PRAGMA foreign_key_check'), isEmpty);
      final evidence = Directory('dist/.evidence/store-v9');
      evidence.createSync(recursive: true);
      File('${evidence.path}/migration-copy.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({
          'schema_before': 8,
          'schema_after': 18,
          'historical_tables': before,
          'copy': copy.path,
          'integrity': 'ok',
          'foreign_key_violations': 0,
          'pending': raw
              .select(
                "SELECT count(*) n FROM sync_outbox WHERE state='pending'",
              )
              .single['n'],
        }),
      );
      raw.close();
    },
    skip: source == null
        ? 'Requires a verified v8 backup, never the real database.'
        : false,
  );
}
