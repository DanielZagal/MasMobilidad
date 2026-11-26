/// Module: platform/offline/telemetry/geolocator_gnss_adapter.dart
/// Responsibility: Bridges device GNSS hardware (`geolocator`) into the pure-Dart
///   [GnssTraceRecorder], handling permissions, service availability, and
///   sensor value normalization offline.
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Offline recording of GPS/GNSS traces and movement
///     telemetry on low- and mid-range Android devices.
/// Verification: Covered by `test/platform/offline/geolocator_gnss_adapter_test.dart`.
library;

import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:mas_mobilidad/backend/backend.dart';

/// Device GNSS permission and hardware readiness outcome.
enum GnssReadinessStatus {
  ready,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
}

/// Abstract gateway wrapping `Geolocator` static plugin calls for clean testing.
abstract interface class GeolocatorGateway {
  Future<bool> isLocationServiceEnabled();
  Future<LocationPermission> checkPermission();
  Future<LocationPermission> requestPermission();
  Stream<Position> positionStream(LocationSettings settings);
}

/// Default production [GeolocatorGateway] delegating to `package:geolocator`.
class PluginGeolocatorGateway implements GeolocatorGateway {
  const PluginGeolocatorGateway();

  @override
  Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  @override
  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();

  @override
  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();

  @override
  Stream<Position> positionStream(LocationSettings settings) =>
      Geolocator.getPositionStream(locationSettings: settings);
}

/// Streams live Android GNSS fixes into [GnssTraceRecorder].
class GeolocatorGnssAdapter {
  final GnssTraceRecorder _recorder;
  final GeolocatorGateway _gateway;
  final LocationSettings _locationSettings;
  final void Function(String message)? _onLog;

  StreamSubscription<Position>? _subscription;
  int _acceptedSamplesCount = 0;
  int _filteredSamplesCount = 0;

  GeolocatorGnssAdapter({
    required this._recorder,
    this._gateway = const PluginGeolocatorGateway(),
    this._locationSettings = const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 2,
    ),
    this._onLog,
  });

  /// Whether GNSS sampling is currently active.
  bool get isTracking => _subscription != null && _recorder.hasActiveSession;

  /// Number of GNSS fixes accepted by [GnssTraceRecorder] in the current/last
  /// session.
  int get acceptedSamplesCount => _acceptedSamplesCount;

  /// Number of noisy/jitter fixes discarded in the current/last session.
  int get filteredSamplesCount => _filteredSamplesCount;

  /// Verifies location hardware is enabled and requests runtime permission
  /// if needed.
  Future<GnssReadinessStatus> ensureReady() async {
    final enabled = await _gateway.isLocationServiceEnabled();
    if (!enabled) {
      return GnssReadinessStatus.serviceDisabled;
    }

    var permission = await _gateway.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await _gateway.requestPermission();
    }

    return switch (permission) {
      LocationPermission.always ||
      LocationPermission.whileInUse =>
        GnssReadinessStatus.ready,
      LocationPermission.deniedForever =>
        GnssReadinessStatus.permissionDeniedForever,
      LocationPermission.denied ||
      LocationPermission.unableToDetermine =>
        GnssReadinessStatus.permissionDenied,
    };
  }

  /// Starts streaming GNSS positions into [GnssTraceRecorder] when hardware and
  /// permissions are ready.
  Future<GnssReadinessStatus> startTracking({
    required String traceId,
    required MobilityProfile profile,
  }) async {
    final readiness = await ensureReady();
    if (readiness != GnssReadinessStatus.ready) {
      return readiness;
    }

    await _subscription?.cancel();
    _acceptedSamplesCount = 0;
    _filteredSamplesCount = 0;
    _recorder.startSession(traceId: traceId, profile: profile);

    _subscription = _gateway.positionStream(_locationSettings).listen(
      (position) {
        final accepted = _recorder.recordPoint(_toGnssPoint(position));
        if (accepted) {
          _acceptedSamplesCount++;
        } else {
          _filteredSamplesCount++;
        }
      },
      onError: (Object error) {
        _onLog?.call('GNSS stream error: $error');
      },
    );

    return GnssReadinessStatus.ready;
  }

  /// Stops GNSS streaming, runs anomaly detection, persists the [GnssTrace] to
  /// local storage, and returns it (or `null` if not currently tracking).
  Future<GnssTrace?> stopAndPersist() async {
    if (!isTracking) {
      await _subscription?.cancel();
      _subscription = null;
      return null;
    }

    await _subscription?.cancel();
    _subscription = null;
    return _recorder.finishSession();
  }

  /// Converts a `geolocator` [Position] into a sanitized [GnssPoint].
  static GnssPoint _toGnssPoint(Position position) {
    // Some Android GNSS chipsets report `-1.0` or `NaN` when speed is unknown.
    final safeSpeed = position.speed.isFinite && position.speed >= 0.0
        ? position.speed
        : 0.0;

    final safeHeading = position.heading.isFinite
        ? ((position.heading % 360.0) + 360.0) % 360.0
        : 0.0;

    return GnssPoint(
      coordinate: GeoCoordinate(
        latitude: position.latitude,
        longitude: position.longitude,
        altitudeMeters: position.altitude.isFinite ? position.altitude : null,
        accuracyMeters: position.accuracy.isFinite ? position.accuracy : null,
      ),
      timestampEpochMs: position.timestamp.millisecondsSinceEpoch,
      speedMetersPerSecond: safeSpeed,
      headingDegrees: safeHeading,
    );
  }

  /// Cancels any active stream subscription and discards unsaved buffers.
  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
    if (_recorder.hasActiveSession) {
      _recorder.cancelSession();
    }
  }
}
