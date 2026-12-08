import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'training_image_storage.dart';

TrainingImageStorage createTrainingImageStorage({String? rootPath}) =>
    _LocalTrainingImageStorage(rootPath: rootPath);

class _LocalTrainingImageStorage implements TrainingImageStorage {
  _LocalTrainingImageStorage({this.rootPath});
  final String? rootPath;

  Directory get _root {
    if (rootPath != null) return Directory(rootPath!);
    final appData = Platform.environment['LOCALAPPDATA'];
    final profile = Platform.environment['USERPROFILE'];
    final base = appData?.trim().isNotEmpty == true
        ? appData!
        : '${profile ?? Directory.current.path}${Platform.pathSeparator}AppData${Platform.pathSeparator}Local';
    return Directory(
      '$base${Platform.pathSeparator}LogicFit${Platform.pathSeparator}training-library',
    );
  }

  @override
  Future<StoredTrainingImage> save(PreparedTrainingImage image) async {
    final root = _root;
    await root.create(recursive: true);
    final destination = File(
      '${root.path}${Platform.pathSeparator}${image.sha256}.jpg',
    );
    if (await destination.exists()) {
      final existing = await destination.readAsBytes();
      if (sha256.convert(existing).toString() != image.sha256) {
        throw StateError('Stored image hash did not match its content key.');
      }
      return StoredTrainingImage(
        bytes: image.bytes,
        sha256: image.sha256,
        width: image.width,
        height: image.height,
        path: destination.absolute.path,
        createdNewFile: false,
      );
    }
    final temp = File('${destination.path}.part');
    try {
      await temp.writeAsBytes(image.bytes, flush: true);
      await temp.rename(destination.path);
    } catch (_) {
      if (await temp.exists()) await temp.delete();
      if (await destination.exists()) await destination.delete();
      rethrow;
    }
    return StoredTrainingImage(
      bytes: image.bytes,
      sha256: image.sha256,
      width: image.width,
      height: image.height,
      path: destination.absolute.path,
      createdNewFile: true,
    );
  }

  @override
  Future<Uint8List> read(String path) async {
    final file = File(path).absolute;
    final rootPath = (await _root.resolveSymbolicLinks()).toLowerCase();
    final filePath = (await file.resolveSymbolicLinks()).toLowerCase();
    if (!filePath.startsWith(
      '$rootPath${Platform.pathSeparator.toLowerCase()}',
    )) {
      throw ArgumentError('Refusing to read outside the training image store.');
    }
    return file.readAsBytes();
  }

  @override
  Future<void> delete(String path) async {
    final file = File(path).absolute;
    if (!await file.exists()) return;
    final rootPath = (await _root.resolveSymbolicLinks()).toLowerCase();
    final filePath = (await file.resolveSymbolicLinks()).toLowerCase();
    if (!filePath.startsWith(
      '$rootPath${Platform.pathSeparator.toLowerCase()}',
    )) {
      throw ArgumentError(
        'Refusing to delete outside the training image store.',
      );
    }
    await file.delete();
  }
}
