import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mas_mobilidad/backend/backend.dart';

Uint8List _buildMinimalValidWebp({int payloadBytes = 32}) {
  final bytes = Uint8List(payloadBytes);
  // "RIFF"
  bytes[0] = 0x52;
  bytes[1] = 0x49;
  bytes[2] = 0x46;
  bytes[3] = 0x46;
  // "WEBP"
  bytes[8] = 0x57;
  bytes[9] = 0x45;
  bytes[10] = 0x42;
  bytes[11] = 0x50;
  return bytes;
}

void main() {
  group('Telemetry & WebP Media', () {
    test('MovementAnomalyDetector detects sudden stops and unexpected U-turns',
        () {
      const detector = MovementAnomalyDetector();
      final points = [
        // Walking north at 1.1 m/s
        const GnssPoint(
          coordinate: GeoCoordinate(latitude: 19.4300, longitude: -99.1400),
          timestampEpochMs: 0,
          speedMetersPerSecond: 1.1,
          headingDegrees: 0,
        ),
        // Sudden stop for 10 seconds
        const GnssPoint(
          coordinate: GeoCoordinate(latitude: 19.4301, longitude: -99.1400),
          timestampEpochMs: 2000,
          speedMetersPerSecond: 0.05,
          headingDegrees: 0,
        ),
        const GnssPoint(
          coordinate: GeoCoordinate(latitude: 19.4301, longitude: -99.1400),
          timestampEpochMs: 12000,
          speedMetersPerSecond: 0.0,
          headingDegrees: 0,
        ),
        // Resumes walking in the opposite direction (~180 degree U-turn)
        const GnssPoint(
          coordinate: GeoCoordinate(latitude: 19.43015, longitude: -99.1400),
          timestampEpochMs: 15000,
          speedMetersPerSecond: 1.0,
          headingDegrees: 180,
        ),
      ];

      final anomalies = detector.analyze(points);
      expect(
        anomalies.map((a) => a.type),
        containsAll([
          TelemetryAnomalyType.suddenStop,
          TelemetryAnomalyType.unexpectedUTurn,
        ]),
      );
    });

    test('GnssTraceRecorder filters noisy fixes and persists valid session',
        () async {
      final repo = InMemoryLocalStore();
      final recorder = GnssTraceRecorder(repository: repo);

      recorder.startSession(
        traceId: 'TRACE-OFFLINE-1',
        profile: MobilityProfile.electricWheelchair,
      );

      // Accepted valid fix
      expect(
        recorder.recordPoint(
          const GnssPoint(
            coordinate: GeoCoordinate(
              latitude: 19.4320,
              longitude: -99.1410,
              accuracyMeters: 6.0,
            ),
            timestampEpochMs: 1000,
            speedMetersPerSecond: 1.2,
            headingDegrees: 90,
          ),
        ),
        isTrue,
      );

      // Rejected noisy accuracy (> 25m)
      expect(
        recorder.recordPoint(
          const GnssPoint(
            coordinate: GeoCoordinate(
              latitude: 19.4321,
              longitude: -99.1410,
              accuracyMeters: 60.0,
            ),
            timestampEpochMs: 2000,
            speedMetersPerSecond: 1.2,
            headingDegrees: 90,
          ),
        ),
        isFalse,
      );

      // Rejected jitter (< 1.5m displacement, similar speed)
      expect(
        recorder.recordPoint(
          const GnssPoint(
            coordinate: GeoCoordinate(
              latitude: 19.432001,
              longitude: -99.141001,
              accuracyMeters: 5.0,
            ),
            timestampEpochMs: 2500,
            speedMetersPerSecond: 1.15,
            headingDegrees: 90,
          ),
        ),
        isFalse,
      );

      // Accepted sudden stop (same position, sharp speed drop)
      expect(
        recorder.recordPoint(
          const GnssPoint(
            coordinate: GeoCoordinate(
              latitude: 19.432001,
              longitude: -99.141001,
              accuracyMeters: 5.0,
            ),
            timestampEpochMs: 12000,
            speedMetersPerSecond: 0.0,
            headingDegrees: 90,
          ),
        ),
        isTrue,
      );

      final trace = await recorder.finishSession();
      expect(trace.points.length, 2);
      expect(trace.synced, isFalse);
      expect((await repo.listGnssTraces(onlyUnsynced: true)).length, 1);
    });

    test('WebpEvidenceProcessor validates WebP header, cap, checksum, and save',
        () async {
      final tempDir =
          await Directory.systemTemp.createTemp('mas_mobilidad_webp_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      const processor = WebpEvidenceProcessor(maxEvidenceBytes: 1024);
      final webpBytes = _buildMinimalValidWebp(payloadBytes: 64);

      final evidence = await processor.processAndSave(
        evidenceId: 'ev-001',
        rawBytes: webpBytes,
        widthPx: 800,
        heightPx: 600,
        outputDirectoryPath: tempDir.path,
        includeBase64ForSync: true,
      );

      expect(evidence.mimeType, 'image/webp');
      expect(evidence.byteSize, 64);
      expect(evidence.checksumHex.length, 16);
      expect(evidence.base64Data, isNotNull);
      expect(File(evidence.localFilePath).existsSync(), isTrue);

      // Reject non-WebP bytes
      expect(
        () => processor.processAndSave(
          evidenceId: 'ev-bad',
          rawBytes: Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]),
          widthPx: 100,
          heightPx: 100,
        ),
        throwsA(isA<InvalidContractException>()),
      );

      // Reject oversized WebP bytes
      expect(
        () => processor.processAndSave(
          evidenceId: 'ev-huge',
          rawBytes: _buildMinimalValidWebp(payloadBytes: 2048),
          widthPx: 4000,
          heightPx: 3000,
        ),
        throwsA(isA<PayloadTooLargeException>()),
      );
    });
  });
}
