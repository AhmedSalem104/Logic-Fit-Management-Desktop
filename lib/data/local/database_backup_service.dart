import 'dart:io';
import 'dart:convert';
import 'package:crypto/crypto.dart';

import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:uuid/uuid.dart';

import 'app_database.dart';

class BackupRestoreResult {
  const BackupRestoreResult({
    required this.restoredDatabase,
    required this.preRestoreBackup,
  });

  final File restoredDatabase;
  final File? preRestoreBackup;
}

/// Creates consistent, validated SQLite snapshots and safely restores them.
/// The app database must be closed before [restore] is called.
class DatabaseBackupService {
  DatabaseBackupService._();

  static const _uuid = Uuid();
  static const _currentSchemaVersion = 18;

  static Future<File> createBackup(
    AppDatabase database, {
    required String destinationPath,
  }) async {
    final destination = File(destinationPath).absolute;
    if (await destination.exists()) {
      throw StateError('Backup destination already exists.');
    }
    await destination.parent.create(recursive: true);
    try {
      await database.customSelect('PRAGMA wal_checkpoint(FULL)').get();
      final sqlPath = destination.path.replaceAll("'", "''");
      await database.customStatement("VACUUM INTO '$sqlPath'");
      _validate(destination.path);
      final files = await database.customSelect('PRAGMA database_list').get();
      final source =
          files.firstWhere((r) => r.data['name'] == 'main').data['file']
              as String;
      await _copyStoreFiles(destination.path, source, destination.path);
      await _copyTrainingMediaFiles(destination.path, destination.path);
      return destination;
    } catch (_) {
      if (await destination.exists()) await destination.delete();
      final mediaBackup = Directory('${destination.path}.training-images');
      if (await mediaBackup.exists()) {
        await mediaBackup.delete(recursive: true);
      }
      rethrow;
    }
  }

  /// Restores [backupPath] into [activeDatabasePath] after all app connections
  /// are closed. It keeps a verified copy of the pre-restore database beside
  /// the active file and uses a same-directory staging file for the swap.
  static Future<BackupRestoreResult> restore({
    required String backupPath,
    required String activeDatabasePath,
    String? trainingMediaRootOverride,
  }) async {
    final backup = File(backupPath).absolute;
    final active = File(activeDatabasePath).absolute;
    if (_samePath(backup.path, active.path)) {
      throw ArgumentError('A database cannot be restored over itself.');
    }
    _validate(backup.path);
    // Validate and copy every referenced file before swapping the database.
    // Content-addressed files are immutable; extra existing files are retained.
    await _copyStoreFiles(backup.path, backup.path, active.path);
    await active.parent.create(recursive: true);

    final id = _uuid.v4();
    final stage = File('${active.path}.restore-$id');
    final preRestore = File('${active.path}.pre-restore-$id.sqlite');
    final heldOriginal = File('${active.path}.old-$id');
    await backup.copy(stage.path);
    try {
      await _restoreTrainingMediaFiles(
        stage.path,
        backup.path,
        rootOverride: trainingMediaRootOverride,
      );
      _validate(stage.path);

      File? safetyCopy;
      if (await active.exists()) {
        _vacuumFile(active.path, preRestore.path);
        _validate(preRestore.path);
        await _copyStoreFiles(preRestore.path, active.path, preRestore.path);
        safetyCopy = preRestore;
      }

      if (await active.exists()) await active.rename(heldOriginal.path);
      await _deleteSidecar('${active.path}-wal');
      await _deleteSidecar('${active.path}-shm');
      try {
        await stage.rename(active.path);
      } catch (_) {
        if (await heldOriginal.exists()) {
          await heldOriginal.rename(active.path);
        }
        rethrow;
      }
      if (await heldOriginal.exists()) await heldOriginal.delete();
      _validate(active.path);
      return BackupRestoreResult(
        restoredDatabase: active,
        preRestoreBackup: safetyCopy,
      );
    } catch (_) {
      if (await stage.exists()) await stage.delete();
      if (await heldOriginal.exists() && !await active.exists()) {
        await heldOriginal.rename(active.path);
      }
      rethrow;
    }
  }

  static void _vacuumFile(String sourcePath, String destinationPath) {
    final source = sqlite.sqlite3.open(sourcePath);
    try {
      source.execute('VACUUM INTO ?', [destinationPath]);
    } finally {
      source.close();
    }
  }

