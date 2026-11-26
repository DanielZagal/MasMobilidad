/// Module: routing/accessibility_categorizer.dart
/// Responsibility: Offline deterministic categorization engine that evaluates
///   barrier reports and GNSS anomalies against a user's [MobilityProfile]
///   to assign Category A/B/C and build a `< 15 KB` [RouteAccessibilityPayload].
/// +Movilidad Spec Alignment:
///   - Section 4: Profile-specific thresholds and Category A/B/C degradation.
///   - Section 6: Outputs strict pictogram-only [RouteAccessibilityPayload].
/// Verification: Covered by `test/backend/routing_categorizer_test.dart`.
library;

import 'dart:math' as math;

import '../core/mobility_profile.dart';
import '../core/route_category.dart';
import '../models/barrier_report.dart';
import '../models/geo_coordinate.dart';
import '../models/payload_validator.dart';
import '../models/route_accessibility_payload.dart';
import '../models/telemetry_models.dart';
import '../pictograms/pictogram_catalog.dart';

/// Deterministic offline route accessibility categorizer.
///
/// Serves both local offline pre-categorization before cloud sync and the
/// local mock fallback when `GEMINI_API_KEY` is not configured.
class AccessibilityCategorizer {
  /// Maximum UTF-8 byte ceiling enforced on produced payloads.
  final int maxPayloadBytes;

  const AccessibilityCategorizer({this.maxPayloadBytes = 15360});

  /// Categorizes [routeId] for [profile] using [reports] and optional [traces].
  RouteAccessibilityPayload categorizeRoute({
    required String routeId,
    required MobilityProfile profile,
    required List<BarrierReport> reports,
    List<GnssTrace> traces = const [],
    GeoCoordinate? routeOrigin,
  }) {
    final activeReports = reports
        .where((r) => r.syncStatus != SyncStatus.rejectedByAudit)
        .toList(growable: false);

    var worstCategory = RouteCategory.categoryA;
    final alerts = <SegmentAlert>[];
    var totalConfirmations = 0;
    var hasNarrowing = false;
    var hasStepOrMissingRamp = false;

    for (final report in activeReports) {
      totalConfirmations += report.confirmationsCount;
      final reportCategory = _classifyReport(report, profile);

      if (reportCategory.priorityWeight > worstCategory.priorityWeight) {
        worstCategory = reportCategory;
      }

      if (report.barrierIconCode == PictogramCatalog.iconEstrechamientoBanqueta ||
          report.estimatedClearanceMeters < profile.minClearanceMeters) {
        hasNarrowing = true;
      }
      if (report.barrierIconCode == PictogramCatalog.iconEscalonSinRampa) {
        hasStepOrMissingRamp = true;
      }

      final distanceMeters = routeOrigin != null
          ? routeOrigin.distanceToMeters(report.coordinate)
          : 0.0;

      alerts.add(
        SegmentAlert(
          coordinate: report.coordinate,
          barrierIconCode: _normalizeBarrierCode(report.barrierIconCode),
          severityIconCode: PictogramCatalog.severityIconFor(reportCategory),
          distanceMeters: double.parse(distanceMeters.toStringAsFixed(1)),
          clearanceWidthMeters: double.parse(
            math.max(0.0, report.estimatedClearanceMeters).toStringAsFixed(2),
          ),
          maneuverIconCode: _recommendedManeuver(
            reportCategory: reportCategory,
            barrierCode: report.barrierIconCode,
          ),
        ),
      );
    }

    // Fold unverified GNSS telemetry anomalies into caution alerts when no
    // explicit barrier report already covers the route.
    for (final trace in traces) {
      for (final anomaly in trace.anomalies) {
        if (worstCategory == RouteCategory.categoryA) {
          worstCategory = RouteCategory.categoryB;
        }
        final distanceMeters = routeOrigin != null
            ? routeOrigin.distanceToMeters(anomaly.coordinate)
            : 0.0;
        alerts.add(
          SegmentAlert(
            coordinate: anomaly.coordinate,
            barrierIconCode: PictogramCatalog.iconObstaculoTemporal,
            severityIconCode: PictogramCatalog.iconPrecaucionAmarillo,
            distanceMeters: double.parse(distanceMeters.toStringAsFixed(1)),
            clearanceWidthMeters: profile.minClearanceMeters,
            maneuverIconCode: PictogramCatalog.isValidCode(
              anomaly.recommendedIconCode,
            )
                ? anomaly.recommendedIconCode
                : PictogramCatalog.iconMantenerIzquierda,
          ),
        );
      }
    }

    final attributes = _deriveAttributes(
      category: worstCategory,
      hasNarrowing: hasNarrowing,
      hasStepOrMissingRamp: hasStepOrMissingRamp,
    );

    // Confidence grows with community confirmations and supporting GNSS traces.
    final confirmationBonus = 0.04 * math.min(totalConfirmations, 4);
    final traceBonus = traces.isNotEmpty ? 0.05 : 0.0;
    final confidence =
        (0.78 + confirmationBonus + traceBonus).clamp(0.50, 0.99);

    final rawPayload = RouteAccessibilityPayload(
      routeId: routeId,
      category: worstCategory,
      routeStatusIconCode:
          PictogramCatalog.routeStatusIconFor(worstCategory, profile),
      confidenceScore: double.parse(confidence.toStringAsFixed(2)),
      mobilityProfile: profile,
      routeAttributeIconCodes: attributes,
      segmentAlerts: List.unmodifiable(alerts),
    );

    return PayloadCompactor.fitWithinBudget(
      rawPayload,
      maxBytes: maxPayloadBytes,
    );
  }

