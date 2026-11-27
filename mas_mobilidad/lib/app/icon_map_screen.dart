/// Module: app/icon_map_screen.dart
/// Responsibility: 100% icon-driven MapLibre + PMTiles primary map screen
///   with zero verbose text labels, high-contrast floating controls, active
///   navigation HUD, route status banner, control dock, Category A/B/C route
///   polylines, GeoJSON barrier overlays, map coordinate picking, and
///   camera-preserving style switching.
/// +Movilidad Spec Alignment:
///   - Section 1-6: Icon-only HUD using distinct geometric/icon/pattern cues,
///     colorblind-safe palettes from [AccessibilityPalette], and offline-first
///     route visualization.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:mas_mobilidad/backend/backend.dart';
import 'package:mas_mobilidad/platform/map/map_platform.dart';

import 'app_controller.dart';
import 'app_theme.dart';
import 'map_overlay_geojson.dart';
import 'widgets/barrier_detail_sheet.dart';
import 'widgets/barrier_report_sheet.dart';
import 'widgets/bootleg_control_dock.dart';
import 'widgets/navigation_hud.dart';
import 'widgets/pictogram_badge.dart';
import 'widgets/profile_palette_sheet.dart';
import 'widgets/route_status_banner.dart';

/// Builder signature allowing tests to substitute a lightweight widget for
/// native [MapLibreMap].
typedef MapViewBuilder = Widget Function(
  BuildContext context,
  String styleJson,
  GeoCoordinate center,
  bool locationEnabled,
  void Function(MapLibreMapController) onMapCreated,
);

/// Primary 100% icon-driven map screen for +Movilidad.
class IconMapScreen extends StatefulWidget {
  /// Application state controller supplying map style, GNSS state, and mode
  /// toggles.
  final AppController controller;

  /// Optional custom map builder used by widget tests in place of native
  /// [MapLibreMap].
  final MapViewBuilder? mapBuilder;

  /// Creates an [IconMapScreen] bound to [controller].
  const IconMapScreen({
    super.key,
    required this.controller,
    this.mapBuilder,
  });

  @override
  State<IconMapScreen> createState() => _IconMapScreenState();
}

class _IconMapScreenState extends State<IconMapScreen> {
  MapLibreMapController? _mapController;
  String? _initialNativeStyleJson;
  String? _appliedNativeStyleJson;
  bool _styleLoaded = false;
  bool _overlayLayersAdded = false;
  bool _isSyncingOverlays = false;
  bool _pendingOverlaySync = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(covariant IconMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    super.dispose();
  }

  void _handleControllerChanged() {
    final styleJson = widget.controller.mapStyleJson;
    if (widget.mapBuilder == null &&
        _mapController != null &&
        styleJson != null &&
        styleJson != _appliedNativeStyleJson) {
      _appliedNativeStyleJson = styleJson;
      _styleLoaded = false;
      _overlayLayersAdded = false;
      unawaited(_applyStyleSafely(styleJson));
      return;
    }

    if (_styleLoaded && _mapController != null) {
      unawaited(_syncMapOverlays());
    }
  }

  Future<void> _applyStyleSafely(String styleJson) async {
    try {
      await _mapController?.setStyle(styleJson);
    } on Object catch (_) {
      // Ignore MapLibre platform channel errors during teardown.
    }
  }

  void _handleMapCreated(MapLibreMapController mapController) {
    _mapController = mapController;
  }

  void _handleStyleLoaded() {
    _styleLoaded = true;
    _overlayLayersAdded = false;
    unawaited(_syncMapOverlays());
  }

