/// Module: models/payload_validator.dart
/// Responsibility: Validates Section 6 JSON contracts, closed pictogram codes,
///   coordinate bounds, and the strict `< 15 KB` UTF-8 byte ceiling; also
///   provides deterministic alert compaction when payloads approach the ceiling.
/// +Movilidad Spec Alignment:
///   - Section 2 & 6: Ensures every stored or P2P-broadcast payload stays
///     strictly `< 15 KB` (`< 15,360` bytes) and contains only valid pictograms.
/// Verification: Covered by `test/backend/models_and_payload_validator_test.dart`.
library;

import '../core/app_config.dart';
import '../pictograms/pictogram_catalog.dart';
import 'route_accessibility_payload.dart';

/// Non-throwing validation summary for a [RouteAccessibilityPayload].
class PayloadValidationResult {
  /// Whether all structural, pictogram, and byte-budget checks passed.
  final bool isValid;

  /// Actual serialized UTF-8 byte size of the compact JSON payload.
  final int byteSize;

  /// List of machine-readable validation failure reasons.
  final List<String> errors;

  const PayloadValidationResult({
    required this.isValid,
    required this.byteSize,
    required this.errors,
  });
}

/// Validates [RouteAccessibilityPayload] instances against the +Movilidad
/// schema, closed [PictogramCatalog], and `< 15 KB` wire budget.
class PayloadValidator {
  /// Exclusive upper byte ceiling (`utf8ByteSize < maxBytes`).
  ///
  /// Default is `15360` (15 KB), ensuring every valid payload is strictly
  /// under 15 KB.
  final int maxBytes;

  const PayloadValidator({this.maxBytes = 15360});

  /// Runs all validation rules and returns a [PayloadValidationResult].
  PayloadValidationResult validate(RouteAccessibilityPayload payload) {
    final errors = <String>[];
    final byteSize = payload.utf8ByteSize;

    if (byteSize >= maxBytes) {
      errors.add('PAYLOAD_EXCEEDS_BUDGET:$byteSize>=$maxBytes');
    }

    if (payload.routeId.trim().isEmpty) {
      errors.add('EMPTY_ROUTE_ID');
    }

    if (!payload.confidenceScore.isFinite ||
        payload.confidenceScore < 0.0 ||
        payload.confidenceScore > 1.0) {
      errors.add('CONFIDENCE_OUT_OF_RANGE:${payload.confidenceScore}');
    }

    if (!PictogramCatalog.isValidCode(payload.routeStatusIconCode)) {
      errors.add('UNKNOWN_ROUTE_STATUS_ICON:${payload.routeStatusIconCode}');
    }

    for (final attrCode in payload.routeAttributeIconCodes) {
      if (!PictogramCatalog.isValidCode(attrCode)) {
        errors.add('UNKNOWN_ROUTE_ATTRIBUTE_ICON:$attrCode');
      }
    }

    for (var i = 0; i < payload.segmentAlerts.length; i++) {
      final alert = payload.segmentAlerts[i];
      if (!alert.coordinate.isValid) {
        errors.add('INVALID_ALERT_COORDINATE:$i');
      }
      if (!PictogramCatalog.isValidCode(alert.barrierIconCode)) {
        errors.add('UNKNOWN_BARRIER_ICON:$i:${alert.barrierIconCode}');
      }
      if (!PictogramCatalog.isValidCode(alert.severityIconCode)) {
        errors.add('UNKNOWN_SEVERITY_ICON:$i:${alert.severityIconCode}');
      }
      if (!PictogramCatalog.isValidCode(alert.maneuverIconCode)) {
        errors.add('UNKNOWN_MANEUVER_ICON:$i:${alert.maneuverIconCode}');
      }
      if (!alert.distanceMeters.isFinite || alert.distanceMeters < 0) {
        errors.add('NEGATIVE_ALERT_DISTANCE:$i');
      }
      if (!alert.clearanceWidthMeters.isFinite ||
          alert.clearanceWidthMeters < 0) {
        errors.add('NEGATIVE_ALERT_CLEARANCE:$i');
      }
    }

    return PayloadValidationResult(
      isValid: errors.isEmpty,
      byteSize: byteSize,
      errors: List.unmodifiable(errors),
    );
  }

  /// Validates [payload] and throws [PayloadTooLargeException] or
  /// [InvalidContractException] if any check fails.
  void validateOrThrow(RouteAccessibilityPayload payload) {
    final result = validate(payload);
    if (result.isValid) {
      return;
    }
    if (result.byteSize >= maxBytes) {
      throw PayloadTooLargeException(
        'Route payload "${payload.routeId}" is ${result.byteSize} bytes '
        '(must be < $maxBytes bytes).',
        actualBytes: result.byteSize,
        maxBytes: maxBytes,
      );
    }
    throw InvalidContractException(
      'Route payload "${payload.routeId}" failed contract validation: '
      '${result.errors.join(', ')}',
      validationErrors: result.errors,
    );
  }
}

/// Deterministically trims low-priority alerts when a generated payload would
/// otherwise exceed the `< 15 KB` exchange limit.
abstract final class PayloadCompactor {
  /// Returns [payload] unchanged if already `< maxBytes`, or drops the
  /// farthest low-severity alerts first until it fits under [maxBytes].
  ///
  /// Throws [PayloadTooLargeException] if even the header-only payload cannot
  /// fit within [maxBytes].
  static RouteAccessibilityPayload fitWithinBudget(
    RouteAccessibilityPayload payload, {
    int maxBytes = 15360,
  }) {
    if (payload.utf8ByteSize < maxBytes) {
      return payload;
    }

    // Prioritize keeping critical blocking alerts and nearest alerts.
    final rankedAlerts = List<SegmentAlert>.from(payload.segmentAlerts)
      ..sort((a, b) {
        final severityCmp = _severityRank(b.severityIconCode)
            .compareTo(_severityRank(a.severityIconCode));
        if (severityCmp != 0) {
          return severityCmp;
        }
        return a.distanceMeters.compareTo(b.distanceMeters);
      });

    var working = payload.copyWith(segmentAlerts: rankedAlerts);
    while (working.utf8ByteSize >= maxBytes &&
        working.segmentAlerts.isNotEmpty) {
      final trimmed = List<SegmentAlert>.from(working.segmentAlerts)
        ..removeLast();
      working = working.copyWith(segmentAlerts: List.unmodifiable(trimmed));
    }

    // If attributes alone still push over a tight budget, trim attributes too.
    while (working.utf8ByteSize >= maxBytes &&
        working.routeAttributeIconCodes.isNotEmpty) {
      final trimmedAttrs = List<String>.from(working.routeAttributeIconCodes)
        ..removeLast();
      working = working.copyWith(
        routeAttributeIconCodes: List.unmodifiable(trimmedAttrs),
      );
    }

    if (working.utf8ByteSize >= maxBytes) {
      throw PayloadTooLargeException(
        'Payload "${payload.routeId}" cannot fit under $maxBytes bytes even '
        'after full compaction.',
        actualBytes: working.utf8ByteSize,
        maxBytes: maxBytes,
      );
    }

    return working;
  }

  static int _severityRank(String severityCode) {
    return switch (severityCode) {
      PictogramCatalog.iconBloqueoRojo => 3,
      PictogramCatalog.iconPrecaucionAmarillo => 2,
      PictogramCatalog.iconOptimoVerde => 1,
      _ => 0,
    };
  }
}
