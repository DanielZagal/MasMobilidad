/// Module: app/widgets/bootleg_control_dock.dart
/// Responsibility: High-contrast 100% icon-driven bottom control dock and
///   modal [DiagnosticsSheet] exposing barrier reporting, GNSS trace
///   recording, P2P Nearby sync, async Gemini audit sync, and live counters.
/// +Movilidad Spec Alignment:
///   - Section 2, 3, 4 & 5: Pure iconographic controls with numeric-only
///     diagnostic counters and zero verbose text labels.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mas_mobilidad/backend/backend.dart';
import 'package:mas_mobilidad/platform/map/map_platform.dart';

import '../app_controller.dart';
import 'barrier_report_sheet.dart';
import 'sheet_drag_handle.dart';

/// Bottom high-contrast pill hosting the 5 core +Movilidad operational triggers.
class BootlegControlDock extends StatelessWidget {
  /// Application controller executing reporting, GNSS, P2P, and sync actions.
  final AppController controller;

  /// Optional callback starting draggable map pin placement before opening
  /// [BarrierReportSheet].
  final VoidCallback? onRequestPinPlacement;

  /// Creates a [BootlegControlDock] bound to [controller].
  const BootlegControlDock({
    super.key,
    required this.controller,
    this.onRequestPinPlacement,
  });

  @override
  Widget build(BuildContext context) {
    final palette = controller.palette;
    final background = Color(palette.backgroundHex);
    final foreground = Color(palette.foregroundHex);
    final optimal = Color(palette.optimalHex);
    final blocked = Color(palette.blockedHex);
    final pendingTotal =
        controller.pendingReportsCount + controller.unsyncedTracesCount;

    return DecoratedBox(
      key: const Key('bootleg_control_dock'),
      decoration: BoxDecoration(
        color: background.withAlpha(245),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: foreground,
          width: palette.usesPatternCue ? 3.0 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: foreground.withAlpha(36),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: foreground.withAlpha(18),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const Key('open_report_sheet_button'),
              icon: Icon(Icons.add_alert, color: foreground, size: 26),
              onPressed: () {
                if (onRequestPinPlacement != null) {
                  onRequestPinPlacement!();
                } else {
                  HapticFeedback.heavyImpact();
                  _openReportSheet(context);
                }
              },
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: controller.isRecordingTrace
                    ? blocked.withAlpha(32)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: IconButton(
                key: const Key('toggle_trace_button'),
                icon: Icon(
                  controller.isRecordingTrace
                      ? Icons.stop_circle
                      : Icons.fiber_manual_record,
                  color: controller.isRecordingTrace ? blocked : foreground,
                  size: 26,
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  controller.toggleTraceRecording();
                },
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: controller.isP2pActive
                    ? optimal.withAlpha(32)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: IconButton(
                key: const Key('toggle_p2p_button'),
                icon: Icon(
                  Icons.wifi_tethering,
                  color: controller.isP2pActive ? optimal : foreground,
                  size: 26,
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  controller.toggleP2p();
                },
              ),
            ),
            _SyncDockButton(
              isSyncing: controller.isSyncing,
              pendingCount: pendingTotal,
              palette: palette,
              onPressed: controller.isSyncing
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      controller.runAsyncSync();
                    },
            ),
            IconButton(
              key: const Key('open_diagnostics_button'),
              icon: Icon(Icons.tune, color: foreground, size: 26),
              onPressed: () {
                HapticFeedback.selectionClick();
                _openDiagnosticsSheet(context);
              },
            ),
          ],
        ),
      ),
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

class _SyncDockButton extends StatelessWidget {
  final bool isSyncing;
  final int pendingCount;
  final AccessibilityPalette palette;
  final VoidCallback? onPressed;

  const _SyncDockButton({
    required this.isSyncing,
    required this.pendingCount,
    required this.palette,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = Color(palette.foregroundHex);
    final caution = Color(palette.cautionHex);
    final badgeTextColor =
        ThemeData.estimateBrightnessForColor(caution) == Brightness.dark
            ? Colors.white
            : Colors.black;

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
              : Icon(Icons.cloud_sync, color: foreground, size: 26),
          onPressed: onPressed,
        ),
        if (!isSyncing && pendingCount > 0)
          Positioned(
            right: 4,
            top: 4,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: caution,
                  shape: BoxShape.circle,
                  border: Border.all(color: foreground, width: 1.5),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  child: Text(
                    '$pendingCount',
                    style: TextStyle(
                      color: badgeTextColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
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
        final isOfflineMap = controller.activeMapSource?.mode ==
            PmTilesSourceMode.localOfflineFile;
        final p2pStats = controller.p2pStats;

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
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SheetDragHandle(color: foreground),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(Icons.tune, size: 28, color: foreground),
                      IconButton(
                        icon: Icon(Icons.close, size: 28, color: foreground),
                        style: IconButton.styleFrom(
                          minimumSize: const Size(52, 52),
                        ),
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
                        palette: palette,
                        iconColor: isOfflineMap ? optimal : foreground,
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
