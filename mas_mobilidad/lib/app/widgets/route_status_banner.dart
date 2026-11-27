/// Module: app/widgets/route_status_banner.dart
/// Responsibility: Compact 100% icon-driven route accessibility status banner
///   displaying active [RouteCategory], numeric confidence/payload size,
///   attribute pictograms, first segment alert, detour warning cue for
///   Category C routes, and modal [RouteAlertsSheet] with detail inspection.
/// +Movilidad Spec Alignment:
///   - Section 3, 4, 5 & 6: Displays `< 15 KB` [RouteAccessibilityPayload] state
///     and community barrier confirmations without verbose text labels.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:mas_mobilidad/backend/backend.dart';

import '../app_controller.dart';
import 'barrier_detail_sheet.dart';
import 'pictogram_badge.dart';
import 'route_selector_sheet.dart';

/// Top-center compact high-contrast banner summarizing the active route
/// accessibility payload and opening [RouteAlertsSheet] on tap.
class RouteStatusBanner extends StatelessWidget {
  /// Application controller providing active payload and barrier reports.
  final AppController controller;

  /// Creates a [RouteStatusBanner] bound to [controller].
  const RouteStatusBanner({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final palette = controller.palette;
    final payload = controller.activeRoutePayload;
    final foreground = Color(palette.foregroundHex);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('route_status_banner'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => _openAlertsSheet(context),
        child: HighContrastSurfaceCard(
          palette: palette,
          borderColorOverride: payload == null
              ? null
              : PictogramIconMapper.colorForCategory(payload.category, palette),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: payload == null
              ? PictogramBadge(
                  icon: Icons.check_circle,
                  category: RouteCategory.categoryA,
                  palette: palette,
                  size: 34,
                  iconSize: 18,
                )
              : _buildPayloadRow(payload, palette, foreground),
        ),
      ),
    );
  }

  Widget _buildPayloadRow(
    RouteAccessibilityPayload payload,
    AccessibilityPalette palette,
    Color foreground,
  ) {
    final confidencePct = '${(payload.confidenceScore * 100).round()}%';
    final payloadKb = '${(payload.utf8ByteSize / 1024).toStringAsFixed(1)} KB';
    final attributes = payload.routeAttributeIconCodes.take(3).toList();
    final firstAlert =
        payload.segmentAlerts.isNotEmpty ? payload.segmentAlerts.first : null;
    final isBlocked = payload.category == RouteCategory.categoryC;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PictogramBadge(
            icon: PictogramIconMapper.iconForCode(payload.routeStatusIconCode),
            category: payload.category,
            palette: palette,
            size: 34,
            iconSize: 18,
          ),
          const SizedBox(width: 8),
          _NumericTag(
            value: confidencePct,
            color: foreground,
          ),
          const SizedBox(width: 6),
          _NumericTag(
            value: payloadKb,
            color: foreground,
          ),
          if (isBlocked) ...[
            _VerticalDividerLine(color: foreground),
            Icon(
              PictogramIconMapper.iconForCode(
                PictogramCatalog.iconDesvioAlternativo,
              ),
              size: 20,
              color: Color(palette.blockedHex),
            ),
          ],
          if (attributes.isNotEmpty) ...[
            _VerticalDividerLine(color: foreground),
            for (final attrCode in attributes) ...[
              Icon(
                PictogramIconMapper.iconForCode(attrCode),
                size: 18,
                color: Color(palette.optimalHex),
              ),
              const SizedBox(width: 4),
            ],
          ],
          if (firstAlert != null) ...[
            _VerticalDividerLine(color: foreground),
            PictogramBadge(
              icon: PictogramIconMapper.iconForCode(firstAlert.barrierIconCode),
              category: PictogramIconMapper.categoryForSeverity(
                firstAlert.severityIconCode,
              ),
              palette: palette,
              size: 28,
              iconSize: 15,
            ),
            const SizedBox(width: 4),
            Icon(
              PictogramIconMapper.iconForCode(firstAlert.maneuverIconCode),
              size: 18,
              color: foreground,
            ),
            const SizedBox(width: 4),
            _NumericTag(
              value: '${firstAlert.distanceMeters.round()}m',
              color: foreground,
            ),
            const SizedBox(width: 4),
            _NumericTag(
              value: '${firstAlert.clearanceWidthMeters.toStringAsFixed(1)}m',
              color: foreground,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openAlertsSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RouteAlertsSheet(controller: controller),
    );
  }
}

/// Modal bottom sheet listing all active [BarrierReport] entries for the
/// current route with compact numeric metrics, route switch / navigation
/// shortcuts, and `+1` confirmation buttons.
class RouteAlertsSheet extends StatelessWidget {
  /// Application controller supplying reports and confirmation mutations.
  final AppController controller;