  RouteCategory _classifyReport(
    BarrierReport report,
    MobilityProfile profile,
  ) {
    // Hard structural closures always block the segment (Category C).
    if (report.barrierIconCode == PictogramCatalog.iconBanquetaCerrada ||
        report.barrierIconCode ==
            PictogramCatalog.iconElevadorFueraServicio) {
      return RouteCategory.categoryC;
    }

    // Wheelchair profiles require continuous ramps; steps without ramps block.
    if (profile.requiresContinuousRamps &&
        report.barrierIconCode == PictogramCatalog.iconEscalonSinRampa) {
      return RouteCategory.categoryC;
    }

    // Severely narrower than 75% of the profile's clearance cannot be passed.
    if (report.estimatedClearanceMeters < profile.minClearanceMeters * 0.75) {
      return RouteCategory.categoryC;
    }

    if (report.stepHeightCm != null &&
        report.stepHeightCm! > profile.maxStepHeightCm) {
      return RouteCategory.categoryC;
    }

    if (report.slopePercent != null &&
        report.slopePercent! > profile.maxComfortableSlopePercent * 1.5) {
      return RouteCategory.categoryC;
    }

    if (report.severityIconCode == PictogramCatalog.iconBloqueoRojo &&
        report.confirmationsCount >= 2) {
      return RouteCategory.categoryC;
    }

    // Caution conditions (Category B): moderate narrowing, steep slopes, or
    // temporary/surface warnings.
    if (report.estimatedClearanceMeters < profile.minClearanceMeters ||
        (report.slopePercent != null &&
            report.slopePercent! > profile.maxComfortableSlopePercent) ||
        report.severityIconCode == PictogramCatalog.iconPrecaucionAmarillo ||
        report.severityIconCode == PictogramCatalog.iconBloqueoRojo ||
        report.barrierIconCode ==
            PictogramCatalog.iconEstrechamientoBanqueta ||
        report.barrierIconCode == PictogramCatalog.iconPavimentoDanado ||
        report.barrierIconCode == PictogramCatalog.iconObstaculoTemporal ||
        report.barrierIconCode == PictogramCatalog.iconPendientePronunciada ||
        report.barrierIconCode == PictogramCatalog.iconEscalonSinRampa) {
      return RouteCategory.categoryB;
    }

    return RouteCategory.categoryA;
  }

  String _normalizeBarrierCode(String code) => PictogramCatalog.isValidCode(code)
      ? code
      : PictogramCatalog.iconObstaculoTemporal;

  String _recommendedManeuver({
    required RouteCategory reportCategory,
    required String barrierCode,
  }) {
    if (reportCategory == RouteCategory.categoryC) {
      return barrierCode == PictogramCatalog.iconBanquetaCerrada
          ? PictogramCatalog.iconDesvioAlternativo
          : PictogramCatalog.iconDetenerseRegresar;
    }
    if (barrierCode == PictogramCatalog.iconEscalonSinRampa) {
      return PictogramCatalog.iconUsarRampa;
    }
    if (reportCategory == RouteCategory.categoryB) {
      return PictogramCatalog.iconMantenerIzquierda;
    }
    return PictogramCatalog.iconContinuarFrente;
  }

  List<String> _deriveAttributes({
    required RouteCategory category,
    required bool hasNarrowing,
    required bool hasStepOrMissingRamp,
  }) {
    if (category == RouteCategory.categoryC) {
      return const [];
    }
    if (category == RouteCategory.categoryA) {
      return const [
        PictogramCatalog.iconRampaContinua,
        PictogramCatalog.iconPavimentoRegular,
        PictogramCatalog.iconAnchoMinimoOk,
      ];
    }

    final attrs = <String>[];
    if (!hasStepOrMissingRamp) {
      attrs.add(PictogramCatalog.iconRampaContinua);
    }
    if (!hasNarrowing) {
      attrs.add(PictogramCatalog.iconAnchoMinimoOk);
    }
    return List.unmodifiable(attrs);
  }
}
