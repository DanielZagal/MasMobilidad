/// Module: models/route_accessibility_payload.dart
/// Responsibility: Strict Dart representation of the +Movilidad `< 15 KB`
///   route accessibility exchange JSON contract produced by Gemini 2.5 Flash
///   and exchanged over Nearby Connections P2P.
/// +Movilidad Spec Alignment:
///   - Section 6: Preserves the exact wire keys (`ruta_id`,
///     `categoria_accesibilidad`, `icono_estado_ruta`, `puntaje_confianza`,
///     `perfil_motriz`, `pictogramas_atributos_ruta`, `alertas_tramo`, and
///     nested alert fields).
/// Verification: Covered by `test/backend/models_and_payload_validator_test.dart`.
library;

import 'dart:convert';

import '../core/app_config.dart';
import '../core/mobility_profile.dart';
import '../core/route_category.dart';
import 'geo_coordinate.dart';

/// A localized architectural barrier alert along a pedestrian route segment.
class SegmentAlert {
  /// Exact geographic position `[lat, lng]` of the barrier or narrowing.
  final GeoCoordinate coordinate;

  /// Standardized barrier pictogram code (`icono_barrera`).
  final String barrierIconCode;

  /// Standardized severity pictogram code (`icono_severidad`).
  final String severityIconCode;

  /// Distance in meters from the start of the route or reference checkpoint.
  final double distanceMeters;

  /// Remaining clear passage width in meters (`ancho_libre_metros`).
  final double clearanceWidthMeters;

  /// Recommended directional/safety maneuver pictogram (`icono_maniobra`).
  final String maneuverIconCode;

  const SegmentAlert({
    required this.coordinate,
    required this.barrierIconCode,
    required this.severityIconCode,
    required this.distanceMeters,
    required this.clearanceWidthMeters,
    required this.maneuverIconCode,
  });

  /// Serializes to the exact Section 6 wire schema.
  Map<String, Object?> toJson() => {
        'coordenada': coordinate.toCompactList(),
        'icono_barrera': barrierIconCode,
        'icono_severidad': severityIconCode,
        'distancia_metros': _roundNumberIfIntegral(distanceMeters),
        'ancho_libre_metros': clearanceWidthMeters,
        'icono_maniobra': maneuverIconCode,
      };

  /// Deserializes a [SegmentAlert] from a Section 6 JSON object.
  factory SegmentAlert.fromJson(Map<String, dynamic> json) {
    final rawCoord = json['coordenada'];
    final barrier = json['icono_barrera'];
    final severity = json['icono_severidad'];
    final distance = json['distancia_metros'];
    final clearance = json['ancho_libre_metros'];
    final maneuver = json['icono_maniobra'];

    if (rawCoord is! List ||
        barrier is! String ||
        severity is! String ||
        distance is! num ||
        clearance is! num ||
        maneuver is! String) {
      throw InvalidContractException(
        'Malformed SegmentAlert JSON object',
        validationErrors: const ['MALFORMED_SEGMENT_ALERT'],
      );
    }

    return SegmentAlert(
      coordinate: GeoCoordinate.fromCompactList(rawCoord),
      barrierIconCode: barrier,
      severityIconCode: severity,
      distanceMeters: distance.toDouble(),
      clearanceWidthMeters: clearance.toDouble(),
      maneuverIconCode: maneuver,
    );
  }

  static num _roundNumberIfIntegral(double value) =>
      value == value.roundToDouble() ? value.toInt() : value;
}

/// Compact `< 15 KB` route accessibility state exchanged between cloud sync,
/// local storage, and P2P peers.
class RouteAccessibilityPayload {
  /// Stable route identifier (`ruta_id`), e.g. `RUTA-CENTRO-042`.
  final String routeId;

  /// Overall accessibility classification (`categoria_accesibilidad`).
  final RouteCategory category;

  /// Primary status icon code (`icono_estado_ruta`).
  final String routeStatusIconCode;

  /// Confidence score in `[0.0, 1.0]` (`puntaje_confianza`).
  final double confidenceScore;

  /// Target mobility profile (`perfil_motriz`).
  final MobilityProfile mobilityProfile;

  /// Standardized route attribute pictograms (`pictogramas_atributos_ruta`).
  final List<String> routeAttributeIconCodes;

  /// Ordered alerts along the route (`alertas_tramo`).
  final List<SegmentAlert> segmentAlerts;

  const RouteAccessibilityPayload({
    required this.routeId,
    required this.category,
    required this.routeStatusIconCode,
    required this.confidenceScore,
    required this.mobilityProfile,
    required this.routeAttributeIconCodes,
    required this.segmentAlerts,
  });