  /// Creates a [RouteAlertsSheet] bound to [controller].
  const RouteAlertsSheet({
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
        final reports = controller.routeReports;

        return SafeArea(
          child: Container(
            key: const Key('route_alerts_sheet'),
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
                _SheetHeaderRow(
                  leadingIcon: Icons.report,
                  count: reports.length,
                  palette: palette,
                  onSwitchRoute: () {
                    Navigator.of(context).pop();
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) =>
                          RouteSelectorSheet(controller: controller),
                    );
                  },
                  onToggleNavigation: () {
                    controller.toggleNavigation();
                    Navigator.of(context).pop();
                  },
                  isNavigating: controller.isNavigating,
                  onClose: () => Navigator.of(context).pop(),
                ),
                const SizedBox(height: 12),
                if (reports.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: PictogramBadge(
                      icon: Icons.check_circle,
                      category: RouteCategory.categoryA,
                      palette: palette,
                      size: 56,
                      iconSize: 30,
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: reports.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final report = reports[index];
                        return _BarrierReportTile(
                          report: report,
                          palette: palette,
                          onInspect: () {
                            showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (_) => BarrierDetailSheet(
                                controller: controller,
                                reportId: report.reportId,
                              ),
                            );
                          },
                          onConfirm: () => controller.confirmBarrierReport(
                            report.reportId,
                          ),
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

class _BarrierReportTile extends StatelessWidget {
  final BarrierReport report;
  final AccessibilityPalette palette;
  final VoidCallback onInspect;
  final VoidCallback onConfirm;

  const _BarrierReportTile({
    required this.report,
    required this.palette,
    required this.onInspect,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = Color(palette.foregroundHex);
    final category = PictogramIconMapper.categoryForSeverity(
      report.severityIconCode,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onInspect,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: foreground,
              width: palette.usesPatternCue ? 2.5 : 1.5,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                PictogramBadge(
                  icon: PictogramIconMapper.iconForCode(report.barrierIconCode),
                  category: category,
                  palette: palette,
                  size: 40,
                  iconSize: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      NumericMetricChip(
                        icon: Icons.swap_horiz,
                        value:
                            '${report.estimatedClearanceMeters.toStringAsFixed(1)}m',
                        color: foreground,
                      ),
                      if (report.slopePercent != null)
                        NumericMetricChip(
                          icon: Icons.trending_up,
                          value: '${report.slopePercent!.round()}%',
                          color: foreground,
                        ),
                      if (report.stepHeightCm != null)
                        NumericMetricChip(
                          icon: Icons.stairs,
                          value: '${report.stepHeightCm!.round()}cm',
                          color: foreground,
                        ),
                      NumericMetricChip(
                        icon: Icons.group,
                        value: '${report.confirmationsCount}',
                        color: foreground,
                      ),
                      Icon(
                        PictogramIconMapper.iconForSyncStatus(
                          report.syncStatus,
                        ),
                        size: 18,
                        color: report.syncStatus == SyncStatus.syncedCloud
                            ? Color(palette.optimalHex)
                            : foreground.withAlpha(180),
                      ),
                      if (report.photoEvidence != null)
                        Icon(
                          Icons.photo_camera,
                          size: 20,
                          color: Color(palette.optimalHex),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  key: Key('confirm_report_${report.reportId}'),
                  icon: Icon(
                    Icons.thumb_up_alt_outlined,
                    color: Color(palette.optimalHex),
                    size: 24,
                  ),
                  onPressed: onConfirm,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetHeaderRow extends StatelessWidget {
  final IconData leadingIcon;
  final int count;
  final AccessibilityPalette palette;
  final VoidCallback onSwitchRoute;
  final VoidCallback onToggleNavigation;
  final bool isNavigating;
  final VoidCallback onClose;

  const _SheetHeaderRow({
    required this.leadingIcon,
    required this.count,
    required this.palette,
    required this.onSwitchRoute,
    required this.onToggleNavigation,
    required this.isNavigating,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = Color(palette.foregroundHex);
    final optimal = Color(palette.optimalHex);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(leadingIcon, size: 26, color: foreground),
            const SizedBox(width: 8),
            _NumericTag(value: '$count', color: foreground),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Icon(
                Icons.navigation,
                color: isNavigating ? optimal : foreground,
                size: 24,
              ),
              onPressed: onToggleNavigation,
            ),
            IconButton(
              icon: Icon(Icons.alt_route, color: foreground, size: 24),
              onPressed: onSwitchRoute,
            ),
            IconButton(
              icon: Icon(Icons.close, color: foreground, size: 26),
              onPressed: onClose,
            ),
          ],
        ),
      ],
    );
  }
}

class _NumericTag extends StatelessWidget {
  final String value;
  final Color color;

  const _NumericTag({
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      value,
      style: TextStyle(
        color: color,
        fontSize: 13,
        fontWeight: FontWeight.w800,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

class _VerticalDividerLine extends StatelessWidget {
  final Color color;

  const _VerticalDividerLine({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      width: 2,
      height: 20,
      color: color.withAlpha(64),
    );
  }
}
