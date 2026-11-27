/// Module: app/widgets/pictogram_badge.dart
/// Responsibility: Maps all standardized [PictogramCatalog] codes,
///   [MobilityProfile]s, [ColorVisionMode]s, and [SyncStatus] values to
///   Material icons, high-contrast shared surfaces, geometric shape badges,
///   and non-color striped/hatched [CustomPainter] patterns.
/// +Movilidad Spec Alignment:
///   - Section 4, 5 & 6: 100% icon-driven UI pairing [AccessibilityPalette]
///     colors with non-color geometric shapes, border thickness, and diagonal
///     stripe/cross-hatch cues for Achromatopsia and Category B/C states.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:mas_mobilidad/backend/backend.dart';

import '../app_theme.dart';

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

  /// Maps a [ColorVisionMode] to a distinct visual cue icon.
  static IconData iconForColorVisionMode(ColorVisionMode mode) {
    return switch (mode) {
      ColorVisionMode.universalDefault => Icons.contrast,
      ColorVisionMode.protanopiaDeuteranopia => Icons.visibility,
      ColorVisionMode.tritanopia => Icons.palette,
      ColorVisionMode.achromatopsia => Icons.gradient,
    };
  }

  /// Maps a [SyncStatus] to an iconographic lifecycle indicator.
  static IconData iconForSyncStatus(SyncStatus status) {
    return switch (status) {
      SyncStatus.pendingLocal => Icons.schedule,
      SyncStatus.sharedP2p => Icons.wifi_tethering,
      SyncStatus.syncedCloud => Icons.cloud_done,
      SyncStatus.rejectedByAudit => Icons.gpp_bad,
    };
  }

  /// Maps a controller UI warning code to an icon.
  static IconData iconForWarningCode(String code) {
    return switch (code) {
      'GNSS_DISABLED' => Icons.location_off,
      'GNSS_DENIED' => Icons.gps_off,
      'SYNC_ERROR' => Icons.cloud_off,
      'P2P_ERROR' => Icons.portable_wifi_off,
      _ => Icons.warning_amber,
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

/// Shared high-contrast floating HUD surface matching [AccessibilityPalette].
class HighContrastSurfaceCard extends StatelessWidget {
  final AccessibilityPalette palette;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? borderColorOverride;
  final Widget child;

  const HighContrastSurfaceCard({
    super.key,
    required this.palette,
    this.padding = const EdgeInsets.all(8),
    this.borderRadius = 18,
    this.borderColorOverride,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final background = Color(palette.backgroundHex);
    final foreground = Color(palette.foregroundHex);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background.withAlpha(242),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColorOverride ?? foreground,
          width: palette.usesPatternCue ? 3.0 : 2.0,
        ),
        boxShadow: [
          BoxShadow(
            color: foreground.withAlpha(48),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }
}

/// Draws diagonal stripes (Category B) or cross-hatching (Category C) so state
/// remains unambiguous without relying on color perception.
class DiagonalPatternPainter extends CustomPainter {
  final Color stripeColor;
  final bool crossHatch;
  final double spacing;
  final double strokeWidth;

  const DiagonalPatternPainter({
    required this.stripeColor,
    this.crossHatch = false,
    this.spacing = 7.0,
    this.strokeWidth = 1.6,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = stripeColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    for (double x = -size.height; x < size.width + size.height; x += spacing) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
      if (crossHatch) {
        canvas.drawLine(
          Offset(x, 0),
          Offset(x + size.height, size.height),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant DiagonalPatternPainter oldDelegate) {
    return oldDelegate.stripeColor != stripeColor ||
        oldDelegate.crossHatch != crossHatch ||
        oldDelegate.spacing != spacing ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// High-contrast geometric badge displaying an icon paired with category shape,
/// pattern hatching (for Achromatopsia / Cat B & C), and border-thickness cues.
class PictogramBadge extends StatelessWidget {
  /// Icon displayed at the center of the badge.
  final IconData icon;

  /// Route accessibility category determining fill color, shape, pattern, and
  /// border thickness.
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
    final iconColor = MasMobilidadTheme.contrastOn(fillColor);
    final showPattern =
        category != RouteCategory.categoryA && palette.usesPatternCue;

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
        child: ClipPath(
          clipper: ShapeBorderClipper(shape: shape),
          child: CustomPaint(
            painter: showPattern
                ? DiagonalPatternPainter(
                    stripeColor: iconColor.withAlpha(64),
                    crossHatch: category == RouteCategory.categoryC,
                  )
                : null,
            child: Center(
              child: DecoratedBox(
                decoration: showPattern
                    ? BoxDecoration(
                        color: fillColor.withAlpha(220),
                        shape: BoxShape.circle,
                      )
                    : const BoxDecoration(),
                child: Padding(
                  padding: showPattern
                      ? const EdgeInsets.all(2)
                      : EdgeInsets.zero,
                  child: Icon(
                    icon,
                    size: iconSize,
                    color: iconColor,
                  ),
                ),
              ),
            ),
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

/// Compact icon + numeric-unit pill used inside modal sheets and banners.
class NumericMetricChip extends StatelessWidget {
  final IconData icon;
  final String value;
  final Color color;
  final double iconSize;
  final double fontSize;

  const NumericMetricChip({
    super.key,
    required this.icon,
    required this.value,
    required this.color,
    this.iconSize = 17,
    this.fontSize = 13,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: iconSize, color: color),
        const SizedBox(width: 3),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
