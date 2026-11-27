/// Module: app/app_theme.dart
/// Responsibility: Builds high-contrast Material 3 themes derived from
///   [AccessibilityPalette] for colorblind-safe, icon-driven +Movilidad UI.
/// +Movilidad Spec Alignment:
///   - Section 4 & 5: Pairs high-contrast luminance tokens with distinct borders
///     across Universal Default, Protanopia/Deuteranopia, Tritanopia, and
///     Achromatopsia palettes while preserving crisp contrast on low/mid-range
///     Android screens.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:mas_mobilidad/backend/backend.dart';

/// Factory for high-contrast Material 3 [ThemeData] backed by
/// [AccessibilityPalette].
abstract final class MasMobilidadTheme {
  /// Builds a high-contrast [ThemeData] configured for [palette].
  static ThemeData build(AccessibilityPalette palette) {
    final background = Color(palette.backgroundHex);
    final foreground = Color(palette.foregroundHex);
    final optimal = Color(palette.optimalHex);
    final caution = Color(palette.cautionHex);
    final blocked = Color(palette.blockedHex);

    final brightness = ThemeData.estimateBrightnessForColor(background);
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: optimal,
      onPrimary: _contrastOn(optimal),
      secondary: caution,
      onSecondary: _contrastOn(caution),
      error: blocked,
      onError: _contrastOn(blocked),
      surface: background,
      onSurface: foreground,
      outline: foreground,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      iconTheme: IconThemeData(color: foreground, size: 26),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: foreground,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.all(10),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: foreground.withAlpha(110),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: optimal,
        circularTrackColor: foreground.withAlpha(32),
      ),
      dividerColor: foreground,
    );
  }

  /// Returns black or white foreground ink with maximum luminance contrast
  /// against [color].
  static Color contrastOn(Color color) => _contrastOn(color);

  static Color _contrastOn(Color color) {
    return ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black;
  }
}
