/// Module: core/mobility_profile.dart
/// Responsibility: Defines the 4 +Movilidad user mobility profiles along with
///   physical accessibility thresholds (clearance width, slope, step height).
/// +Movilidad Spec Alignment:
///   - Section 4: Manual wheelchair, Electric wheelchair, Crutches/cane/walker,
///     and Older adults / temporary reduced mobility.
///   - Section 6: Serializes `perfil_motriz` wire codes such as `SILLA_DE_RUEDAS`.
/// Verification: Covered by `test/backend/core_and_pictograms_test.dart` and
///   `test/backend/routing_categorizer_test.dart`.
library;

import 'app_config.dart';

/// Supported pedestrian mobility profiles used to weight barriers and routes.
enum MobilityProfile {
  /// Manual wheelchair user requiring continuous ramps and wide clearances.
  manualWheelchair(
    wireCode: 'SILLA_DE_RUEDAS',
    minClearanceMeters: 0.90,
    maxComfortableSlopePercent: 6.0,
    maxStepHeightCm: 2.0,
  ),

  /// Electric wheelchair user needing wider turning/clearance space and ramps.
  electricWheelchair(
    wireCode: 'SILLA_DE_RUEDAS_ELECTRICA',
    minClearanceMeters: 1.00,
    maxComfortableSlopePercent: 8.0,
    maxStepHeightCm: 2.0,
  ),

  /// User with crutches, support canes, or a walker.
  crutchesOrWalker(
    wireCode: 'MULETAS_BASTON_ANDADERA',
    minClearanceMeters: 0.80,
    maxComfortableSlopePercent: 7.0,
    maxStepHeightCm: 5.0,
  ),

  /// Older adult or person with temporary reduced mobility.
  olderAdultOrTemporary(
    wireCode: 'ADULTO_MAYOR_MOVILIDAD_REDUCIDA',
    minClearanceMeters: 0.75,
    maxComfortableSlopePercent: 8.0,
    maxStepHeightCm: 10.0,
  );

  /// Standardized wire identifier used in JSON contracts and local storage.
  final String wireCode;

  /// Minimum unobstructed sidewalk width (in meters) considered safe/optimal.
  final double minClearanceMeters;

  /// Maximum longitudinal slope (in %) traversable without caution/block.
  final double maxComfortableSlopePercent;

  /// Maximum tolerable vertical step (in cm) before a segment becomes blocked.
  final double maxStepHeightCm;

  const MobilityProfile({
    required this.wireCode,
    required this.minClearanceMeters,
    required this.maxComfortableSlopePercent,
    required this.maxStepHeightCm,
  });

  /// Whether this profile requires step-free ramp continuity.
  bool get requiresContinuousRamps =>
      this == MobilityProfile.manualWheelchair ||
      this == MobilityProfile.electricWheelchair;

  /// Parses a wire string (e.g. `SILLA_DE_RUEDAS`) into a [MobilityProfile].
  ///
  /// Accepts both `SILLA_DE_RUEDAS` (Section 6 example) and the explicit alias
  /// `SILLA_DE_RUEDAS_MANUAL` for forward compatibility.
  static MobilityProfile fromWireCode(String code) {
    final normalized = code.trim().toUpperCase();
    if (normalized == 'SILLA_DE_RUEDAS_MANUAL') {
      return MobilityProfile.manualWheelchair;
    }
    for (final value in MobilityProfile.values) {
      if (value.wireCode == normalized) {
        return value;
      }
    }
    throw InvalidContractException(
      'Unknown mobility profile wire code: "$code"',
      validationErrors: ['INVALID_MOBILITY_PROFILE:$code'],
    );
  }
}
