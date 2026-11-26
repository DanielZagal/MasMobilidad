/// Module: models/geo_coordinate.dart
/// Responsibility: Geographic coordinate value object with compact `[lat, lng]`
///   JSON serialization, bounds validation, Haversine distance, and bearing.
/// +Movilidad Spec Alignment:
///   - Section 6: Matches `"coordenada": [19.4338, -99.1412]` compact array.
/// Verification: Covered by `test/backend/models_and_payload_validator_test.dart`.
library;

import 'dart:math' as math;

import '../core/app_config.dart';

/// WGS-84 geographic coordinate used across GNSS telemetry and route alerts.
class GeoCoordinate {
  static const double _earthRadiusMeters = 6371000.0;

  /// Latitude in decimal degrees (`[-90.0, 90.0]`).
  final double latitude;

  /// Longitude in decimal degrees (`[-180.0, 180.0]`).
  final double longitude;

  /// Optional elevation in meters above sea level.
  final double? altitudeMeters;

  /// Optional horizontal GNSS accuracy radius in meters.
  final double? accuracyMeters;

  const GeoCoordinate({
    required this.latitude,
    required this.longitude,
    this.altitudeMeters,
    this.accuracyMeters,
  });

  /// Returns `true` when coordinates are finite and within WGS-84 bounds.
  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90.0 &&
      latitude <= 90.0 &&
      longitude >= -180.0 &&
      longitude <= 180.0;

  /// Serializes to the compact 2-element JSON array `[lat, lng]` required by
  /// `< 15 KB` P2P and Gemini exchange payloads.
  List<double> toCompactList() => [latitude, longitude];

  /// Deserializes a compact `[lat, lng]` JSON array.
  factory GeoCoordinate.fromCompactList(List<dynamic> raw) {
    if (raw.length < 2 || raw[0] is! num || raw[1] is! num) {
      throw InvalidContractException(
        'Invalid compact coordinate array: $raw',
        validationErrors: const ['INVALID_COORDINATE_ARRAY'],
      );
    }
    return GeoCoordinate(
      latitude: (raw[0] as num).toDouble(),
      longitude: (raw[1] as num).toDouble(),
    );
  }

  /// Full JSON representation preserving optional altitude and accuracy.
  Map<String, Object?> toJson() => {
        'lat': latitude,
        'lng': longitude,
        if (altitudeMeters != null) 'alt': altitudeMeters,
        if (accuracyMeters != null) 'acc': accuracyMeters,
      };

  /// Deserializes from full JSON map or throws [InvalidContractException].
  factory GeoCoordinate.fromJson(Map<String, dynamic> json) {
    final lat = json['lat'];
    final lng = json['lng'];
    if (lat is! num || lng is! num) {
      throw InvalidContractException(
        'Coordinate JSON must contain numeric "lat" and "lng"',
        validationErrors: const ['INVALID_COORDINATE_JSON'],
      );
    }
    return GeoCoordinate(
      latitude: lat.toDouble(),
      longitude: lng.toDouble(),
      altitudeMeters: (json['alt'] as num?)?.toDouble(),
      accuracyMeters: (json['acc'] as num?)?.toDouble(),
    );
  }

  /// Computes great-circle distance to [other] in meters using the Haversine
  /// formula.
  double distanceToMeters(GeoCoordinate other) {
    final lat1 = _degToRad(latitude);
    final lat2 = _degToRad(other.latitude);
    final dLat = _degToRad(other.latitude - latitude);
    final dLon = _degToRad(other.longitude - longitude);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return _earthRadiusMeters * c;
  }

  /// Computes initial forward azimuth (bearing) to [other] in `[0, 360)`.
  double bearingToDegrees(GeoCoordinate other) {
    final lat1 = _degToRad(latitude);
    final lat2 = _degToRad(other.latitude);
    final dLon = _degToRad(other.longitude - longitude);

    final y = math.sin(dLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    final theta = math.atan2(y, x);
    return (_radToDeg(theta) + 360.0) % 360.0;
  }

  static double _degToRad(double degrees) => degrees * (math.pi / 180.0);
  static double _radToDeg(double radians) => radians * (180.0 / math.pi);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GeoCoordinate &&
          latitude == other.latitude &&
          longitude == other.longitude &&
          altitudeMeters == other.altitudeMeters &&
          accuracyMeters == other.accuracyMeters;

  @override
  int get hashCode =>
      Object.hash(latitude, longitude, altitudeMeters, accuracyMeters);

  @override
  String toString() => 'GeoCoordinate($latitude, $longitude)';
}