  Future<void> _syncMapOverlays() async {
    if (_isSyncingOverlays) {
      _pendingOverlaySync = true;
      return;
    }

    final mapController = _mapController;
    if (mapController == null || !_styleLoaded) {
      return;
    }

    _isSyncingOverlays = true;
    try {
      do {
        _pendingOverlaySync = false;
        final palette = widget.controller.palette;
        final strokeHex = MapOverlayGeoJsonBuilder.toCssHex(
          palette.foregroundHex,
        );

        final routeGeoJson = Map<String, dynamic>.from(
          MapOverlayGeoJsonBuilder.buildRouteFeatureCollection(
            corridors: widget.controller.routeCorridors,
            activeRouteId: widget.controller.activeRouteId,
            payloadsByRouteId: widget.controller.routePayloadsById,
            palette: palette,
          ),
        );
        final barrierGeoJson = Map<String, dynamic>.from(
          MapOverlayGeoJsonBuilder.buildBarrierFeatureCollection(
            reports: widget.controller.routeReports,
            payload: widget.controller.activeRoutePayload,
            palette: palette,
          ),
        );
        final pickPinGeoJson = Map<String, dynamic>.from(
          MapOverlayGeoJsonBuilder.buildPickPinFeatureCollection(
            coordinate: widget.controller.pickedReportCoordinate,
            palette: palette,
          ),
        );

        if (!_overlayLayersAdded) {
          await mapController.addGeoJsonSource(
            MapOverlayGeoJsonBuilder.routeSourceId,
            routeGeoJson,
          );
          await mapController.addLineLayer(
            MapOverlayGeoJsonBuilder.routeSourceId,
            MapOverlayGeoJsonBuilder.routeBlockedLayerId,
            const LineLayerProperties(
              lineColor: ['get', 'color'],
              lineWidth: ['get', 'width'],
              lineOpacity: ['get', 'opacity'],
              lineDasharray: [1.5, 2.0],
              lineCap: 'round',
              lineJoin: 'round',
            ),
            filter: [
              '==',
              ['get', 'category'],
              RouteCategory.categoryC.wireCode,
            ],
          );
          await mapController.addLineLayer(
            MapOverlayGeoJsonBuilder.routeSourceId,
            MapOverlayGeoJsonBuilder.routeCautionLayerId,
            const LineLayerProperties(
              lineColor: ['get', 'color'],
              lineWidth: ['get', 'width'],
              lineOpacity: ['get', 'opacity'],
              lineDasharray: [3.5, 2.0],
              lineCap: 'round',
              lineJoin: 'round',
            ),
            filter: [
              '==',
              ['get', 'category'],
              RouteCategory.categoryB.wireCode,
            ],
          );
          await mapController.addLineLayer(
            MapOverlayGeoJsonBuilder.routeSourceId,
            MapOverlayGeoJsonBuilder.routeOptimalLayerId,
            const LineLayerProperties(
              lineColor: ['get', 'color'],
              lineWidth: ['get', 'width'],
              lineOpacity: ['get', 'opacity'],
              lineCap: 'round',
              lineJoin: 'round',
            ),
            filter: [
              '==',
              ['get', 'category'],
              RouteCategory.categoryA.wireCode,
            ],
          );

          await mapController.addGeoJsonSource(
            MapOverlayGeoJsonBuilder.barrierSourceId,
            barrierGeoJson,
          );
          await mapController.addCircleLayer(
            MapOverlayGeoJsonBuilder.barrierSourceId,
            MapOverlayGeoJsonBuilder.barrierHaloLayerId,
            CircleLayerProperties(
              circleRadius: const ['get', 'radius'],
              circleColor: const ['get', 'color'],
              circleStrokeColor: strokeHex,
              circleStrokeWidth: palette.usesPatternCue ? 4.0 : 3.0,
            ),
          );
          await mapController.addCircleLayer(
            MapOverlayGeoJsonBuilder.barrierSourceId,
            MapOverlayGeoJsonBuilder.barrierLayerId,
            CircleLayerProperties(
              circleRadius: 6.0,
              circleColor: strokeHex,
            ),
          );

          await mapController.addGeoJsonSource(
            MapOverlayGeoJsonBuilder.pickPinSourceId,
            pickPinGeoJson,
          );
          await mapController.addCircleLayer(
            MapOverlayGeoJsonBuilder.pickPinSourceId,
            MapOverlayGeoJsonBuilder.pickPinLayerId,
            CircleLayerProperties(
              circleRadius: 12.0,
              circleColor: const ['get', 'color'],
              circleStrokeColor: strokeHex,
              circleStrokeWidth: 3.5,
            ),
          );
          _overlayLayersAdded = true;
        } else {
          await mapController.setGeoJsonSource(
            MapOverlayGeoJsonBuilder.routeSourceId,
            routeGeoJson,
          );
          await mapController.setGeoJsonSource(
            MapOverlayGeoJsonBuilder.barrierSourceId,
            barrierGeoJson,
          );
          await mapController.setGeoJsonSource(
            MapOverlayGeoJsonBuilder.pickPinSourceId,
            pickPinGeoJson,
          );
        }
      } while (_pendingOverlaySync && mounted && _styleLoaded);
    } on Object catch (_) {
      // Ignore MapLibre platform channel errors if style or view is torn down.
    } finally {
      _isSyncingOverlays = false;
    }
  }

