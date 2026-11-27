/// Module: app/map_overlay_geojson.dart
/// Responsibility: Builds MapLibre-compatible GeoJSON FeatureCollections for
///   local [BarrierReport]s, [RouteAccessibilityPayload] segment alerts,
///   Category A/B/C pedestrian route polylines, and map report pick pins using
///   active [AccessibilityPalette] colorblind-safe tokens.
/// +Movilidad Spec Alignment:
///   - Section 3, 4 & 6: Renders accessibility routes (Cat A optimal, Cat B
///     caution, Cat C degraded/blocked) and barriers on MapLibre vector maps
///     using universal pictogram codes and high-contrast colorblind palettes.
/// Verification: Covered by `test/app/app_controller_features_test.dart`.
library;

import 'package:mas_mobilidad/backend/backend.dart';

/// Named pedestrian route geometry template paired with a `ruta_id`.
class PedestrianRouteCorridor {
  /// Stable section-6 route identifier (`ruta_id`).
  final String routeId;

  /// Ordered WGS-84 waypoints forming the pedestrian polyline.
  final List<GeoCoordinate> waypoints;

  const PedestrianRouteCorridor({
    required this.routeId,
    required this.waypoints,
  });
}

/// Builds GeoJSON overlays for +Movilidad barrier markers, route corridors,
/// and pin selection states.
abstract final class MapOverlayGeoJsonBuilder {
  /// MapLibre GeoJSON source identifier for barrier point features.
  static const String barrierSourceId = 'mas_movilidad_barriers_source';

  /// MapLibre layer identifier rendering outer border rings for barriers.
  static const String barrierHaloLayerId = 'mas_movilidad_barriers_halo_layer';

  /// MapLibre layer identifier rendering barrier markers from [barrierSourceId].
  static const String barrierLayerId = 'mas_movilidad_barriers_layer';

  /// MapLibre GeoJSON source identifier for pedestrian route polylines.
  static const String routeSourceId = 'mas_movilidad_routes_source';

  /// MapLibre layer identifier for Category A optimal route lines.
  static const String routeOptimalLayerId = 'mas_movilidad_routes_optimal';

  /// MapLibre layer identifier for Category B caution dashed route lines.
  static const String routeCautionLayerId = 'mas_movilidad_routes_caution';

  /// MapLibre layer identifier for Category C blocked degraded route lines.
  static const String routeBlockedLayerId = 'mas_movilidad_routes_blocked';

  /// MapLibre GeoJSON source identifier for the interactive report pick pin.
  static const String pickPinSourceId = 'mas_movilidad_pick_pin_source';

  /// MapLibre layer identifier for the interactive report pick pin.
  static const String pickPinLayerId = 'mas_movilidad_pick_pin_layer';

  /// Converts a 32-bit ARGB integer into an uppercase `#RRGGBB` CSS hex string.
  static String toCssHex(int argbHex) =>
      '#${(argbHex & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  /// Builds a GeoJSON `FeatureCollection` of `Point` features for active
  /// [reports], falling back to [payload] segment alerts when [reports] is
  /// empty.
  static Map<String, Object?> buildBarrierFeatureCollection({
    required List<BarrierReport> reports,
    required RouteAccessibilityPayload? payload,
    required AccessibilityPalette palette,
  }) {
    final features = <Map<String, Object?>>[];

    if (reports.isNotEmpty) {
      for (final report in reports) {
        if (report.syncStatus == SyncStatus.rejectedByAudit) {
          continue;
        }
        features.add(
          _buildPointFeature(
            reportId: report.reportId,
            coordinate: report.coordinate,
            barrierIconCode: report.barrierIconCode,
            severityIconCode: report.severityIconCode,
            clearanceMeters: report.estimatedClearanceMeters,
            palette: palette,
          ),
        );
      }
    } else if (payload != null) {
      for (final alert in payload.segmentAlerts) {
        features.add(
          _buildPointFeature(
            reportId: null,
            coordinate: alert.coordinate,
            barrierIconCode: alert.barrierIconCode,
            severityIconCode: alert.severityIconCode,
            clearanceMeters: alert.clearanceWidthMeters,
            palette: palette,
          ),
        );
      }
    }

    return {
      'type': 'FeatureCollection',
      'features': features,
    };
  }

