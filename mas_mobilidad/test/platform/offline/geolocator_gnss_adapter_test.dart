import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mas_mobilidad/backend/backend.dart';
import 'package:mas_mobilidad/platform/offline/offline_platform.dart';

class _FakeGeolocatorGateway implements GeolocatorGateway {
  bool serviceEnabled = true;
  LocationPermission currentPermission = LocationPermission.whileInUse;
  LocationPermission requestedPermission = LocationPermission.whileInUse;
  int requestCalls = 0;

  final StreamController<Position> controller =
      StreamController<Position>.broadcast();

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkPermission() async => currentPermission;

  @override
  Future<LocationPermission> requestPermission() async {
    requestCalls++;
    currentPermission = requestedPermission;
    return currentPermission;
  }

  @override
  Stream<Position> positionStream(LocationSettings settings) =>
      controller.stream;
}

Position _pos({
  required double lat,
  required double lng,
  required int epochMs,
  double speed = 1.0,
  double heading = 0.0,
  double accuracy = 5.0,
}) {
  return Position(
    longitude: lng,
    latitude: lat,
    timestamp: DateTime.fromMillisecondsSinceEpoch(epochMs),
    accuracy: accuracy,
    altitude: 2240.0,
    altitudeAccuracy: 3.0,
    heading: heading,
    headingAccuracy: 5.0,
    speed: speed,
    speedAccuracy: 0.2,
  );
}

void main() {
  group('GeolocatorGnssAdapter', () {
    test('Handles disabled service and permission states cleanly', () async {
      final repo = InMemoryLocalStore();
      final recorder = GnssTraceRecorder(repository: repo);
      final gateway = _FakeGeolocatorGateway()..serviceEnabled = false;
      final adapter = GeolocatorGnssAdapter(
        recorder: recorder,
        gateway: gateway,
      );
      addTearDown(() async {
        await adapter.dispose();
        await gateway.controller.close();
      });

      expect(
        await adapter.startTracking(
          traceId: 'TR-DISABLED',
          profile: MobilityProfile.manualWheelchair,
        ),
        GnssReadinessStatus.serviceDisabled,
      );
      expect(adapter.isTracking, isFalse);

      // Permission denied -> requested -> granted
      gateway
        ..serviceEnabled = true
        ..currentPermission = LocationPermission.denied
        ..requestedPermission = LocationPermission.whileInUse;
      expect(await adapter.ensureReady(), GnssReadinessStatus.ready);
      expect(gateway.requestCalls, 1);

      // Denied forever
      gateway.currentPermission = LocationPermission.deniedForever;
      expect(
        await adapter.ensureReady(),
        GnssReadinessStatus.permissionDeniedForever,
      );
    });

    test('Streams normalized GNSS fixes, filters noise, and persists trace',
        () async {
      final repo = InMemoryLocalStore();
      final recorder = GnssTraceRecorder(repository: repo);
      final gateway = _FakeGeolocatorGateway();
      final adapter = GeolocatorGnssAdapter(
        recorder: recorder,
        gateway: gateway,
      );
      addTearDown(() async {
        await adapter.dispose();
        await gateway.controller.close();
      });

      final status = await adapter.startTracking(
        traceId: 'TR-ADAPTER-01',
        profile: MobilityProfile.electricWheelchair,
      );
      expect(status, GnssReadinessStatus.ready);
      expect(adapter.isTracking, isTrue);

      // 1. Valid moving point (negative heading wrapped to 315.0)
      gateway.controller.add(
        _pos(lat: 19.4300, lng: -99.1400, epochMs: 1000, speed: 1.2, heading: -45),
      );
      // 2. Poor accuracy fix (> 25m) -> filtered out
      gateway.controller.add(
        _pos(lat: 19.4305, lng: -99.1400, epochMs: 2000, accuracy: 60.0),
      );
      // 3. Sudden stop with chipset sentinel negative speed (-1.0 -> clamped 0.0)
      gateway.controller.add(
        _pos(lat: 19.4301, lng: -99.1400, epochMs: 3000, speed: -1.0, heading: 0),
      );
      gateway.controller.add(
        _pos(lat: 19.43015, lng: -99.1400, epochMs: 13000, speed: 0.0, heading: 0),
      );

      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(adapter.acceptedSamplesCount, 3);
      expect(adapter.filteredSamplesCount, 1);

      final savedTrace = await adapter.stopAndPersist();
      expect(savedTrace, isNotNull);
      expect(adapter.isTracking, isFalse);
      expect(savedTrace!.points.first.headingDegrees, 315.0);
      expect(savedTrace.points[1].speedMetersPerSecond, 0.0);
      expect(
        savedTrace.anomalies.map((a) => a.type),
        contains(TelemetryAnomalyType.suddenStop),
      );
      expect((await repo.listGnssTraces(onlyUnsynced: true)).length, 1);
    });
  });
}