  static Future<void> _copyStoreFiles(
    String snapshot,
    String source,
    String target,
  ) async {
    final raw = sqlite.sqlite3.open(snapshot, mode: sqlite.OpenMode.readOnly);
    List<Map<String, Object?>> rows;
    try {
      if (raw
          .select(
            "SELECT name FROM sqlite_master WHERE type='table' AND name='store_attachments'",
          )
          .isEmpty) {
        return;
      }
      rows = raw
          .select(
            'SELECT DISTINCT relative_path,sha256,bytes FROM store_attachments',
          )
          .map((r) => Map<String, Object?>.from(r))
          .toList();
    } finally {
      raw.close();
    }
    if (rows.isEmpty) return;
    final folder = Directory('$target.store-files');
    await folder.create(recursive: true);
    for (final row in rows) {
      final relative = row['relative_path'] as String;
      if (!RegExp(r'^[a-f0-9]{64}\.(png|jpg|pdf)$').hasMatch(relative)) {
        throw StateError('Invalid attachment path.');
      }
      final file = File('$source.store-files/$relative');
      if (!await file.exists() || await file.length() != row['bytes']) {
        throw StateError('A required Store attachment is missing.');
      }
      final bytes = await file.readAsBytes();
      if (sha256.convert(bytes).toString() != row['sha256']) {
        throw StateError('Store attachment checksum mismatch.');
      }
      final destination = File('${folder.path}/$relative');
      if (await destination.exists()) {
        if (sha256.convert(await destination.readAsBytes()).toString() !=
            row['sha256']) {
          throw StateError('Existing attachment checksum mismatch.');
        }
      } else {
        final temporary = File('${destination.path}.${_uuid.v4()}.tmp');
        await temporary.writeAsBytes(bytes, flush: true);
        await temporary.rename(destination.path);
      }
    }
    await File(
      '${folder.path}/manifest.json',
    ).writeAsString(jsonEncode({'version': 1, 'files': rows}), flush: true);
  }

