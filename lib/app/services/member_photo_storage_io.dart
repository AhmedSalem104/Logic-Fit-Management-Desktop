import 'dart:io';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

import 'member_photo_storage.dart';

MemberPhotoStorage createMemberPhotoStorage({String? rootPath}) =>
    _LocalMemberPhotoStorage(rootPath: rootPath);

class _LocalMemberPhotoStorage implements MemberPhotoStorage {
  static const _uuid = Uuid();
  _LocalMemberPhotoStorage({this.rootPath});
  final String? rootPath;

  Directory get _root {
    if (rootPath != null) return Directory(rootPath!);
    final localAppData = Platform.environment['LOCALAPPDATA'];
    final userProfile = Platform.environment['USERPROFILE'];
    final base = localAppData?.trim().isNotEmpty == true
        ? localAppData!
        : '${userProfile ?? Directory.current.path}${Platform.pathSeparator}AppData${Platform.pathSeparator}Local';
    return Directory(
      '$base${Platform.pathSeparator}LogicFit${Platform.pathSeparator}member-photos',
    );
  }

  @override
  Future<StoredMemberPhoto> save(Uint8List bytes) async {
    final prepared = MemberPhotoStorage.prepare(bytes);
    final root = _root;
    await root.create(recursive: true);
    final id = _uuid.v4();
    final destination = File('${root.path}${Platform.pathSeparator}$id.jpg');
    final temporary = File('${destination.path}.part');
    try {
      await temporary.writeAsBytes(prepared, flush: true);
      await temporary.rename(destination.path);
      return StoredMemberPhoto(
        path: destination.absolute.path,
        sizeBytes: prepared.length,
      );
    } catch (_) {
      if (await temporary.exists()) await temporary.delete();
      if (await destination.exists()) await destination.delete();
      rethrow;
    }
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
        'Refusing to delete a file outside the photo directory.',
      );
    }
    await file.delete();
  }
}
