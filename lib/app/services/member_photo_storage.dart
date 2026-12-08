import 'dart:typed_data';

import 'package:image/image.dart' as image;

import 'member_photo_storage_stub.dart'
    if (dart.library.io) 'member_photo_storage_io.dart'
    as platform;

enum MemberPhotoFailure { tooLarge, unsupportedFormat, invalidImage }

class MemberPhotoException implements Exception {
  const MemberPhotoException(this.failure);
  final MemberPhotoFailure failure;
}

class StoredMemberPhoto {
  const StoredMemberPhoto({required this.path, required this.sizeBytes});
  final String path;
  final int sizeBytes;
}

/// Device-local, content-compressed member imagery. The Windows implementation
/// stores files under LocalAppData, outside both the application and dist.
abstract interface class MemberPhotoStorage {
  factory MemberPhotoStorage.local({String? rootPath}) =>
      platform.createMemberPhotoStorage(rootPath: rootPath);

  Future<StoredMemberPhoto> save(Uint8List bytes);
  Future<void> delete(String path);

  static const maxInputBytes = 8 * 1024 * 1024;
  static const maxStoredBytes = 2 * 1024 * 1024;
  static const maxImagePixels = 24 * 1000 * 1000;

  static Uint8List prepare(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxInputBytes) {
      throw const MemberPhotoException(MemberPhotoFailure.tooLarge);
    }

    image.Decoder? decoder;
    if (_isJpeg(bytes)) {
      decoder = image.JpegDecoder(maxPixels: maxImagePixels);
    } else if (_isPng(bytes)) {
      decoder = image.PngDecoder(maxPixels: maxImagePixels);
    } else if (_isWebP(bytes)) {
      decoder = image.WebPDecoder()..maxPixels = maxImagePixels;
    } else {
      throw const MemberPhotoException(MemberPhotoFailure.unsupportedFormat);
    }

    try {
      final decoded = decoder.decode(bytes, frame: 0);
      if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
        throw const MemberPhotoException(MemberPhotoFailure.invalidImage);
      }
      final oriented = image.bakeOrientation(decoded);
      final square = image.copyResizeCropSquare(
        oriented,
        size: 512,
        interpolation: image.Interpolation.linear,
      );
      final flattened = image.Image(width: 512, height: 512, numChannels: 3);
      image.fill(flattened, color: image.ColorRgb8(255, 255, 255));
      image.compositeImage(flattened, square);
      var output = image.encodeJpg(flattened, quality: 84);
      if (output.length > maxStoredBytes) {
        output = image.encodeJpg(
          image.copyResizeCropSquare(
            flattened,
            size: 384,
            interpolation: image.Interpolation.linear,
          ),
          quality: 72,
        );
      }
      if (output.length > maxStoredBytes) {
        throw const MemberPhotoException(MemberPhotoFailure.tooLarge);
      }
      return output;
    } on MemberPhotoException {
      rethrow;
    } catch (_) {
      throw const MemberPhotoException(MemberPhotoFailure.invalidImage);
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
    for (var i = 0; i < signature.length; i++) {
      if (bytes[i] != signature[i]) return false;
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
