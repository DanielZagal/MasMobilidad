/// Module: app/map_overlay_geojson.dart
/// Responsibility: Builds MapLibre-compatible GeoJSON FeatureCollections from
///   local [BarrierReport]s and [RouteAccessibilityPayload] segment alerts using
///   active [AccessibilityPalette] colorblind-safe tokens.
/// +Movilidad Spec Alignment:
///   - Section 4, 5 & 6: Renders accessibility barriers on MapLibre vector maps
///     using universal pictogram codes and high-contrast colorblind palettes.
/// Verification: Covered by `test/app/app_controller_features_test.dart`.
library;

import 'package:mas_mobilidad/backend/backend.dart';

/// Builds GeoJSON overlays for +Movilidad barrier markers and route alerts.
abstract final class MapOverlayGeoJsonBuilder {
  /// MapLibre GeoJSON source identifier for barrier point features.
  static const String barrierSourceId = 'mas_movilidad_barriers_source';

  /// MapLibre outer halo layer identifier giving markers contrast on roads.
  static const String barrierHaloLayerId = 'mas_movilidad_barriers_halo_layer';

  /// MapLibre layer identifier rendering barrier markers from [barrierSourceId].
  static const String barrierLayerId = 'mas_movilidad_barriers_layer';

  /// Converts a 32-bit ARGB integer into an uppercase `#RRGGBB` CSS hex string.
  static String toCssHex(int argbHex) =>
      '#${(argbHex & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  /// Feature id assigned to payload segment alert [index] (no local report).
  static String alertFeatureId(int index) => 'alert_$index';

  /// Builds a GeoJSON `FeatureCollection` of `Point` features for active
  /// [reports], falling back to [payload] segment alerts when [reports] is
  /// empty.
  ///
  /// Report features use the report id as GeoJSON feature `id` (also exposed
  /// as `report_id`) so MapLibre feature taps can open the barrier detail.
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
            featureId: report.reportId,
            reportId: report.reportId,
            hasPhoto: report.photoEvidence != null,
            coordinate: report.coordinate,
            barrierIconCode: report.barrierIconCode,
            severityIconCode: report.severityIconCode,
            clearanceMeters: report.estimatedClearanceMeters,
            palette: palette,
          ),
        );
      }
    } else if (payload != null) {
      for (var i = 0; i < payload.segmentAlerts.length; i++) {
        final alert = payload.segmentAlerts[i];
        features.add(
          _buildPointFeature(
            featureId: alertFeatureId(i),
            reportId: null,
            hasPhoto: false,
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

  static Map<String, Object?> _buildPointFeature({
    required String featureId,
    required String? reportId,
    required bool hasPhoto,
    required GeoCoordinate coordinate,
    required String barrierIconCode,
    required String severityIconCode,
    required double clearanceMeters,
    required AccessibilityPalette palette,
  }) {
    return {
      'type': 'Feature',
      'id': featureId,
      'geometry': {
        'type': 'Point',
        'coordinates': [coordinate.longitude, coordinate.latitude],
      },
      'properties': {
        'report_id': reportId ?? '',
        'has_photo': hasPhoto,
        'color': toCssHex(_colorHexForSeverity(severityIconCode, palette)),
        'severity': severityIconCode,
        'icon': barrierIconCode,
        'clearance': clearanceMeters,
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
