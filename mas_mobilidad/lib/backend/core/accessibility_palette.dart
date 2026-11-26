/// Module: core/accessibility_palette.dart
/// Responsibility: Pure-Dart color tokens and non-color shape cues for
///   colorblind-safe rendering across Protanopia/Deuteranopia, Tritanopia,
///   Achromatopsia, and the Universal Default mode.
/// +Movilidad Spec Alignment:
///   - Section 5: Never rely solely on color; pair high-contrast tokens with
///     distinct icons, geometric shapes, and pattern cues.
/// Verification: Covered by `test/backend/core_and_pictograms_test.dart`.
library;

import 'route_category.dart';

/// Visual accessibility palette modes supported by +Movilidad.
enum ColorVisionMode {
  /// Single universal palette: Blue `#005BBB`, Amber `#F2B705`, Magenta `#9E1B42`.
  universalDefault,

  /// Red-green color vision deficiency palette (blue-yellow axis + luminance).
  protanopiaDeuteranopia,

  /// Blue-yellow color vision deficiency palette (red-teal axis).
  tritanopia,

  /// Monochromatism / grayscale palette relying on luminance, borders, patterns.
  achromatopsia,
}

/// Immutable color and shape token set for a given [ColorVisionMode].
class AccessibilityPalette {
  /// Target color vision mode.
  final ColorVisionMode mode;

  /// ARGB hex value for Category A (Optimal / Safe).
  final int optimalHex;

  /// ARGB hex value for Category B (Caution / Warning).
  final int cautionHex;

  /// ARGB hex value for Category C (Blocked / Danger).
  final int blockedHex;

  /// High-contrast surface background ARGB hex.
  final int backgroundHex;

  /// High-contrast foreground/stroke ARGB hex.
  final int foregroundHex;

  /// Whether striped/hatched pattern cues must accompany caution/blocked states.
  final bool usesPatternCue;

  /// Non-color geometric shape token paired with each [RouteCategory].
  final Map<RouteCategory, String> shapeCues;

  const AccessibilityPalette({
    required this.mode,
    required this.optimalHex,
    required this.cautionHex,
    required this.blockedHex,
    required this.backgroundHex,
    required this.foregroundHex,
    required this.usesPatternCue,
    required this.shapeCues,
  });

  /// Returns the ARGB color token associated with [category].
  int colorForCategory(RouteCategory category) {
    return switch (category) {
      RouteCategory.categoryA => optimalHex,
      RouteCategory.categoryB => cautionHex,
      RouteCategory.categoryC => blockedHex,
    };
  }

  /// Returns the non-color geometric shape hint for [category].
  String shapeForCategory(RouteCategory category) =>
      shapeCues[category] ?? 'CIRCLE_SOLID';

  /// Factory returning the exact Section 5 palette tokens for [mode].
  factory AccessibilityPalette.forMode(ColorVisionMode mode) {
    const defaultShapes = {
      RouteCategory.categoryA: 'CHECK_CIRCLE_SOLID',
      RouteCategory.categoryB: 'WARNING_TRIANGLE_OUTLINE',
      RouteCategory.categoryC: 'BLOCK_CROSS_OCTAGON',
    };

    return switch (mode) {
      ColorVisionMode.universalDefault ||
      ColorVisionMode.protanopiaDeuteranopia =>
        AccessibilityPalette(
          mode: mode,
          optimalHex: 0xFF005BBB,
          cautionHex: 0xFFF2B705,
          blockedHex: 0xFF9E1B42,
          backgroundHex: 0xFFF8FAFC,
          foregroundHex: 0xFF111827,
          usesPatternCue: false,
          shapeCues: defaultShapes,
        ),
      ColorVisionMode.tritanopia => const AccessibilityPalette(
          mode: ColorVisionMode.tritanopia,
          optimalHex: 0xFF007A78,
          cautionHex: 0xFFD9483B,
          blockedHex: 0xFF7A1C32,
          backgroundHex: 0xFFFAFAFA,
          foregroundHex: 0xFF18181B,
          usesPatternCue: false,
          shapeCues: defaultShapes,
        ),
      ColorVisionMode.achromatopsia => const AccessibilityPalette(
          mode: ColorVisionMode.achromatopsia,
          optimalHex: 0xFF9CA3AF,
          cautionHex: 0xFF737373,
          blockedHex: 0xFF000000,
          backgroundHex: 0xFFFFFFFF,
          foregroundHex: 0xFF111111,
          // Achromatopsia always pairs luminance steps with striped/bordered cues.
          usesPatternCue: true,
          shapeCues: {
            RouteCategory.categoryA: 'CHECK_SOLID_BORDER',
            RouteCategory.categoryB: 'WARNING_TRIANGLE_STRIPED',
            RouteCategory.categoryC: 'BLOCK_CROSS_THICK_FRAME',
          },
        ),
    };
  }
}
