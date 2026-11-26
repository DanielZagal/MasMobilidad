/// Module: app/widgets/pictogram_badge.dart
/// Responsibility: Maps all standardized [PictogramCatalog] codes and
///   [MobilityProfile] values to Material icons and renders high-contrast,
///   colorblind-safe geometric badges.
/// +Movilidad Spec Alignment:
///   - Section 4, 5 & 6: 100% icon-driven UI pairing [AccessibilityPalette]
///     colors with non-color geometric shape and border-thickness cues.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:mas_mobilidad/backend/backend.dart';

/// Maps standardized +Movilidad pictogram codes, profiles, and categories to
/// Material [IconData] and [AccessibilityPalette] colors.
abstract final class PictogramIconMapper {
  /// Maps any registered [PictogramCatalog] code to its standardized [IconData].
  static IconData iconForCode(String code) {
    return switch (code) {
      // Route Status
      PictogramCatalog.iconVerdeSillaRuedas => Icons.accessible,
      PictogramCatalog.iconAmarilloSillaRuedas => Icons.accessible_forward,
      PictogramCatalog.iconRojoSillaRuedas => Icons.block,
      PictogramCatalog.iconEstadoOptimo => Icons.check_circle,
      PictogramCatalog.iconEstadoPrecaucion => Icons.warning_amber,
      PictogramCatalog.iconEstadoBloqueado => Icons.cancel,

      // Route Attributes
      PictogramCatalog.iconRampaContinua => Icons.ramp_right,
      PictogramCatalog.iconPavimentoRegular => Icons.straighten,
      PictogramCatalog.iconAnchoMinimoOk => Icons.width_normal,
      PictogramCatalog.iconElevadorActivo => Icons.elevator,
      PictogramCatalog.iconCruceSeguro => Icons.verified_user,

      // Barriers
      PictogramCatalog.iconEstrechamientoBanqueta => Icons.compress,
      PictogramCatalog.iconEscalonSinRampa => Icons.stairs,
      PictogramCatalog.iconBanquetaCerrada => Icons.block,
      PictogramCatalog.iconElevadorFueraServicio => Icons.elevator,
      PictogramCatalog.iconPendientePronunciada => Icons.trending_up,
      PictogramCatalog.iconPavimentoDanado => Icons.broken_image,
      PictogramCatalog.iconObstaculoTemporal => Icons.warning_amber,

      // Severity
      PictogramCatalog.iconOptimoVerde => Icons.check_circle,
      PictogramCatalog.iconPrecaucionAmarillo => Icons.warning_amber,
      PictogramCatalog.iconBloqueoRojo => Icons.dangerous,

      // Maneuvers
      PictogramCatalog.iconMantenerIzquierda => Icons.turn_left,
      PictogramCatalog.iconMantenerDerecha => Icons.turn_right,
      PictogramCatalog.iconContinuarFrente => Icons.arrow_upward,
      PictogramCatalog.iconDesvioAlternativo => Icons.alt_route,
      PictogramCatalog.iconDetenerseRegresar => Icons.u_turn_left,
      PictogramCatalog.iconUsarRampa => Icons.accessible_forward,
      _ => Icons.help_outline,
    };
  }

  /// Maps a [MobilityProfile] to its representative icon.
  static IconData iconForProfile(MobilityProfile profile) {
    return switch (profile) {
      MobilityProfile.manualWheelchair => Icons.accessible,
      MobilityProfile.electricWheelchair => Icons.accessible_forward,
      MobilityProfile.crutchesOrWalker => Icons.elderly,
      MobilityProfile.olderAdultOrTemporary => Icons.directions_walk,
    };
  }

  /// Maps a [RouteCategory] to its default status icon.
  static IconData iconForCategory(RouteCategory category) {
    return switch (category) {
      RouteCategory.categoryA => Icons.check_circle,
      RouteCategory.categoryB => Icons.warning_amber,
      RouteCategory.categoryC => Icons.cancel,
    };
  }

  /// Resolves the [Color] token for [category] in [palette].
  static Color colorForCategory(
    RouteCategory category,
    AccessibilityPalette palette,
  ) =>
      Color(palette.colorForCategory(category));

  /// Resolves the [Color] token for a standardized severity [code] in [palette].
  static Color colorForSeverity(
    String code,
    AccessibilityPalette palette,
  ) {
    return switch (code) {
      PictogramCatalog.iconOptimoVerde => Color(palette.optimalHex),
      PictogramCatalog.iconPrecaucionAmarillo => Color(palette.cautionHex),
      PictogramCatalog.iconBloqueoRojo => Color(palette.blockedHex),
      _ => Color(palette.foregroundHex),
    };
  }

  /// Maps a severity [code] to its corresponding [RouteCategory].
  static RouteCategory categoryForSeverity(String code) {
    return switch (code) {
      PictogramCatalog.iconOptimoVerde => RouteCategory.categoryA,
      PictogramCatalog.iconPrecaucionAmarillo => RouteCategory.categoryB,
      PictogramCatalog.iconBloqueoRojo => RouteCategory.categoryC,
      _ => RouteCategory.categoryB,
    };
  }
}

/// High-contrast geometric badge displaying an icon paired with category shape
/// and border-thickness cues from [AccessibilityPalette].
class PictogramBadge extends StatelessWidget {
  /// Icon displayed at the center of the badge.
  final IconData icon;

  /// Route accessibility category determining fill color, shape, and border
  /// thickness.
  final RouteCategory category;

  /// Active colorblind-safe palette.
  final AccessibilityPalette palette;

  /// Outer badge square dimension in logical pixels.
  final double size;

  /// Inner icon size in logical pixels.
  final double iconSize;

  /// Creates a [PictogramBadge].
  const PictogramBadge({
    super.key,
    required this.icon,
    required this.category,
    required this.palette,
    this.size = 38,
    this.iconSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    final fillColor = PictogramIconMapper.colorForCategory(category, palette);
    final borderColor = Color(palette.foregroundHex);
    final borderWidth = _borderWidthFor(category, palette.usesPatternCue);
    final iconColor =
        ThemeData.estimateBrightnessForColor(fillColor) == Brightness.dark
            ? Colors.white
            : Colors.black;

    final ShapeBorder shape = switch (category) {
      RouteCategory.categoryA => CircleBorder(
          side: BorderSide(color: borderColor, width: borderWidth),
        ),
      RouteCategory.categoryB => RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: borderColor, width: borderWidth),
        ),
      RouteCategory.categoryC => BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(color: borderColor, width: borderWidth),
        ),
    };

    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: fillColor,
          shape: shape,
        ),
        child: Center(
          child: Icon(
            icon,
            size: iconSize,
            color: iconColor,
          ),
        ),
      ),
    );
  }

  static double _borderWidthFor(RouteCategory category, bool usesPatternCue) {
    final base = switch (category) {
      RouteCategory.categoryA => 2.0,
      RouteCategory.categoryB => 2.5,
      RouteCategory.categoryC => 3.5,
    };
    return usesPatternCue ? base + 1.5 : base;
  }
}
