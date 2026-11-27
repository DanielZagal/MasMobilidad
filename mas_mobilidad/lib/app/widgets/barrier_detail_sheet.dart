/// Module: app/widgets/barrier_detail_sheet.dart
/// Responsibility: 100% icon-driven modal sheet showing full barrier telemetry,
///   severity shape/pattern badge, WebP evidence integrity indicator, sync
///   lifecycle status, and community `+1` confirmation action.
/// +Movilidad Spec Alignment:
///   - Section 2, 4, 5 & 6: Displays barrier metrics, WebP evidence metadata,
///     and community confirmation without prose text.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:mas_mobilidad/backend/backend.dart';

import '../app_controller.dart';
import 'pictogram_badge.dart';

/// Modal bottom sheet inspecting a selected [BarrierReport].
class BarrierDetailSheet extends StatelessWidget {
  final AppController controller;
  final String reportId;

  const BarrierDetailSheet({
    super.key,
    required this.controller,
    required this.reportId,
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
        final report = controller.routeReports
            .where((r) => r.reportId == reportId)
            .firstOrNull;

        if (report == null) {
          return const SizedBox.shrink();
        }

        final category = PictogramIconMapper.categoryForSeverity(
          report.severityIconCode,
        );

        return SafeArea(
          child: Container(
            key: const Key('barrier_detail_sheet'),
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
                        PictogramBadge(
                          icon: PictogramIconMapper.iconForCode(
                            report.barrierIconCode,
                          ),
                          category: category,
                          palette: palette,
                          size: 46,
                          iconSize: 24,
                        ),
                        const SizedBox(width: 10),
                        Icon(
                          PictogramIconMapper.iconForProfile(report.profile),
                          size: 24,
                          color: foreground,
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          PictogramIconMapper.iconForSyncStatus(
                            report.syncStatus,
                          ),
                          size: 22,
                          color: report.syncStatus == SyncStatus.syncedCloud
                              ? optimal
                              : foreground,
                        ),
                      ],
                    ),
                    IconButton(
                      icon: Icon(Icons.close, size: 26, color: foreground),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    _DetailMetricBox(
                      icon: Icons.swap_horiz,
                      value:
                          '${report.estimatedClearanceMeters.toStringAsFixed(1)}m',
                      palette: palette,
                    ),
                    if (report.slopePercent != null)
                      _DetailMetricBox(
                        icon: Icons.trending_up,
                        value: '${report.slopePercent!.round()}%',
                        palette: palette,
                      ),
                    if (report.stepHeightCm != null)
                      _DetailMetricBox(
                        icon: Icons.stairs,
                        value: '${report.stepHeightCm!.round()}cm',
                        palette: palette,
                      ),
                    _DetailMetricBox(
                      icon: Icons.group,
                      value: '${report.confirmationsCount}',
                      palette: palette,
                    ),
                    if (report.photoEvidence != null)
                      _DetailMetricBox(
                        icon: Icons.photo_camera,
                        value: '${report.photoEvidence!.byteSize}B',
                        palette: palette,
                        iconColor: optimal,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: optimal.withAlpha(28),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: optimal,
                        width: palette.usesPatternCue ? 3.5 : 2.5,
                      ),
                    ),
                    child: IconButton(
                      key: Key('detail_confirm_report_${report.reportId}'),
                      icon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.thumb_up_alt_outlined,
                            color: optimal,
                            size: 28,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '+1',
                            style: TextStyle(
                              color: foreground,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      onPressed: () => controller.confirmBarrierReport(
                        report.reportId,
                      ),
                    ),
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

class _DetailMetricBox extends StatelessWidget {
  final IconData icon;
  final String value;
  final AccessibilityPalette palette;
  final Color? iconColor;

  const _DetailMetricBox({
    required this.icon,
    required this.value,
    required this.palette,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = Color(palette.foregroundHex);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: foreground.withAlpha(160),
          width: palette.usesPatternCue ? 2.5 : 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: NumericMetricChip(
          icon: icon,
          value: value,
          color: iconColor ?? foreground,
          iconSize: 20,
          fontSize: 14,
        ),
      ),
    );
  }
}
