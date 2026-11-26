/// Module: telemetry/gnss_trace_recorder.dart
/// Responsibility: Stateful offline GNSS session recorder that filters noisy
///   fixes, detects movement anomalies on completion, and persists traces to
///   [LocalDatabaseRepository].
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Records GNSS telemetry locally without network access on
///     low- and mid-range Android devices.
/// Verification: Covered by `test/backend/telemetry_and_media_test.dart`.
library;

import '../core/app_config.dart';
import '../core/mobility_profile.dart';
import '../models/telemetry_models.dart';
import '../storage/local_store.dart';
import 'movement_anomaly_detector.dart';

/// Offline GNSS trace collector and noise filter.
class GnssTraceRecorder {
  final LocalDatabaseRepository _repository;
  final MovementAnomalyDetector _anomalyDetector;

  /// Fixes with horizontal accuracy worse than this radius (meters) are
  /// discarded to avoid spurious barrier triggers in urban canyons.
  final double maxAccuracyMeters;

  /// Minimum spatial displacement (meters) required to record a new sample,
  /// unless ground speed changed significantly (to capture sudden stops).
  final double minDisplacementMeters;

  String? _activeTraceId;
  MobilityProfile? _activeProfile;
  final List<GnssPoint> _buffer = [];

  GnssTraceRecorder({
    required this._repository,
    this._anomalyDetector = const MovementAnomalyDetector(),
    this.maxAccuracyMeters = 25.0,
    this.minDisplacementMeters = 1.5,
  });

  /// Whether a recording session is currently active.
  bool get hasActiveSession => _activeTraceId != null;

  /// Number of accepted GNSS points buffered in the active session.
  int get currentPointCount => _buffer.length;

  /// Starts a new offline GNSS trace session.
  void startSession({
    required String traceId,
    required MobilityProfile profile,
  }) {
    if (traceId.trim().isEmpty) {
      throw const InvalidContractException(
        'Trace ID must not be empty.',
        validationErrors: ['EMPTY_TRACE_ID'],
      );
    }
    _activeTraceId = traceId;
    _activeProfile = profile;
    _buffer.clear();
  }

  /// Evaluates [point] against accuracy and jitter filters; appends it to the
  /// active session and returns `true` if accepted.
  bool recordPoint(GnssPoint point) {
    if (!hasActiveSession) {
      throw const BackendException(
        'Cannot record GNSS point without an active session.',
      );
    }
    if (!point.coordinate.isValid) {
      return false;
    }
    final accuracy = point.coordinate.accuracyMeters;
    if (accuracy != null && accuracy > maxAccuracyMeters) {
      return false;
    }

    if (_buffer.isNotEmpty) {
      final last = _buffer.last;
      final displacement =
          last.coordinate.distanceToMeters(point.coordinate);
      final speedDelta =
          (point.speedMetersPerSecond - last.speedMetersPerSecond).abs();

      // Allow stationary samples when speed changed sharply so sudden stops are
      // never filtered out by the displacement threshold.
      if (displacement < minDisplacementMeters && speedDelta < 0.35) {
        return false;
      }
    }

    _buffer.add(point);
    return true;
  }

  /// Finalizes the active session, detects movement anomalies, persists the
  /// [GnssTrace] to offline storage, and returns the saved trace.
  Future<GnssTrace> finishSession() async {
    if (!hasActiveSession || _activeProfile == null) {
      throw const BackendException('No active GNSS recording session.');
    }

    final points = List<GnssPoint>.unmodifiable(_buffer);
    final anomalies = _anomalyDetector.analyze(points);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final startedAt = points.isNotEmpty ? points.first.timestampEpochMs : nowMs;
    final endedAt = points.isNotEmpty ? points.last.timestampEpochMs : nowMs;

    final trace = GnssTrace(
      traceId: _activeTraceId!,
      profile: _activeProfile!,
      points: points,
      anomalies: anomalies,
      startedAtEpochMs: startedAt,
      endedAtEpochMs: endedAt,
      synced: false,
    );

    await _repository.saveGnssTrace(trace);

    _activeTraceId = null;
    _activeProfile = null;
    _buffer.clear();
    return trace;
  }

  /// Discards the active session without persisting.
  void cancelSession() {
    _activeTraceId = null;
    _activeProfile = null;
    _buffer.clear();
  }
}
