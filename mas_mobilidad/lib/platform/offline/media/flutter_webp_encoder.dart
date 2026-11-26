/// Module: platform/offline/media/flutter_webp_encoder.dart
/// Responsibility: Native Android/Flutter `WebP` image encoder implementing the
///   pure-Dart [WebpEncoder] interface via `flutter_image_compress`.
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Compresses captured barrier photos into lightweight `WebP`
///     files offline for later Gemini 2.5 Flash auditing.
/// Verification: Covered by `test/platform/offline/flutter_webp_encoder_test.dart`.
library;

import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:mas_mobilidad/backend/backend.dart';

/// Delegate signature enabling deterministic testing on desktop hosts.
typedef WebpCompressDelegate = Future<Uint8List> Function(
  Uint8List rawBytes, {
  required int quality,
  required int maxDimensionPx,
});

/// Hardware-accelerated `WebP` encoder backed by `flutter_image_compress`.
class FlutterWebpEncoder implements WebpEncoder {
  final WebpCompressDelegate _compressDelegate;

  const FlutterWebpEncoder({
    this._compressDelegate = _defaultCompress,
  });

  @override
  Future<Uint8List> encodeToWebp(
    Uint8List rawBytes, {
    int quality = 75,
    int maxDimensionPx = 1280,
  }) async {
    if (rawBytes.isEmpty) {
      throw const InvalidContractException(
        'Cannot encode empty image buffer to WebP.',
        validationErrors: ['EMPTY_IMAGE_BYTES'],
      );
    }

    try {
      final compressed = await _compressDelegate(
        rawBytes,
        quality: quality,
        maxDimensionPx: maxDimensionPx,
      );
      if (compressed.isEmpty) {
        throw const BackendException(
          'WebP encoder returned an empty byte buffer.',
        );
      }
      return compressed;
    } on BackendException {
      rethrow;
    } catch (e) {
      throw BackendException('Failed to compress image to WebP', cause: e);
    }
  }

  static Future<Uint8List> _defaultCompress(
    Uint8List rawBytes, {
    required int quality,
    required int maxDimensionPx,
  }) {
    return FlutterImageCompress.compressWithList(
      rawBytes,
      minWidth: maxDimensionPx,
      minHeight: maxDimensionPx,
      quality: quality,
      format: CompressFormat.webp,
    );
  }
}
