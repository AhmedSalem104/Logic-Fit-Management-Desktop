import 'dart:typed_data';

import 'member_photo_storage.dart';

MemberPhotoStorage createMemberPhotoStorage({String? rootPath}) =>
    const _UnsupportedPhotoStorage();

class _UnsupportedPhotoStorage implements MemberPhotoStorage {
  const _UnsupportedPhotoStorage();

  @override
  Future<StoredMemberPhoto> save(Uint8List bytes) => Future.error(
    UnsupportedError('Local member photos require a desktop app.'),
  );

  @override
  Future<void> delete(String path) => Future<void>.value();
}
