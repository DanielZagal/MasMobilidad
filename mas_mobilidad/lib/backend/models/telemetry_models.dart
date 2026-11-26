/// Module: models/telemetry_models.dart
/// Responsibility: Offline GNSS trace, movement sample, and detected mobility
///   anomaly models stored locally and forwarded to Gemini 2.5 Flash on sync.
/// +Movilidad Spec Alignment:
///   - Section 2 & 6: Captures coordinates, speed, sudden stops, and unexpected
///     U-turns/returns without needing continuous network coverage.
/// Verification: Covered by `test/backend/telemetry_and_media_test.dart`.
library;

import '../core/app_config.dart';
import '../core/mobility_profile.dart';
import 'geo_coordinate.dart';

/// Single timestamped GNSS telemetry reading.
class GnssPoint {
  /// Measured WGS-84 position.
  final GeoCoordinate coordinate;

  /// Unix epoch timestamp in milliseconds.
  final int timestampEpochMs;

  /// Ground speed in meters per second (`>= 0`).
  final double speedMetersPerSecond;

  /// Compass heading in degrees `[0, 360)`.
  final double headingDegrees;

  const GnssPoint({
    required this.coordinate,
    required this.timestampEpochMs,
    required this.speedMetersPerSecond,
    required this.headingDegrees,
  });

  Map<String, Object?> toJson() => {
        'coord': coordinate.toJson(),
        'ts': timestampEpochMs,
        'speed': speedMetersPerSecond,
        'heading': headingDegrees,
      };

  factory GnssPoint.fromJson(Map<String, dynamic> json) {
    final coordRaw = json['coord'];
    final ts = json['ts'];
    final speed = json['speed'];
    final heading = json['heading'];
    if (coordRaw is! Map || ts is! int || speed is! num || heading is! num) {
      throw InvalidContractException(
        'Malformed GnssPoint JSON',
        validationErrors: const ['MALFORMED_GNSS_POINT'],
      );
    }
    return GnssPoint(
      coordinate: GeoCoordinate.fromJson(Map<String, dynamic>.from(coordRaw)),
      timestampEpochMs: ts,
      speedMetersPerSecond: speed.toDouble(),
      headingDegrees: heading.toDouble(),
    );
  }
}

/// Movement irregularity automatically inferred from GNSS traces.
enum TelemetryAnomalyType {
  suddenStop('SUDDEN_STOP'),
  unexpectedUTurn('UNEXPECTED_U_TURN'),
  prolongedDetour('PROLONGED_DETOUR');

  final String wireCode;
  const TelemetryAnomalyType(this.wireCode);

  static TelemetryAnomalyType fromWireCode(String code) {
    for (final value in TelemetryAnomalyType.values) {
      if (value.wireCode == code) {
        return value;
      }
    }
    throw InvalidContractException(
      'Unknown TelemetryAnomalyType: "$code"',
      validationErrors: ['INVALID_ANOMALY_TYPE:$code'],
    );
  }
}

/// Anomaly detected along a pedestrian trace indicating a possible barrier.
class TelemetryAnomaly {
  /// Classification of the movement anomaly.
  final TelemetryAnomalyType type;

  /// Location where the anomaly occurred.
  final GeoCoordinate coordinate;

  /// Epoch timestamp in milliseconds when the anomaly was detected.
  final int timestampEpochMs;

  /// Numeric magnitude (e.g., stopped duration in seconds or turn angle deg).
  final double magnitude;

  /// Suggested standardized pictogram code for downstream categorization.
  final String recommendedIconCode;

  const TelemetryAnomaly({
    required this.type,
    required this.coordinate,
    required this.timestampEpochMs,
    required this.magnitude,
    required this.recommendedIconCode,
  });

  Map<String, Object?> toJson() => {
        'type': type.wireCode,
        'coord': coordinate.toJson(),
        'ts': timestampEpochMs,
        'magnitude': magnitude,
        'icon': recommendedIconCode,
      };

  factory TelemetryAnomaly.fromJson(Map<String, dynamic> json) {
    final typeRaw = json['type'];
    final coordRaw = json['coord'];
    final ts = json['ts'];
    final mag = json['magnitude'];
    final icon = json['icon'];
    if (typeRaw is! String ||
        coordRaw is! Map ||
        ts is! int ||
        mag is! num ||
        icon is! String) {
      throw InvalidContractException(
        'Malformed TelemetryAnomaly JSON',
        validationErrors: const ['MALFORMED_TELEMETRY_ANOMALY'],
      );
    }
    return TelemetryAnomaly(
      type: TelemetryAnomalyType.fromWireCode(typeRaw),
      coordinate: GeoCoordinate.fromJson(Map<String, dynamic>.from(coordRaw)),
      timestampEpochMs: ts,
      magnitude: mag.toDouble(),
      recommendedIconCode: icon,
    );
  }
}

/// Complete offline pedestrian GNSS session queued for asynchronous sync.
class GnssTrace {
  final String traceId;
  final MobilityProfile profile;
  final List<GnssPoint> points;
  final List<TelemetryAnomaly> anomalies;
  final int startedAtEpochMs;
  final int endedAtEpochMs;
  final bool synced;

  const GnssTrace({
    required this.traceId,
    required this.profile,
    required this.points,
    required this.anomalies,
    required this.startedAtEpochMs,
    required this.endedAtEpochMs,
    this.synced = false,
  });

  GnssTrace copyWith({bool? synced}) => GnssTrace(
        traceId: traceId,
        profile: profile,
        points: points,
        anomalies: anomalies,
        startedAtEpochMs: startedAtEpochMs,
        endedAtEpochMs: endedAtEpochMs,
        synced: synced ?? this.synced,
      );

  Map<String, Object?> toJson() => {
        'trace_id': traceId,
        'perfil_motriz': profile.wireCode,
        'points': points.map((p) => p.toJson()).toList(growable: false),
        'anomalies': anomalies.map((a) => a.toJson()).toList(growable: false),
        'started_at': startedAtEpochMs,
        'ended_at': endedAtEpochMs,
        'synced': synced,
      };

  factory GnssTrace.fromJson(Map<String, dynamic> json) {
    final traceId = json['trace_id'];
    final profileRaw = json['perfil_motriz'];
    final pointsRaw = json['points'];
    final anomaliesRaw = json['anomalies'];
    final startedAt = json['started_at'];
    final endedAt = json['ended_at'];
    final synced = json['synced'];

    if (traceId is! String ||
        profileRaw is! String ||
        pointsRaw is! List ||
        anomaliesRaw is! List ||
        startedAt is! int ||
        endedAt is! int) {
      throw InvalidContractException(
        'Malformed GnssTrace JSON',
        validationErrors: const ['MALFORMED_GNSS_TRACE'],
      );
    }

    return GnssTrace(
      traceId: traceId,
      profile: MobilityProfile.fromWireCode(profileRaw),
      points: pointsRaw
          .map((p) => GnssPoint.fromJson(Map<String, dynamic>.from(p as Map)))
          .toList(growable: false),
      anomalies: anomaliesRaw
          .map(
            (a) => TelemetryAnomaly.fromJson(
              Map<String, dynamic>.from(a as Map),
            ),
          )
          .toList(growable: false),
      startedAtEpochMs: startedAt,
      endedAtEpochMs: endedAt,
      synced: synced is bool ? synced : false,
    );
  }
}