  /// Training-library bytes are stored outside SQLite under LocalAppData.
  /// Copy the content-addressed files next to the database backup so a
  /// restore can reconstruct the library without copying the app directory.
  static Future<void> _copyTrainingMediaFiles(
    String snapshotPath,
    String sourceDatabasePath,
  ) async {
    final raw = sqlite.sqlite3.open(
      snapshotPath,
      mode: sqlite.OpenMode.readOnly,
    );
    List<Map<String, Object?>> rows;
    try {
      if (raw
          .select(
            "SELECT name FROM sqlite_master WHERE type='table' AND name='training_media_files'",
          )
          .isEmpty) {
        return;
      }
      rows = raw
          .select('SELECT sha256,path,size_bytes FROM training_media_files')
          .map((row) => Map<String, Object?>.from(row))
          .toList(growable: false);
    } finally {
      raw.close();
    }
    if (rows.isEmpty) return;

    final backupDirectory = Directory('$sourceDatabasePath.training-images');
    await backupDirectory.create(recursive: true);
    for (final row in rows) {
      final sha = row['sha256'] as String;
      final sourcePath = row['path'] as String;
      final bytes = row['size_bytes'] as int;
      if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(sha) ||
          !_isTrainingLibraryPath(sourcePath, sha) ||
          bytes <= 0) {
        throw StateError('Invalid training-library media metadata.');
      }
      final source = File(sourcePath);
      if (!await source.exists() || await source.length() != bytes) {
        throw StateError('A required training-library image is missing.');
      }
      final content = await source.readAsBytes();
      if (sha256.convert(content).toString() != sha) {
        throw StateError('Training-library image checksum mismatch.');
      }
      final destination = File(
        '${backupDirectory.path}${Platform.pathSeparator}$sha.jpg',
      );
      if (await destination.exists()) {
        if (sha256.convert(await destination.readAsBytes()).toString() != sha) {
          throw StateError('Backup training image checksum mismatch.');
        }
      } else {
        await destination.writeAsBytes(content, flush: true);
      }
    }
    await File(
      '${backupDirectory.path}${Platform.pathSeparator}manifest.json',
    ).writeAsString(jsonEncode({'version': 1, 'files': rows}), flush: true);
  }

  /// Rehydrates media into the current user's persistent LogicFit media
  /// directory and rewrites only the staged database's absolute file paths.
  /// The active database is not touched until the staged restore is validated.
  static Future<void> _restoreTrainingMediaFiles(
    String stagedDatabasePath,
    String backupPath, {
    String? rootOverride,
  }) async {
    final raw = sqlite.sqlite3.open(stagedDatabasePath);
    List<Map<String, Object?>> rows;
    try {
      if (raw
          .select(
            "SELECT name FROM sqlite_master WHERE type='table' AND name='training_media_files'",
          )
          .isEmpty) {
        return;
      }
      rows = raw
          .select('SELECT id,sha256,size_bytes FROM training_media_files')
          .map((row) => Map<String, Object?>.from(row))
          .toList(growable: false);
      if (rows.isEmpty) return;
      final backupDirectory = Directory('$backupPath.training-images');
      final root = _trainingMediaRoot(rootOverride);
      await root.create(recursive: true);
      for (final row in rows) {
        final sha = row['sha256'] as String;
        final sizeBytes = row['size_bytes'] as int;
        if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(sha) || sizeBytes <= 0) {
          throw StateError('Invalid training-library media metadata.');
        }
        final source = File(
          '${backupDirectory.path}${Platform.pathSeparator}$sha.jpg',
        );
        if (!await source.exists() || await source.length() != sizeBytes) {
          throw StateError('A required backup training image is missing.');
        }
        final content = await source.readAsBytes();
        if (sha256.convert(content).toString() != sha) {
          throw StateError('Backup training image checksum mismatch.');
        }
        final destination = File(
          '${root.path}${Platform.pathSeparator}$sha.jpg',
        );
        if (await destination.exists()) {
          if (sha256.convert(await destination.readAsBytes()).toString() !=
              sha) {
            throw StateError('Existing training image checksum mismatch.');
          }
        } else {
          final temporary = File('${destination.path}.${_uuid.v4()}.tmp');
          await temporary.writeAsBytes(content, flush: true);
          await temporary.rename(destination.path);
        }
        raw.execute('UPDATE training_media_files SET path = ? WHERE id = ?', [
          destination.absolute.path,
          row['id'],
        ]);
      }
    } finally {
      raw.close();
    }
  }

  static Directory _trainingMediaRoot([String? rootOverride]) {
    if (rootOverride != null) return Directory(rootOverride);
    final appData = Platform.environment['LOCALAPPDATA'];
    final profile = Platform.environment['USERPROFILE'];
    final base = appData?.trim().isNotEmpty == true
        ? appData!
        : '${profile ?? Directory.current.path}${Platform.pathSeparator}AppData${Platform.pathSeparator}Local';
    return Directory(
      '$base${Platform.pathSeparator}LogicFit${Platform.pathSeparator}training-library',
    );
  }

  static bool _isTrainingLibraryPath(String path, String sha) {
    final file = File(path).absolute;
    final parent = Directory(file.parent.path);
    final library = parent.path.split(Platform.pathSeparator).last;
    final product = Directory(
      parent.parent.path,
    ).path.split(Platform.pathSeparator).last;
    return library.toLowerCase() == 'training-library' &&
        product.toLowerCase() == 'logicfit' &&
        _samePath(file.path, '${parent.path}${Platform.pathSeparator}$sha.jpg');
  }

  static void _validate(String path) {
    final file = File(path);
    if (!file.existsSync() || file.lengthSync() == 0) {
      throw StateError('Database file is missing or empty.');
    }
    final database = sqlite.sqlite3.open(path, mode: sqlite.OpenMode.readOnly);
    try {
      final integrity = database
          .select('PRAGMA integrity_check')
          .single
          .values
          .first;
      if (integrity != 'ok') throw StateError('SQLite integrity check failed.');
      if (database.select('PRAGMA foreign_key_check').isNotEmpty) {
        throw StateError('SQLite foreign-key check failed.');
      }
      final version =
          database.select('PRAGMA user_version').single.values.first as int;
      if (version < 1 || version > _currentSchemaVersion) {
        throw StateError('Unsupported SQLite schema version $version.');
      }
      final tables = database
          .select("SELECT name FROM sqlite_master WHERE type = 'table'")
          .map((row) => row['name'] as String)
          .toSet();
      if (!tables.containsAll({
        'members',
        'subscriptions',
        'payments',
        'audit_logs',
        'sync_outbox',
      })) {
        throw StateError('Database is missing required TOP GYM tables.');
      }
      if (version >= 12 && !tables.contains('expenses')) {
        throw StateError('Database is missing the version 12 expense ledger.');
      }
    } finally {
      database.close();
    }
  }

  static Future<void> _deleteSidecar(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  static bool _samePath(String left, String right) => Platform.isWindows
      ? left.toLowerCase() == right.toLowerCase()
      : left == right;
}