  /// Returns a modified copy of this payload.
  RouteAccessibilityPayload copyWith({
    String? routeId,
    RouteCategory? category,
    String? routeStatusIconCode,
    double? confidenceScore,
    MobilityProfile? mobilityProfile,
    List<String>? routeAttributeIconCodes,
    List<SegmentAlert>? segmentAlerts,
  }) {
    return RouteAccessibilityPayload(
      routeId: routeId ?? this.routeId,
      category: category ?? this.category,
      routeStatusIconCode: routeStatusIconCode ?? this.routeStatusIconCode,
      confidenceScore: confidenceScore ?? this.confidenceScore,
      mobilityProfile: mobilityProfile ?? this.mobilityProfile,
      routeAttributeIconCodes:
          routeAttributeIconCodes ?? this.routeAttributeIconCodes,
      segmentAlerts: segmentAlerts ?? this.segmentAlerts,
    );
  }

  /// Serializes to the exact Section 6 wire schema.
  Map<String, Object?> toJson() => {
        'ruta_id': routeId,
        'categoria_accesibilidad': category.wireCode,
        'icono_estado_ruta': routeStatusIconCode,
        'puntaje_confianza': double.parse(confidenceScore.toStringAsFixed(2)),
        'perfil_motriz': mobilityProfile.wireCode,
        'pictogramas_atributos_ruta': routeAttributeIconCodes,
        'alertas_tramo':
            segmentAlerts.map((alert) => alert.toJson()).toList(growable: false),
      };

  /// Deserializes from a Section 6 JSON object.
  factory RouteAccessibilityPayload.fromJson(Map<String, dynamic> json) {
    final rutaId = json['ruta_id'];
    final categoriaRaw = json['categoria_accesibilidad'];
    final iconoEstado = json['icono_estado_ruta'];
    final puntaje = json['puntaje_confianza'];
    final perfilRaw = json['perfil_motriz'];
    final attrsRaw = json['pictogramas_atributos_ruta'];
    final alertsRaw = json['alertas_tramo'];

    if (rutaId is! String ||
        categoriaRaw is! String ||
        iconoEstado is! String ||
        puntaje is! num ||
        perfilRaw is! String ||
        attrsRaw is! List ||
        alertsRaw is! List) {
      throw InvalidContractException(
        'Malformed RouteAccessibilityPayload JSON object',
        validationErrors: const ['MALFORMED_ROUTE_PAYLOAD'],
      );
    }

    final attributes = <String>[];
    for (final item in attrsRaw) {
      if (item is! String) {
        throw InvalidContractException(
          'Route attribute pictogram must be a String',
          validationErrors: const ['INVALID_ATTRIBUTE_PICTOGRAM'],
        );
      }
      attributes.add(item);
    }

    final alerts = <SegmentAlert>[];
    for (final item in alertsRaw) {
      if (item is! Map<String, dynamic>) {
        if (item is Map) {
          alerts.add(SegmentAlert.fromJson(Map<String, dynamic>.from(item)));
        } else {
          throw InvalidContractException(
            'Each item in alertas_tramo must be a JSON object',
            validationErrors: const ['INVALID_SEGMENT_ALERT_ELEMENT'],
          );
        }
      } else {
        alerts.add(SegmentAlert.fromJson(item));
      }
    }

    return RouteAccessibilityPayload(
      routeId: rutaId,
      category: RouteCategory.fromWireCode(categoriaRaw),
      routeStatusIconCode: iconoEstado,
      confidenceScore: puntaje.toDouble(),
      mobilityProfile: MobilityProfile.fromWireCode(perfilRaw),
      routeAttributeIconCodes: List.unmodifiable(attributes),
      segmentAlerts: List.unmodifiable(alerts),
    );
  }

  /// Parses a compact UTF-8 JSON string into a [RouteAccessibilityPayload].
  factory RouteAccessibilityPayload.fromJsonString(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map) {
        throw InvalidContractException(
          'Payload JSON root must be an object',
          validationErrors: const ['NON_OBJECT_JSON_ROOT'],
        );
      }
      return RouteAccessibilityPayload.fromJson(
        Map<String, dynamic>.from(decoded),
      );
    } on FormatException catch (e) {
      throw InvalidContractException(
        'Invalid JSON syntax: ${e.message}',
        validationErrors: const ['INVALID_JSON_SYNTAX'],
      );
    }
  }

  /// Encodes this payload as minified single-line JSON for P2P & storage.
  String toCompactJsonString() => jsonEncode(toJson());

  /// Exact UTF-8 byte length of [toCompactJsonString].
  ///
  /// Uses UTF-8 bytes rather than `String.length` so multi-byte characters
  /// never slip past the `< 15 KB` P2P limit.
  int get utf8ByteSize => utf8.encode(toCompactJsonString()).length;
}
