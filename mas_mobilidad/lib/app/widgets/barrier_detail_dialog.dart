/// Module: app/widgets/barrier_detail_dialog.dart
/// Responsibility: Full-screen icon-driven popup showing a barrier report's
///   photographic evidence in large format (pinch-to-zoom), its pictograms and
///   numeric measurements, with oversized close and `+1` confirm buttons.
/// +Movilidad Spec Alignment:
///   - Section 4, 5 & 6: Pictogram + numeric-only detail view; large (64dp)
///     touch targets suitable for users with reduced motor precision.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mas_mobilidad/backend/backend.dart';

import '../app_controller.dart';
import 'pictogram_badge.dart';

/// Opens the [BarrierDetailDialog] for [report] with a fade + scale transition.
Future<void> showBarrierDetailDialog({
  required BuildContext context,
  required AppController controller,
  required BarrierReport report,
}) {
  HapticFeedback.selectionClick();
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: report.reportId,
    barrierColor: Colors.black.withAlpha(215),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, _, _) => BarrierDetailDialog(
      controller: controller,
      report: report,
    ),
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Large-format barrier evidence popup with oversized dismiss controls.
class BarrierDetailDialog extends StatelessWidget {
  /// Controller providing the active palette and confirmation mutation.
  final AppController controller;

  /// Barrier report whose evidence and measurements are displayed.
  final BarrierReport report;

  /// Creates a [BarrierDetailDialog] for [report].
  const BarrierDetailDialog({
    super.key,
    required this.controller,
    required this.report,
  });

  @override
  Widget build(BuildContext context) {
    final palette = controller.palette;
    final background = Color(palette.backgroundHex);
    final foreground = Color(palette.foregroundHex);
    final optimal = Color(palette.optimalHex);
    final category = PictogramIconMapper.categoryForSeverity(
      report.severityIconCode,
    );

    void close() => Navigator.of(context).pop();

    return SafeArea(
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            key: const Key('barrier_detail_dialog'),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  PictogramBadge(
                    icon: PictogramIconMapper.iconForCode(
                      report.barrierIconCode,
                    ),
                    category: category,
                    palette: palette,
                    size: 56,
                    iconSize: 30,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _MetricChip(
                          icon: Icons.swap_horiz,
                          value:
                              '${report.estimatedClearanceMeters.toStringAsFixed(1)}m',
                          palette: palette,
                        ),
                        if (report.slopePercent != null)
                          _MetricChip(
                            icon: Icons.trending_up,
                            value: '${report.slopePercent!.round()}%',
                            palette: palette,
                          ),
                        if (report.stepHeightCm != null)
                          _MetricChip(
                            icon: Icons.stairs,
                            value: '${report.stepHeightCm!.round()}cm',
                            palette: palette,
                          ),
                        _MetricChip(
                          icon: Icons.group,
                          value: '${report.confirmationsCount}',
                          palette: palette,
                        ),
                        _MetricChip(
                          icon: _syncIconFor(report.syncStatus),
                          palette: palette,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _RoundIconButton(
                    buttonKey: const Key('barrier_detail_close_top_button'),
                    icon: Icons.close,
                    size: 64,
                    fillColor: background,
                    iconColor: foreground,
                    borderColor: foreground,
                    onPressed: close,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black,
                      border: Border.all(
                        color: background.withAlpha(90),
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: SizedBox.expand(
                      child: _buildPhoto(report.photoEvidence),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _WideIconButton(
                      buttonKey: const Key('barrier_detail_confirm_button'),
                      icon: Icons.thumb_up_alt,
                      value: '+1',
                      fillColor: background,
                      contentColor: optimal,
                      borderColor: optimal,
                      onPressed: () async {
                        HapticFeedback.lightImpact();
                        await controller.confirmBarrierReport(report.reportId);
                        if (context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: _WideIconButton(
                      buttonKey: const Key('barrier_detail_close_button'),
                      icon: Icons.close,
                      fillColor: foreground,
                      contentColor: background,
                      borderColor: foreground,
                      onPressed: close,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhoto(PhotoEvidence? evidence) {
    const placeholder = Center(
      child: Icon(Icons.no_photography, size: 96, color: Colors.white54),
    );
    if (evidence == null) {
      return placeholder;
    }

    Widget? image;
    final bytes = _decodeBase64(evidence.base64Data);
    if (bytes != null) {
      image = Image.memory(
        bytes,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => placeholder,
      );
    } else {
      final path = evidence.localFilePath;
      final file = File(path);
      if (path.isNotEmpty && file.existsSync()) {
        image = Image.file(
          file,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => placeholder,
        );
      }
    }

    if (image == null) {
      return placeholder;
    }
    return InteractiveViewer(
      key: const Key('barrier_detail_photo'),
      minScale: 1.0,
      maxScale: 4.0,
      child: Center(child: image),
    );
  }

  static Uint8List? _decodeBase64(String? data) {
    if (data == null || data.isEmpty) {
      return null;
    }
    try {
      return base64Decode(data);
    } on FormatException {
      return null;
    }
  }

  static IconData _syncIconFor(SyncStatus status) {
    return switch (status) {
      SyncStatus.syncedCloud => Icons.cloud_done,
      SyncStatus.sharedP2p => Icons.wifi_tethering,
      SyncStatus.rejectedByAudit => Icons.cloud_off,
      _ => Icons.cloud_upload,
    };
  }
}

class _MetricChip extends StatelessWidget {
  final IconData icon;
  final String? value;
  final AccessibilityPalette palette;

  const _MetricChip({
    required this.icon,
    this.value,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final background = Color(palette.backgroundHex);
    final foreground = Color(palette.foregroundHex);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: foreground,
          width: palette.usesPatternCue ? 2.5 : 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: foreground),
            if (value != null) ...[
              const SizedBox(width: 6),
              Text(
                value!,
                style: TextStyle(
                  color: foreground,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  final Key buttonKey;
  final IconData icon;
  final double size;
  final Color fillColor;
  final Color iconColor;
  final Color borderColor;
  final VoidCallback onPressed;

  const _RoundIconButton({
    required this.buttonKey,
    required this.icon,
    required this.size,
    required this.fillColor,
    required this.iconColor,
    required this.borderColor,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: fillColor,
      shape: CircleBorder(side: BorderSide(color: borderColor, width: 2.5)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: buttonKey,
        onTap: onPressed,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * 0.55, color: iconColor),
        ),
      ),
    );
  }
}

class _WideIconButton extends StatelessWidget {
  final Key buttonKey;
  final IconData icon;
  final String? value;
  final Color fillColor;
  final Color contentColor;
  final Color borderColor;
  final VoidCallback onPressed;

  const _WideIconButton({
    required this.buttonKey,
    required this.icon,
    this.value,
    required this.fillColor,
    required this.contentColor,
    required this.borderColor,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: fillColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borderColor, width: 2.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: buttonKey,
        onTap: onPressed,
        child: SizedBox(
          height: 68,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 36, color: contentColor),
              if (value != null) ...[
                const SizedBox(width: 8),
                Text(
                  value!,
                  style: TextStyle(
                    color: contentColor,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