  void _handleMapClick(math.Point<double> point, LatLng coordinates) {
    final tappedCoord = GeoCoordinate(
      latitude: coordinates.latitude,
      longitude: coordinates.longitude,
    );

    if (widget.controller.isPickingReportLocation) {
      widget.controller.setPickedReportLocation(tappedCoord);
      if (mounted) {
        _openReportSheet();
      }
      return;
    }

    final nearest = widget.controller.findNearestReport(tappedCoord);
    if (nearest != null && mounted) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => BarrierDetailSheet(
          controller: widget.controller,
          reportId: nearest.reportId,
        ),
      );
    }
  }

  Future<void> _confirmCenterPick() async {
    final controller = widget.controller;
    final mapController = _mapController;
    var chosen = controller.effectiveReportCoordinate;
    final position = mapController?.cameraPosition;
    if (position != null) {
      chosen = GeoCoordinate(
        latitude: position.target.latitude,
        longitude: position.target.longitude,
      );
    }
    controller.setPickedReportLocation(chosen);
    if (mounted) {
      await _openReportSheet();
    }
  }

  Future<void> _openReportSheet() {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BarrierReportSheet(controller: widget.controller),
    );
  }

  Future<void> _openAccessibilitySheet() {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProfileAndPaletteSheet(controller: widget.controller),
    );
  }

  Future<void> _zoomIn() async {
    await _mapController?.animateCamera(CameraUpdate.zoomIn());
  }

  Future<void> _zoomOut() async {
    await _mapController?.animateCamera(CameraUpdate.zoomOut());
  }

  Future<void> _recenter() async {
    final resolved = await widget.controller.resolveCurrentLocation();
    if (!mounted) {
      return;
    }
    final mapController = _mapController;
    if (mapController == null) {
      return;
    }
    final target = resolved ?? widget.controller.initialCenter;
    await mapController.animateCamera(
      CameraUpdate.newLatLngZoom(
        LatLng(target.latitude, target.longitude),
        16.0,
      ),
    );
    if (widget.controller.locationReady) {
      await mapController.updateMyLocationTrackingMode(
        MyLocationTrackingMode.tracking,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final palette = controller.palette;

    if (controller.isInitializing) {
      _initialNativeStyleJson = null;
      _appliedNativeStyleJson = null;
      _mapController = null;
      _styleLoaded = false;
      _overlayLayersAdded = false;
      return _buildLoadingView(palette);
    }

    final styleJson = controller.mapStyleJson;
    if (controller.hasError || styleJson == null) {
      _initialNativeStyleJson = null;
      _appliedNativeStyleJson = null;
      _mapController = null;
      _styleLoaded = false;
      _overlayLayersAdded = false;
      return _buildErrorView(palette, controller.initialize);
    }

    _initialNativeStyleJson ??= styleJson;
    _appliedNativeStyleJson ??= styleJson;

    final Widget mapLayer;
    if (widget.mapBuilder != null) {
      mapLayer = KeyedSubtree(
        key: ValueKey(styleJson),
        child: widget.mapBuilder!(
          context,
          styleJson,
          controller.initialCenter,
          controller.locationReady,
          _handleMapCreated,
        ),
      );
    } else {
      mapLayer = _buildDefaultMap(
        context,
        _initialNativeStyleJson!,
        controller.initialCenter,
        controller.locationReady,
        _handleMapCreated,
      );
    }

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          mapLayer,
          if (controller.isPickingReportLocation)
            IgnorePointer(
              child: Center(
                child: Icon(
                  Icons.add_location_alt,
                  size: 46,
                  color: Color(palette.cautionHex),
                ),
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Stack(
                children: [
                  Align(
                    alignment: Alignment.topLeft,
                    child: _buildTopLeftHud(controller, palette),
                  ),
                  Align(
                    alignment: Alignment.topRight,
                    child: _buildTopRightHud(controller, palette),
                  ),
                  Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 68),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (controller.isNavigating)
                            NavigationBanner(controller: controller)
                          else
                            RouteStatusBanner(controller: controller),
                          if (controller.lastUiWarningCode != null) ...[
                            const SizedBox(height: 8),
                            _WarningBadge(
                              warningCode: controller.lastUiWarningCode!,
                              palette: palette,
                              onDismiss: controller.clearUiWarning,
                            ),
                          ],
                          if (controller.isPickingReportLocation) ...[
                            const SizedBox(height: 8),
                            _PickLocationActions(
                              palette: palette,
                              onConfirm: _confirmCenterPick,
                              onCancel: controller.cancelPickingReportLocation,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 76),
                      child: BootlegControlDock(controller: controller),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: _buildBottomRightHud(palette),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDefaultMap(
    BuildContext context,
    String styleJson,
    GeoCoordinate center,
    bool locationEnabled,
    void Function(MapLibreMapController) onCreated,
  ) {
    return MapLibreMap(
      key: const Key('native_maplibre_map'),
      initialCameraPosition: CameraPosition(
        target: LatLng(center.latitude, center.longitude),
        zoom: 15.0,
      ),
      styleString: styleJson,
      myLocationEnabled: locationEnabled,
      myLocationTrackingMode: locationEnabled
          ? MyLocationTrackingMode.tracking
          : MyLocationTrackingMode.none,
      compassEnabled: true,
      rotateGesturesEnabled: true,
      attributionEnabled: true,
      onMapCreated: onCreated,
      onStyleLoadedCallback: _handleStyleLoaded,
      onMapClick: _handleMapClick,
    );
  }

  Widget _buildLoadingView(AccessibilityPalette palette) {
    final foreground = Color(palette.foregroundHex);
    return Scaffold(
      body: Center(
        child: HighContrastSurfaceCard(
          palette: palette,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.map, size: 48, color: foreground),
              const SizedBox(height: 16),
              const CircularProgressIndicator(strokeWidth: 4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorView(
    AccessibilityPalette palette,
    VoidCallback onRetry,
  ) {
    final blocked = Color(palette.blockedHex);
    final foreground = Color(palette.foregroundHex);
    return Scaffold(
      body: Center(
        child: HighContrastSurfaceCard(
          palette: palette,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 52, color: blocked),
              const SizedBox(height: 16),
              IconButton(
                key: const Key('retry_init_button'),
                icon: Icon(Icons.refresh, size: 32, color: foreground),
                onPressed: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopLeftHud(
    AppController controller,
    AccessibilityPalette palette,
  ) {
    final isOffline =
        controller.activeMapSource?.mode == PmTilesSourceMode.localOfflineFile;
    final sourceIcon = isOffline ? Icons.offline_pin : Icons.cloud_done;
    final sourceColor = Color(
      isOffline ? palette.optimalHex : palette.foregroundHex,
    );

    return HighContrastSurfaceCard(
      palette: palette,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            image: true,
            label: isOffline ? 'OFFLINE' : 'ONLINE',
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(
                sourceIcon,
                key: const Key('source_mode_icon'),
                color: sourceColor,
                size: 26,
              ),
            ),
          ),
          Container(
            width: 2,
            height: 28,
            color: Color(palette.foregroundHex).withAlpha(64),
          ),
          Semantics(
            button: true,
            label: controller.mobilityProfile.wireCode,
            child: GestureDetector(
              onLongPress: _openAccessibilitySheet,
              child: IconButton(
                key: const Key('profile_toggle_button'),
                icon: Icon(
                  PictogramIconMapper.iconForProfile(
                    controller.mobilityProfile,
                  ),
                  color: Color(palette.optimalHex),
                  size: 28,
                ),
                onPressed: controller.cycleMobilityProfile,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopRightHud(
    AppController controller,
    AccessibilityPalette palette,
  ) {
    final foreground = Color(palette.foregroundHex);
    return HighContrastSurfaceCard(
      palette: palette,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: const Key('open_accessibility_sheet_button'),
            icon: Icon(
              Icons.accessibility_new,
              color: foreground,
              size: 26,
            ),
            onPressed: _openAccessibilitySheet,
          ),
          Container(
            width: 2,
            height: 26,
            color: foreground.withAlpha(64),
          ),
          Semantics(
            button: true,
            label: controller.colorVisionMode.name,
            child: IconButton(
              key: const Key('palette_toggle_button'),
              icon: Icon(
                PictogramIconMapper.iconForColorVisionMode(
                  controller.colorVisionMode,
                ),
                color: foreground,
                size: 26,
              ),
              onPressed: controller.cycleColorVisionMode,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomRightHud(AccessibilityPalette palette) {
    final foreground = Color(palette.foregroundHex);
    final optimal = Color(palette.optimalHex);
    return HighContrastSurfaceCard(
      palette: palette,
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: const Key('zoom_in_button'),
            icon: Icon(Icons.add, color: foreground, size: 28),
            onPressed: _zoomIn,
          ),
          IconButton(
            key: const Key('zoom_out_button'),
            icon: Icon(Icons.remove, color: foreground, size: 28),
            onPressed: _zoomOut,
          ),
          Container(
            width: 32,
            height: 2,
            color: foreground.withAlpha(64),
          ),
          IconButton(
            key: const Key('recenter_button'),
            icon: Icon(Icons.my_location, color: optimal, size: 28),
            onPressed: _recenter,
          ),
        ],
      ),
    );
  }
}

class _WarningBadge extends StatelessWidget {
  final String warningCode;
  final AccessibilityPalette palette;
  final VoidCallback onDismiss;

  const _WarningBadge({
    required this.warningCode,
    required this.palette,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final blocked = Color(palette.blockedHex);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('ui_warning_badge'),
        borderRadius: BorderRadius.circular(16),
        onTap: onDismiss,
        child: HighContrastSurfaceCard(
          palette: palette,
          borderColorOverride: blocked,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Icon(
            PictogramIconMapper.iconForWarningCode(warningCode),
            color: blocked,
            size: 24,
          ),
        ),
      ),
    );
  }
}

class _PickLocationActions extends StatelessWidget {
  final AccessibilityPalette palette;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const _PickLocationActions({
    required this.palette,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final optimal = Color(palette.optimalHex);
    final blocked = Color(palette.blockedHex);
    return HighContrastSurfaceCard(
      key: const Key('pick_location_overlay'),
      palette: palette,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: const Key('cancel_pick_location_button'),
            icon: Icon(Icons.cancel, color: blocked, size: 28),
            onPressed: onCancel,
          ),
          const SizedBox(width: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              color: optimal,
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              key: const Key('confirm_pick_location_button'),
              icon: Icon(
                Icons.check,
                color: MasMobilidadTheme.contrastOn(optimal),
                size: 28,
              ),
              onPressed: onConfirm,
            ),
          ),
        ],
      ),
    );
  }
}
