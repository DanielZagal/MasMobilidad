import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mas_mobilidad/backend/backend.dart';
import 'package:mas_mobilidad/platform/offline/offline_platform.dart';

Uint8List _validWebpStub(int length) {
  final bytes = Uint8List(length);
  bytes[0] = 0x52; // R
  bytes[1] = 0x49; // I
  bytes[2] = 0x46; // F
  bytes[3] = 0x46; // F
  bytes[8] = 0x57; // W
  bytes[9] = 0x45; // E
  bytes[10] = 0x42; // B
  bytes[11] = 0x50; // P
  return bytes;
}

void main() {
  group('FlutterWebpEncoder', () {
    test('Encodes via delegate and integrates with WebpEvidenceProcessor',
        () async {
      int? capturedQuality;
      int? capturedMaxDim;

      final encoder = FlutterWebpEncoder(
        compressDelegate: (raw, {required quality, required maxDimensionPx}) async {
          capturedQuality = quality;
          capturedMaxDim = maxDimensionPx;
          return _validWebpStub(48);
        },
      );

      final processor = WebpEvidenceProcessor(encoder: encoder);
      final evidence = await processor.processAndSave(
        evidenceId: 'ev-adapter-01',
        rawBytes: Uint8List.fromList([9, 8, 7, 6, 5]),
        widthPx: 1280,
        heightPx: 720,
        quality: 70,
        maxDimensionPx: 1024,
        includeBase64ForSync: true,
      );

      expect(capturedQuality, 70);
      expect(capturedMaxDim, 1024);
      expect(evidence.mimeType, 'image/webp');
      expect(evidence.byteSize, 48);
      expect(evidence.base64Data, isNotNull);
    });

    test('Rejects empty input and wraps empty encoder output in BackendException',
        () async {
      final emptyOutputEncoder = FlutterWebpEncoder(
        compressDelegate: (raw, {required quality, required maxDimensionPx}) async =>
            Uint8List(0),
      );

      expect(
        () => emptyOutputEncoder.encodeToWebp(Uint8List(0)),
        throwsA(isA<InvalidContractException>()),
      );
      expect(
        () => emptyOutputEncoder.encodeToWebp(Uint8List.fromList([1, 2, 3])),
        throwsA(isA<BackendException>()),
      );
    });
  });
}
