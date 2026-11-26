/// Module: core/route_category.dart
/// Responsibility: Defines the 3 +Movilidad route accessibility categories
///   (A Optimal, B Caution, C Blocked/Degraded) and their wire identifiers.
/// +Movilidad Spec Alignment:
///   - Section 4: Category A (Green), Category B (Yellow), Category C (Red).
///   - Section 6: `categoria_accesibilidad` values (`CATEGORIA_A_OPTIMA`, etc.).
/// Verification: Covered by `test/backend/core_and_pictograms_test.dart`.
library;

import 'app_config.dart';

/// Accessibility classification assigned to a pedestrian route or segment.
enum RouteCategory {
  /// Optimal and accessible route for the active mobility profile.
  categoryA(wireCode: 'CATEGORIA_A_OPTIMA', priorityWeight: 0),

  /// Traversable with caution (minor irregularities, moderate slopes, narrowing).
  categoryB(wireCode: 'CATEGORIA_B_PRECAUCION', priorityWeight: 1),

  /// Not recommended or blocked; segment should be degraded and bypassed.
  categoryC(wireCode: 'CATEGORIA_C_BLOQUEADA', priorityWeight: 2);

  /// Standardized wire code serialized in `categoria_accesibilidad`.
  final String wireCode;

  /// Numeric severity weight (0 = optimal, 1 = caution, 2 = blocked).
  final int priorityWeight;

  const RouteCategory({
    required this.wireCode,
    required this.priorityWeight,
  });

  /// Returns `true` if this category represents a degraded/blocked segment.
  bool get isBlocked => this == RouteCategory.categoryC;

  /// Parses a wire string into a [RouteCategory].
  static RouteCategory fromWireCode(String code) {
    final normalized = code.trim().toUpperCase();
    for (final value in RouteCategory.values) {
      if (value.wireCode == normalized) {
        return value;
      }
    }
    throw InvalidContractException(
      'Unknown route category wire code: "$code"',
      validationErrors: ['INVALID_ROUTE_CATEGORY:$code'],
    );
  }
}
