/// Module: app/widgets/navigation_hud.dart
/// Responsibility: 100% icon-driven active pedestrian navigation HUD banner
///   showing directional maneuver pictograms, obstacle severity badge, distance
///   and clearance metrics, and step navigation controls.
/// +Movilidad Spec Alignment:
///   - Section 1, 3 & 4: Replaces verbose turn-by-turn text and TTS with
///     high-contrast universal maneuver arrows, shapes, and numeric distances.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:mas_mobilidad/backend/backend.dart';

import '../app_controller.dart';
import 'pictogram_badge.dart';

/// Prominent iconographic turn-by-turn navigation card shown while
/// [AppController.isNavigating] is `true`.
class NavigationBanner extends StatelessWidget {
  final AppController controller;

  const NavigationBanner({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final palette = controller.palette;
    final foreground = Color(palette.foregroundHex);
    final payload = controller.activeRoutePayload;
    final category = payload?.category ?? RouteCategory.categoryA;
    final alerts = payload?.segmentAlerts ?? const <SegmentAlert>[];
    final activeAlert = controller.activeNavigationAlert;
    final maneuverCode = controller.activeNavigationManeuverCode;

    return HighContrastSurfaceCard(
      key: const Key('navigation_banner'),
      palette: palette,
      borderColorOverride: PictogramIconMapper.colorForCategory(
        category,
        palette,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PictogramBadge(
              icon: PictogramIconMapper.iconForCode(maneuverCode),
              category: category,
              palette: palette,
              size: 46,
              iconSize: 26,
            ),
            const SizedBox(width: 10),
            if (activeAlert != null) ...[
              PictogramBadge(
                icon: PictogramIconMapper.iconForCode(
                  activeAlert.barrierIconCode,
                ),
                category: PictogramIconMapper.categoryForSeverity(
                  activeAlert.severityIconCode,
                ),
                palette: palette,
                size: 36,
                iconSize: 19,
              ),
              const SizedBox(width: 8),
              NumericMetricChip(
                icon: Icons.straighten,
                value: '${activeAlert.distanceMeters.round()}m',
                color: foreground,
                fontSize: 14,
              ),
              const SizedBox(width: 8),
              NumericMetricChip(
                icon: Icons.swap_horiz,
                value: '${activeAlert.clearanceWidthMeters.toStringAsFixed(1)}m',
                color: foreground,
                fontSize: 14,
              ),
            ] else
              Icon(
                PictogramIconMapper.iconForCode(
                  PictogramCatalog.iconCruceSeguro,
                ),
                size: 26,
                color: Color(palette.optimalHex),
              ),
            if (alerts.length > 1) ...[
              const SizedBox(width: 6),
              IconButton(
                key: const Key('nav_prev_step_button'),
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.chevron_left, color: foreground, size: 24),
                onPressed: controller.activeAlertStepIndex > 0
                    ? controller.previousNavigationStep
                    : null,
              ),
              Text(
                '${controller.activeAlertStepIndex + 1}/${alerts.length}',
                style: TextStyle(
                  color: foreground,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              IconButton(
                key: const Key('nav_next_step_button'),
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.chevron_right, color: foreground, size: 24),
                onPressed: controller.activeAlertStepIndex + 1 < alerts.length
                    ? controller.nextNavigationStep
                    : null,
              ),
            ],
            const SizedBox(width: 4),
            IconButton(
              key: const Key('stop_navigation_button'),
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.close_fullscreen,
                color: Color(palette.blockedHex),
                size: 22,
              ),
              onPressed: controller.toggleNavigation,
            ),
          ],
        ),
      ),
    );
  }
}
