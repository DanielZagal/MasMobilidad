/// Module: media/webp_evidence_processor.dart
/// Responsibility: Validates, encodes (via pluggable [WebpEncoder]), checksums,
///   and stores photographic barrier evidence in `WebP` format within strict
///   byte budgets.
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Capture and compression of photographic evidence in `WebP`
///     format for multimodal auditing by Gemini 2.5 Flash on sync.
/// Verification: Covered by `test/backend/telemetry_and_media_test.dart`.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../core/app_config.dart';
import '../models/barrier_report.dart';

/// Pluggable WebP image encoder contract.
///
/// UI/platform layers can inject a native Android/Flutter compressor while
/// pure-Dart tests and pre-compressed WebP inputs can use
/// [PassthroughWebpEncoder].
abstract interface class WebpEncoder {
  Future<Uint8List> encodeToWebp(
    Uint8List rawBytes, {
    int quality = 75,
    int maxDimensionPx = 1280,
  });
}

/// Default pure-Dart [WebpEncoder] assuming input bytes are already WebP.
class PassthroughWebpEncoder implements WebpEncoder {
  const PassthroughWebpEncoder();

  @override
  Future<Uint8List> encodeToWebp(
    Uint8List rawBytes, {
    int quality = 75,
    int maxDimensionPx = 1280,
  }) async =>
      rawBytes;
}

/// Processes, validates, checksums, and persists WebP photographic evidence.
class WebpEvidenceProcessor {
  final WebpEncoder _encoder;
  final int maxEvidenceBytes;

  const WebpEvidenceProcessor({
    this._encoder = const PassthroughWebpEncoder(),
    this.maxEvidenceBytes = 256 * 1024,
  });

  /// Checks standard RIFF/WEBP container magic bytes (`RIFF....WEBP`).
  static bool hasValidWebpHeader(Uint8List bytes) {
    if (bytes.length < 12) {
      return false;
    }
    // ASCII "RIFF" at offset 0..3 and "WEBP" at offset 8..11.
    return bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50;
  }

  /// Deterministic pure-Dart 64-bit FNV-1a hex digest for deduplication and
  /// integrity checks without requiring external crypto packages.
  static String computeFnv1a64Hex(Uint8List bytes) {
    final mask64 = BigInt.parse('FFFFFFFFFFFFFFFF', radix: 16);
    final prime = BigInt.parse('100000001b3', radix: 16);
    var hash = BigInt.parse('cbf29ce484222325', radix: 16);

    for (final byte in bytes) {
      hash = (hash ^ BigInt.from(byte)) & mask64;
      hash = (hash * prime) & mask64;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }

  /// Encodes/validates [rawBytes] as WebP, enforces [maxEvidenceBytes],
  /// optionally writes `<evidenceId>.webp` inside [outputDirectoryPath], and
  /// returns a [PhotoEvidence] record.
  Future<PhotoEvidence> processAndSave({
    required String evidenceId,
    required Uint8List rawBytes,
    required int widthPx,
    required int heightPx,
    int quality = 75,
    int maxDimensionPx = 1280,
    String? outputDirectoryPath,
    bool includeBase64ForSync = false,
  }) async {
    if (evidenceId.trim().isEmpty) {
      throw const InvalidContractException(
        'Evidence ID must not be empty.',
        validationErrors: ['EMPTY_EVIDENCE_ID'],
      );
    }

    final webpBytes = await _encoder.encodeToWebp(
      rawBytes,
      quality: quality,
      maxDimensionPx: maxDimensionPx,
    );

    if (!hasValidWebpHeader(webpBytes)) {
      throw const InvalidContractException(
        'Evidence bytes do not have a valid RIFF/WEBP header.',
        validationErrors: ['INVALID_WEBP_HEADER'],
      );
    }

    if (webpBytes.length > maxEvidenceBytes) {
      throw PayloadTooLargeException(
        'Compressed WebP evidence "$evidenceId" is ${webpBytes.length} bytes '
        '(max $maxEvidenceBytes bytes).',
        actualBytes: webpBytes.length,
        maxBytes: maxEvidenceBytes,
      );
    }

    final checksum = computeFnv1a64Hex(webpBytes);
    var localPath = '$evidenceId.webp';

    if (outputDirectoryPath != null && outputDirectoryPath.trim().isNotEmpty) {
      final dir = Directory(outputDirectoryPath);
      await dir.create(recursive: true);
      final sep = Platform.pathSeparator;
      final normalized = outputDirectoryPath.endsWith(sep)
          ? outputDirectoryPath.substring(0, outputDirectoryPath.length - 1)
          : outputDirectoryPath;
      localPath = '$normalized$sep$evidenceId.webp';
      await File(localPath).writeAsBytes(webpBytes, flush: true);
    }

    return PhotoEvidence(
      evidenceId: evidenceId,
      localFilePath: localPath,
      byteSize: webpBytes.length,
      widthPx: widthPx,
      heightPx: heightPx,
      checksumHex: checksum,
      mimeType: 'image/webp',
      base64Data: includeBase64ForSync ? base64Encode(webpBytes) : null,
    );
  }
}
