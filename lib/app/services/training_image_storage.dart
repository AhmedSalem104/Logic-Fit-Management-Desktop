import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as image;

import 'training_image_storage_stub.dart'
    if (dart.library.io) 'training_image_storage_io.dart'
    as platform;

enum TrainingImageFailure { tooLarge, unsupportedFormat, invalidImage }

class TrainingImageException implements Exception {
  const TrainingImageException(this.failure);
  final TrainingImageFailure failure;
}

class PreparedTrainingImage {
  const PreparedTrainingImage({
    required this.bytes,
    required this.sha256,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final String sha256;
  final int width;
  final int height;
}

class StoredTrainingImage extends PreparedTrainingImage {
  const StoredTrainingImage({
    required super.bytes,
    required super.sha256,
    required super.width,
    required super.height,
    required this.path,
    required this.createdNewFile,
  });

  final String path;
  final bool createdNewFile;
}

abstract interface class TrainingImageStorage {
  factory TrainingImageStorage.local({String? rootPath}) =>
      platform.createTrainingImageStorage(rootPath: rootPath);

  Future<StoredTrainingImage> save(PreparedTrainingImage image);
  Future<Uint8List> read(String path);
  Future<void> delete(String path);

  static const maxInputBytes = 16 * 1024 * 1024;
  static const maxStoredBytes = 5 * 1024 * 1024;
  static const maxImagePixels = 48 * 1000 * 1000;
  static const maxSide = 1600;

  static PreparedTrainingImage prepare(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxInputBytes) {
      throw const TrainingImageException(TrainingImageFailure.tooLarge);
    }
    image.Decoder? decoder;
    if (_isJpeg(bytes)) {
      decoder = image.JpegDecoder(maxPixels: maxImagePixels);
    } else if (_isPng(bytes)) {
      decoder = image.PngDecoder(maxPixels: maxImagePixels);
    } else if (_isWebP(bytes)) {
      decoder = image.WebPDecoder()..maxPixels = maxImagePixels;
    } else {
      throw const TrainingImageException(
        TrainingImageFailure.unsupportedFormat,
      );
    }
    try {
      final decoded = decoder.decode(bytes, frame: 0);
      if (decoded == null || decoded.width < 1 || decoded.height < 1) {
        throw const TrainingImageException(TrainingImageFailure.invalidImage);
      }
      var oriented = image.bakeOrientation(decoded);
      final longestSide = oriented.width > oriented.height
          ? oriented.width
          : oriented.height;
      if (longestSide > maxSide) {
        final scale = maxSide / longestSide;
        oriented = image.copyResize(
          oriented,
          width: (oriented.width * scale).round(),
          height: (oriented.height * scale).round(),
          interpolation: image.Interpolation.linear,
        );
      }
      final flattened = image.Image(
        width: oriented.width,
        height: oriented.height,
        numChannels: 3,
      );
      image.fill(flattened, color: image.ColorRgb8(248, 248, 255));
      image.compositeImage(flattened, oriented);
      var result = image.encodeJpg(flattened, quality: 88);
      if (result.length > maxStoredBytes) {
        final scale =
            1200 /
            (flattened.width > flattened.height
                ? flattened.width
                : flattened.height);
        final reduced = image.copyResize(
          flattened,
          width: (flattened.width * scale).round(),
          height: (flattened.height * scale).round(),
          interpolation: image.Interpolation.linear,
        );
        result = image.encodeJpg(reduced, quality: 80);
        oriented = reduced;
      }
      if (result.length > maxStoredBytes) {
        throw const TrainingImageException(TrainingImageFailure.tooLarge);
      }
      final encoded = Uint8List.fromList(result);
      return PreparedTrainingImage(
        bytes: encoded,
        sha256: sha256.convert(encoded).toString(),
        width: oriented.width,
        height: oriented.height,
      );
    } on TrainingImageException {
      rethrow;
    } catch (_) {
      throw const TrainingImageException(TrainingImageFailure.invalidImage);
    }
  }

  static bool _isJpeg(Uint8List bytes) =>
      bytes.length >= 3 &&
      bytes[0] == 0xff &&
      bytes[1] == 0xd8 &&
      bytes[2] == 0xff;

  static bool _isPng(Uint8List bytes) {
    const signature = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length < signature.length) return false;
    for (var index = 0; index < signature.length; index++) {
      if (bytes[index] != signature[index]) return false;
    }
    return true;
  }

  static bool _isWebP(Uint8List bytes) =>
      bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50;
}
