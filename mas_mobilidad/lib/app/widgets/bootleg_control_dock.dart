/// Module: app/widgets/bootleg_control_dock.dart
/// Responsibility: High-contrast 100% icon-driven bottom control dock and
///   modal [DiagnosticsSheet] exposing barrier reporting, active navigation,
///   GNSS trace recording, P2P Nearby sync with incoming notifications, async
///   Gemini audit sync, offline PMTiles pack counts, and live counters.
/// +Movilidad Spec Alignment:
///   - Section 2, 3, 4 & 5: Pure iconographic controls with numeric-only
///     diagnostic counters and zero verbose text labels.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:mas_mobilidad/backend/backend.dart';
import 'package:mas_mobilidad/platform/map/map_platform.dart';
import 'package:mas_mobilidad/platform/offline/offline_platform.dart';

import '../app_controller.dart';
import '../app_theme.dart';
import 'barrier_report_sheet.dart';
import 'pictogram_badge.dart';
import 'route_selector_sheet.dart';

/// Bottom high-contrast pill hosting the core +Movilidad operational triggers.
class BootlegControlDock extends StatelessWidget {
  /// Application controller executing reporting, navigation, GNSS, P2P, and
  /// sync actions.
  final AppController controller;

  /// Creates a [BootlegControlDock] bound to [controller].
  const BootlegControlDock({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final palette = controller.palette;
    final foreground = Color(palette.foregroundHex);
    final optimal = Color(palette.optimalHex);
    final blocked = Color(palette.blockedHex);
    final pendingTotal =
        controller.pendingReportsCount + controller.unsyncedTracesCount;

    return HighContrastSurfaceCard(
      key: const Key('bootleg_control_dock'),
      palette: palette,
      borderRadius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const Key('toggle_navigation_button'),
              icon: Icon(
                Icons.navigation,
                color: controller.isNavigating ? optimal : foreground,
                size: 26,
              ),
              onPressed: controller.toggleNavigation,
            ),
            IconButton(
              key: const Key('open_routes_sheet_button'),
              icon: Icon(Icons.alt_route, color: foreground, size: 26),
              onPressed: () => _openRoutesSheet(context),
            ),
            IconButton(
              key: const Key('open_report_sheet_button'),
              icon: Icon(Icons.add_alert, color: foreground, size: 26),
              onPressed: () => _openReportSheet(context),
            ),
            IconButton(
              key: const Key('toggle_trace_button'),
              icon: Icon(
                controller.isRecordingTrace
                    ? Icons.stop_circle
                    : Icons.fiber_manual_record,
                color: controller.isRecordingTrace ? blocked : foreground,
                size: 26,
              ),
              onPressed: controller.toggleTraceRecording,
            ),
            _P2pDockButton(
              isActive: controller.isP2pActive,
              newlyReceivedCount: controller.p2pNewlyReceivedCount,
              palette: palette,
              onPressed: () {
                controller.acknowledgeP2pUpdates();
                controller.toggleP2p();
              },
            ),
            _SyncDockButton(
              isSyncing: controller.isSyncing,
              pendingCount: pendingTotal,
              hasSyncError: controller.lastSyncSummary?.hasErrors ?? false,
              palette: palette,
              onPressed: controller.isSyncing ? null : controller.runAsyncSync,
            ),
            IconButton(
              key: const Key('open_diagnostics_button'),
              icon: Icon(Icons.tune, color: foreground, size: 26),
              onPressed: () => _openDiagnosticsSheet(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openRoutesSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RouteSelectorSheet(controller: controller),
    );
  }

  Future<void> _openReportSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BarrierReportSheet(controller: controller),
    );
  }

  Future<void> _openDiagnosticsSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DiagnosticsSheet(controller: controller),
    );
  }
}

class _P2pDockButton extends StatelessWidget {
  final bool isActive;
  final int newlyReceivedCount;
  final AccessibilityPalette palette;
  final VoidCallback onPressed;

  const _P2pDockButton({
    required this.isActive,
    required this.newlyReceivedCount,
    required this.palette,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = Color(palette.foregroundHex);
    final optimal = Color(palette.optimalHex);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          key: const Key('toggle_p2p_button'),
          icon: Icon(
            Icons.wifi_tethering,
            color: isActive ? optimal : foreground,
            size: 26,
          ),
          onPressed: onPressed,
        ),
        if (newlyReceivedCount > 0)
          Positioned(
            right: 4,
            top: 4,
            child: IgnorePointer(
              child: _CountPillBadge(
                count: newlyReceivedCount,
                fillColor: optimal,
                borderColor: foreground,
              ),
            ),
          ),
      ],
    );
  }
}

class _SyncDockButton extends StatelessWidget {
  final bool isSyncing;
  final int pendingCount;
  final bool hasSyncError;
  final AccessibilityPalette palette;
  final VoidCallback? onPressed;

  const _SyncDockButton({
    required this.isSyncing,
    required this.pendingCount,
    required this.hasSyncError,
    required this.palette,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = Color(palette.foregroundHex);
    final caution = Color(palette.cautionHex);
    final blocked = Color(palette.blockedHex);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          key: const Key('run_sync_button'),
          icon: isSyncing
              ? SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: Color(palette.optimalHex),
                  ),
                )
              : Icon(
                  Icons.cloud_sync,
                  color: hasSyncError ? blocked : foreground,
                  size: 26,
                ),
          onPressed: onPressed,
        ),
        if (!isSyncing && pendingCount > 0)
          Positioned(
            right: 4,
            top: 4,
            child: IgnorePointer(
              child: _CountPillBadge(
                count: pendingCount,
                fillColor: caution,
                borderColor: foreground,
              ),
            ),
          ),
      ],
    );
  }
}

