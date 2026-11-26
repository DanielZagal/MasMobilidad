/// Module: telemetry/movement_anomaly_detector.dart
/// Responsibility: Pure-Dart heuristic detector for pedestrian movement
///   anomalies (sudden stops and unexpected U-turns) from offline GNSS traces.
/// +Movilidad Spec Alignment:
///   - Section 6: Supplies structured anomaly signals ("sudden stops, or
///     unexpected U-turns/returns") alongside GNSS traces to Gemini 2.5 Flash.
/// Verification: Covered by `test/backend/telemetry_and_media_test.dart`.
library;

import '../models/telemetry_models.dart';
import '../pictograms/pictogram_catalog.dart';

/// Analyzes an ordered sequence of [GnssPoint] samples for mobility barriers.
class MovementAnomalyDetector {
  /// Minimum prior speed (m/s) to qualify as actively moving before a stop.
  final double movingSpeedThresholdMps;

  /// Maximum speed (m/s) considered stationary.
  final double stoppedSpeedThresholdMps;

  /// Minimum consecutive stationary duration (ms) to flag a sudden stop.
  final int minStopDurationMs;

  /// Minimum heading reversal (degrees, up to 180) treated as a U-turn.
  final double minUTurnAngleDegrees;

  /// Maximum elapsed window (ms) over which a heading reversal counts as a U-turn.
  final int maxUTurnWindowMs;

  /// Maximum spatial distance (m) between heading comparison points for U-turn.
  final double maxUTurnDistanceMeters;

  const MovementAnomalyDetector({
    this.movingSpeedThresholdMps = 0.7,
    this.stoppedSpeedThresholdMps = 0.15,
    this.minStopDurationMs = 8000,
    this.minUTurnAngleDegrees = 150.0,
    this.maxUTurnWindowMs = 30000,
    this.maxUTurnDistanceMeters = 40.0,
  });

  /// Scans [points] in chronological order and returns detected anomalies.
  List<TelemetryAnomaly> analyze(List<GnssPoint> points) {
    if (points.length < 2) {
      return const [];
    }

    final sorted = List<GnssPoint>.from(points)
      ..sort((a, b) => a.timestampEpochMs.compareTo(b.timestampEpochMs));

    final anomalies = <TelemetryAnomaly>[];
    _detectSuddenStops(sorted, anomalies);
    _detectUnexpectedUTurns(sorted, anomalies);

    anomalies.sort((a, b) => a.timestampEpochMs.compareTo(b.timestampEpochMs));
    return List.unmodifiable(anomalies);
  }

  void _detectSuddenStops(
    List<GnssPoint> sorted,
    List<TelemetryAnomaly> out,
  ) {
    var wasMoving = false;
    GnssPoint? stopStart;

    for (final point in sorted) {
      if (point.speedMetersPerSecond >= movingSpeedThresholdMps) {
        if (stopStart != null) {
          final durationMs =
              point.timestampEpochMs - stopStart.timestampEpochMs;
          if (durationMs >= minStopDurationMs) {
            out.add(
              TelemetryAnomaly(
                type: TelemetryAnomalyType.suddenStop,
                coordinate: stopStart.coordinate,
                timestampEpochMs: stopStart.timestampEpochMs,
                magnitude: durationMs / 1000.0,
                recommendedIconCode: PictogramCatalog.iconObstaculoTemporal,
              ),
            );
          }
          stopStart = null;
        }
        wasMoving = true;
      } else if (wasMoving &&
          point.speedMetersPerSecond <= stoppedSpeedThresholdMps) {
        stopStart ??= point;
      }
    }

    // Handle a trace that ends while still stopped.
    if (wasMoving && stopStart != null) {
      final last = sorted.last;
      final durationMs = last.timestampEpochMs - stopStart.timestampEpochMs;
      if (durationMs >= minStopDurationMs) {
        out.add(
          TelemetryAnomaly(
            type: TelemetryAnomalyType.suddenStop,
            coordinate: stopStart.coordinate,
            timestampEpochMs: stopStart.timestampEpochMs,
            magnitude: durationMs / 1000.0,
            recommendedIconCode: PictogramCatalog.iconObstaculoTemporal,
          ),
        );
      }
    }
  }

  void _detectUnexpectedUTurns(
    List<GnssPoint> sorted,
    List<TelemetryAnomaly> out,
  ) {
    int? lastUTurnTimestampMs;

    for (var i = 1; i < sorted.length; i++) {
      final current = sorted[i];
      if (current.speedMetersPerSecond < 0.4) {
        continue;
      }

      // Skip emitting repeated U-turn alerts within a 15-second cooldown.
      if (lastUTurnTimestampMs != null &&
          current.timestampEpochMs - lastUTurnTimestampMs < 15000) {
        continue;
      }

      // Look back within the configured time and distance window for an
      // earlier moving point heading in the opposite direction.
      for (var j = i - 1; j >= 0; j--) {
        final previous = sorted[j];
        final dt = current.timestampEpochMs - previous.timestampEpochMs;
        if (dt > maxUTurnWindowMs) {
          break;
        }
        if (previous.speedMetersPerSecond < 0.4) {
          continue;
        }

        final dist = previous.coordinate.distanceToMeters(current.coordinate);
        if (dist > maxUTurnDistanceMeters) {
          continue;
        }

        final angleDiff = _smallestHeadingDifference(
          previous.headingDegrees,
          current.headingDegrees,
        );
        if (angleDiff >= minUTurnAngleDegrees) {
          out.add(
            TelemetryAnomaly(
              type: TelemetryAnomalyType.unexpectedUTurn,
              coordinate: current.coordinate,
              timestampEpochMs: current.timestampEpochMs,
              magnitude: angleDiff,
              recommendedIconCode: PictogramCatalog.iconDetenerseRegresar,
            ),
          );
          lastUTurnTimestampMs = current.timestampEpochMs;
          break;
        }
      }
    }
  }

  static double _smallestHeadingDifference(double h1, double h2) {
    final raw = ((h2 - h1 + 540.0) % 360.0) - 180.0;
    return raw.abs();
  }
}
