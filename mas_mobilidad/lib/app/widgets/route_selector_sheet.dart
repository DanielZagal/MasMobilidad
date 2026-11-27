/// Module: app/widgets/route_selector_sheet.dart
/// Responsibility: 100% icon-driven modal sheet comparing pedestrian routes
///   sorted by accessibility category (Cat A optimal first, Cat B caution, Cat C
///   visually degraded with alternative detour cue).
/// +Movilidad Spec Alignment:
///   - Section 3, 4 & 6: Degrades Category C routes and highlights Category A/B
///     alternatives for the active [MobilityProfile].
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:mas_mobilidad/backend/backend.dart';

import '../app_controller.dart';
import 'pictogram_badge.dart';

/// Modal bottom sheet displaying ranked pedestrian route alternatives.
class RouteSelectorSheet extends StatelessWidget {
  final AppController controller;

  const RouteSelectorSheet({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final palette = controller.palette;
        final background = Color(palette.backgroundHex);
        final foreground = Color(palette.foregroundHex);
        final alternatives = controller.sortedRouteAlternatives;

        return SafeArea(
          child: Container(
            key: const Key('route_selector_sheet'),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.80,
            ),
            decoration: BoxDecoration(
              color: background,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border.all(
                color: foreground,
                width: palette.usesPatternCue ? 3.5 : 2.5,
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.alt_route, size: 26, color: foreground),
                        const SizedBox(width: 8),
                        NumericMetricChip(
                          icon: PictogramIconMapper.iconForProfile(
                            controller.mobilityProfile,
                          ),
                          value: '${alternatives.length}',
                          color: foreground,
                          iconSize: 20,
                        ),
                      ],
                    ),
                    IconButton(
                      icon: Icon(Icons.close, size: 26, color: foreground),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: alternatives.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final payload = alternatives[index];
                      final isSelected =
                          payload.routeId == controller.activeRouteId;
                      return _RouteAlternativeTile(
                        payload: payload,
                        isSelected: isSelected,
                        palette: palette,
                        onTap: () async {
                          await controller.selectRoute(payload.routeId);
                          if (context.mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RouteAlternativeTile extends StatelessWidget {
  final RouteAccessibilityPayload payload;
  final bool isSelected;
  final AccessibilityPalette palette;
  final VoidCallback onTap;

  const _RouteAlternativeTile({
    required this.payload,
    required this.isSelected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = Color(palette.foregroundHex);
    final categoryColor = PictogramIconMapper.colorForCategory(
      payload.category,
      palette,
    );
    final isBlocked = payload.category == RouteCategory.categoryC;
    final confidencePct = '${(payload.confidenceScore * 100).round()}%';
    final kb = '${(payload.utf8ByteSize / 1024).toStringAsFixed(1)} KB';

    return Semantics(
      button: true,
      selected: isSelected,
      label: payload.routeId,
      child: Opacity(
        opacity: isBlocked && !isSelected ? 0.72 : 1.0,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: Key('route_choice_${payload.routeId}'),
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: isSelected
                    ? categoryColor.withAlpha(32)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected ? categoryColor : foreground.withAlpha(150),
                  width: isSelected ? (palette.usesPatternCue ? 4.0 : 3.0) : 1.5,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    PictogramBadge(
                      icon: PictogramIconMapper.iconForCode(
                        payload.routeStatusIconCode,
                      ),
                      category: payload.category,
                      palette: palette,
                      size: 42,
                      iconSize: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          NumericMetricChip(
                            icon: Icons.verified,
                            value: confidencePct,
                            color: foreground,
                          ),
                          NumericMetricChip(
                            icon: Icons.data_usage,
                            value: kb,
                            color: foreground,
                          ),
                          NumericMetricChip(
                            icon: Icons.report_problem,
                            value: '${payload.segmentAlerts.length}',
                            color: foreground,
                          ),
                          for (final attrCode
                              in payload.routeAttributeIconCodes.take(3))
                            Icon(
                              PictogramIconMapper.iconForCode(attrCode),
                              size: 18,
                              color: Color(palette.optimalHex),
                            ),
                          if (isBlocked)
                            Icon(
                              PictogramIconMapper.iconForCode(
                                PictogramCatalog.iconDesvioAlternativo,
                              ),
                              size: 20,
                              color: Color(palette.blockedHex),
                            ),
                        ],
                      ),
                    ),
                    if (isSelected)
                      Icon(
                        Icons.navigation,
                        size: 22,
                        color: categoryColor,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