class _CountPillBadge extends StatelessWidget {
  final int count;
  final Color fillColor;
  final Color borderColor;

  const _CountPillBadge({
    required this.count,
    required this.fillColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fillColor,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        child: Text(
          '$count',
          style: TextStyle(
            color: MasMobilidadTheme.contrastOn(fillColor),
            fontSize: 10,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

/// Modal bottom sheet rendering icon + numeric system diagnostics and
/// simulation/broadcast action triggers.
class DiagnosticsSheet extends StatelessWidget {
  /// Application controller providing live backend counters and triggers.
  final AppController controller;

  /// Creates a [DiagnosticsSheet] bound to [controller].
  const DiagnosticsSheet({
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
        final blocked = Color(palette.blockedHex);
        final isOfflineMap = controller.activeMapSource?.mode ==
            PmTilesSourceMode.localOfflineFile;
        final p2pStats = controller.p2pStats;
        final syncSummary = controller.lastSyncSummary;

        return SafeArea(
          child: Container(
            key: const Key('diagnostics_sheet'),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.85,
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
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(Icons.tune, size: 28, color: foreground),
                      IconButton(
                        icon: Icon(Icons.close, size: 26, color: foreground),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      _DiagnosticTile(
                        icon: Icons.alt_route,
                        value: '${controller.cachedRoutes.length}',
                        palette: palette,
                      ),
                      _DiagnosticTile(
                        icon: Icons.report,
                        value: '${controller.routeReports.length}',
                        palette: palette,
                      ),
                      _DiagnosticTile(
                        icon: Icons.pending_actions,
                        value: '${controller.pendingReportsCount}',
                        palette: palette,
                      ),
                      _DiagnosticTile(
                        icon: Icons.route,
                        value: '${controller.unsyncedTracesCount}',
                        palette: palette,
                      ),
                      _DiagnosticTile(
                        icon: Icons.wifi_tethering,
                        value: '${controller.p2pConnectedPeersCount}',
                        palette: palette,
                        iconColor:
                            controller.isP2pActive ? optimal : foreground,
                      ),
                      _DiagnosticTile(
                        icon: Icons.upload,
                        value: '${p2pStats?.sentCount ?? 0}',
                        palette: palette,
                      ),
                      _DiagnosticTile(
                        icon: Icons.download,
                        value: '${p2pStats?.receivedAcceptedCount ?? 0}',
                        palette: palette,
                      ),
                      _DiagnosticTile(
                        icon: Icons.block,
                        value: '${p2pStats?.receivedRejectedCount ?? 0}',
                        palette: palette,
                      ),
                      _DiagnosticTile(
                        icon: controller.lastGnssStatus ==
                                GnssReadinessStatus.ready
                            ? Icons.gps_fixed
                            : Icons.gps_off,
                        palette: palette,
                        iconColor: controller.lastGnssStatus ==
                                GnssReadinessStatus.ready
                            ? optimal
                            : blocked,
                      ),
                      _DiagnosticTile(
                        icon: controller.isLiveGemini
                            ? Icons.auto_awesome
                            : Icons.memory,
                        palette: palette,
                        iconColor:
                            controller.isLiveGemini ? optimal : foreground,
                      ),
                      _DiagnosticTile(
                        icon:
                            isOfflineMap ? Icons.offline_pin : Icons.cloud_done,
                        value: '${controller.installedOfflineMapPacks.length}',
                        palette: palette,
                        iconColor: isOfflineMap ? optimal : foreground,
                      ),
                      if (syncSummary != null)
                        _DiagnosticTile(
                          icon: syncSummary.hasErrors
                              ? Icons.cloud_off
                              : Icons.cloud_upload,
                          value: '${syncSummary.routesAudited}',
                          palette: palette,
                          iconColor: syncSummary.hasErrors ? blocked : optimal,
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: foreground,
                            width: palette.usesPatternCue ? 3.0 : 2.0,
                          ),
                        ),
                        child: IconButton(
                          key: const Key('simulate_anomaly_button'),
                          icon: Icon(
                            Icons.bug_report,
                            color: Color(palette.cautionHex),
                            size: 28,
                          ),
                          onPressed: controller.recordSimulatedAnomalyTrace,
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: foreground,
                            width: palette.usesPatternCue ? 3.0 : 2.0,
                          ),
                        ),
                        child: IconButton(
                          key: const Key('broadcast_p2p_modal_button'),
                          icon: Icon(
                            Icons.sensors,
                            color: optimal,
                            size: 28,
                          ),
                          onPressed: controller.broadcastActiveRouteP2p,
                        ),
                      ),
                    ],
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

class _DiagnosticTile extends StatelessWidget {
  final IconData icon;
  final String? value;
  final AccessibilityPalette palette;
  final Color? iconColor;

  const _DiagnosticTile({
    required this.icon,
    this.value,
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
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: iconColor ?? foreground),
            if (value != null) ...[
              const SizedBox(width: 6),
              Text(
                value!,
                style: TextStyle(
                  color: foreground,
                  fontSize: 14,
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
