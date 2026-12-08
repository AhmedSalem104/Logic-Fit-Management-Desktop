import 'dart:typed_data';

import 'training_image_storage.dart';

TrainingImageStorage createTrainingImageStorage({String? rootPath}) =>
    const _UnsupportedTrainingImageStorage();

class _UnsupportedTrainingImageStorage implements TrainingImageStorage {
  const _UnsupportedTrainingImageStorage();

  @override
  Future<StoredTrainingImage> save(PreparedTrainingImage image) =>
      Future.error(UnsupportedError('Local image storage is unavailable.'));

  @override
  Future<Uint8List> read(String path) =>
      Future.error(UnsupportedError('Local image storage is unavailable.'));

  @override
  Future<void> delete(String path) =>
      Future.error(UnsupportedError('Local image storage is unavailable.'));
}
