/// Module: app/widgets/profile_palette_sheet.dart
/// Responsibility: 100% icon-driven modal sheet allowing explicit selection
///   of the 4 [MobilityProfile]s (with physical clearance/slope/step metrics)
///   and the 4 colorblind-safe [ColorVisionMode] palettes (with shape + hatch
///   previews).
/// +Movilidad Spec Alignment:
///   - Section 3 & 4: Exposes all mobility profile thresholds and colorblind
///     palettes without verbose language-dependent prose.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:mas_mobilidad/backend/backend.dart';

import '../app_controller.dart';
import 'pictogram_badge.dart';

/// Modal bottom sheet for selecting [MobilityProfile] and [ColorVisionMode].
class ProfileAndPaletteSheet extends StatelessWidget {
  final AppController controller;

  const ProfileAndPaletteSheet({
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
        final optimal = Color(palette.optimalHex);

        return SafeArea(
          child: Container(
            key: const Key('profile_palette_sheet'),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.86,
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(
                        Icons.accessibility_new,
                        size: 28,
                        color: foreground,
                      ),
                      IconButton(
                        icon: Icon(Icons.close, size: 26, color: foreground),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (final profile in MobilityProfile.values) ...[
                    _ProfileOptionCard(
                      profile: profile,
                      selected: controller.mobilityProfile == profile,
                      palette: palette,
                      accentColor: optimal,
                      onTap: () => controller.selectMobilityProfile(profile),
                    ),
                    const SizedBox(height: 6),
                  ],
                  const SizedBox(height: 4),
                  Divider(color: foreground.withAlpha(64), thickness: 2),
                  const SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      mainAxisExtent: 72,
                    ),
                    itemCount: ColorVisionMode.values.length,
                    itemBuilder: (context, index) {
                      final mode = ColorVisionMode.values[index];
                      return _PaletteOptionCard(
                        mode: mode,
                        selected: controller.colorVisionMode == mode,
                        activePalette: palette,
                        onTap: () => controller.selectColorVisionMode(mode),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ProfileOptionCard extends StatelessWidget {
  final MobilityProfile profile;
  final bool selected;
  final AccessibilityPalette palette;
  final Color accentColor;
  final VoidCallback onTap;

  const _ProfileOptionCard({
    required this.profile,
    required this.selected,
    required this.palette,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = Color(palette.foregroundHex);
    return Semantics(
      button: true,
      selected: selected,
      label: profile.wireCode,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('select_profile_${profile.wireCode}'),
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? accentColor.withAlpha(32) : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? accentColor : foreground.withAlpha(150),
                width: selected ? (palette.usesPatternCue ? 4.0 : 3.0) : 1.5,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  PictogramBadge(
                    icon: PictogramIconMapper.iconForProfile(profile),
                    category: selected
                        ? RouteCategory.categoryA
                        : RouteCategory.categoryB,
                    palette: palette,
                    size: 36,
                    iconSize: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        NumericMetricChip(
                          icon: Icons.swap_horiz,
                          value: '${profile.minClearanceMeters.toStringAsFixed(2)}m',
                          color: foreground,
                        ),
                        NumericMetricChip(
                          icon: Icons.trending_up,
                          value: '${profile.maxComfortableSlopePercent.round()}%',
                          color: foreground,
                        ),
                        NumericMetricChip(
                          icon: Icons.stairs,
                          value: '${profile.maxStepHeightCm.round()}cm',
                          color: foreground,
                        ),
                        if (profile.requiresContinuousRamps)
                          Icon(
                            Icons.ramp_right,
                            size: 18,
                            color: accentColor,
                          ),
                      ],
                    ),
                  ),
                  if (selected)
                    Icon(Icons.check_circle, size: 24, color: accentColor),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PaletteOptionCard extends StatelessWidget {
  final ColorVisionMode mode;
  final bool selected;
  final AccessibilityPalette activePalette;
  final VoidCallback onTap;

  const _PaletteOptionCard({
    required this.mode,
    required this.selected,
    required this.activePalette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final previewPalette = AccessibilityPalette.forMode(mode);
    final foreground = Color(activePalette.foregroundHex);
    final accent = Color(activePalette.optimalHex);

    return Semantics(
      button: true,
      selected: selected,
      label: mode.name,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('select_palette_${mode.name}'),
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? accent.withAlpha(32) : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? accent : foreground.withAlpha(150),
                width: selected ? (activePalette.usesPatternCue ? 4.0 : 3.0) : 1.5,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(
                        PictogramIconMapper.iconForColorVisionMode(mode),
                        size: 18,
                        color: foreground,
                      ),
                      if (selected)
                        Icon(Icons.check, size: 18, color: accent),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      PictogramBadge(
                        icon: Icons.check,
                        category: RouteCategory.categoryA,
                        palette: previewPalette,
                        size: 24,
                        iconSize: 13,
                      ),
                      PictogramBadge(
                        icon: Icons.priority_high,
                        category: RouteCategory.categoryB,
                        palette: previewPalette,
                        size: 24,
                        iconSize: 13,
                      ),
                      PictogramBadge(
                        icon: Icons.dangerous,
                        category: RouteCategory.categoryC,
                        palette: previewPalette,
                        size: 24,
                        iconSize: 13,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