  /// Builds a GeoJSON `FeatureCollection` of `LineString` features for all
  /// [corridors], coloring and weighting each corridor according to its
  /// resolved [RouteCategory] in [payloadsByRouteId].
  static Map<String, Object?> buildRouteFeatureCollection({
    required List<PedestrianRouteCorridor> corridors,
    required String activeRouteId,
    required Map<String, RouteAccessibilityPayload> payloadsByRouteId,
    required AccessibilityPalette palette,
  }) {
    final features = <Map<String, Object?>>[];

    for (final corridor in corridors) {
      if (corridor.waypoints.length < 2) {
        continue;
      }
      final payload = payloadsByRouteId[corridor.routeId];
      final category = payload?.category ?? RouteCategory.categoryA;
      final isActive = corridor.routeId == activeRouteId;
      final colorHex = toCssHex(palette.colorForCategory(category));

      features.add({
        'type': 'Feature',
        'geometry': {
          'type': 'LineString',
          'coordinates': corridor.waypoints
              .map((pt) => [pt.longitude, pt.latitude])
              .toList(growable: false),
        },
        'properties': {
          'route_id': corridor.routeId,
          'category': category.wireCode,
          'color': colorHex,
          'stroke_color': toCssHex(palette.foregroundHex),
          'is_active': isActive,
          'width': isActive ? 7.0 : 4.0,
          'opacity': category == RouteCategory.categoryC
              ? (isActive ? 0.85 : 0.45)
              : (isActive ? 0.95 : 0.55),
        },
      });
    }

    return {
      'type': 'FeatureCollection',
      'features': features,
    };
  }

  /// Builds a single-point GeoJSON `FeatureCollection` for the barrier pick pin.
  static Map<String, Object?> buildPickPinFeatureCollection({
    required GeoCoordinate? coordinate,
    required AccessibilityPalette palette,
  }) {
    if (coordinate == null) {
      return const {
        'type': 'FeatureCollection',
        'features': <Map<String, Object?>>[],
      };
    }

    return {
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'geometry': {
            'type': 'Point',
            'coordinates': [coordinate.longitude, coordinate.latitude],
          },
          'properties': {
            'color': toCssHex(palette.cautionHex),
            'stroke_color': toCssHex(palette.foregroundHex),
          },
        },
      ],
    };
  }

  static Map<String, Object?> _buildPointFeature({
    required String? reportId,
    required GeoCoordinate coordinate,
    required String barrierIconCode,
    required String severityIconCode,
    required double clearanceMeters,
    required AccessibilityPalette palette,
  }) {
    final radius = switch (severityIconCode) {
      PictogramCatalog.iconBloqueoRojo => 12.0,
      PictogramCatalog.iconPrecaucionAmarillo => 10.5,
      _ => 9.0,
    };
    return {
      'type': 'Feature',
      'geometry': {
        'type': 'Point',
        'coordinates': [coordinate.longitude, coordinate.latitude],
      },
      'properties': {
        if (reportId != null) 'report_id': reportId,
        'color': toCssHex(_colorHexForSeverity(severityIconCode, palette)),
        'stroke_color': toCssHex(palette.foregroundHex),
        'severity': severityIconCode,
        'icon': barrierIconCode,
        'clearance': clearanceMeters,
        'radius': radius,
      },
    };
  }

  static int _colorHexForSeverity(
    String severityIconCode,
    AccessibilityPalette palette,
  ) {
    return switch (severityIconCode) {
      PictogramCatalog.iconBloqueoRojo => palette.blockedHex,
      PictogramCatalog.iconPrecaucionAmarillo => palette.cautionHex,
      PictogramCatalog.iconOptimoVerde => palette.optimalHex,
      _ => palette.cautionHex,
    };
  }
}
