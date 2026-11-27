/// Module: app/icon_map_screen.dart
/// Responsibility: 100% icon-driven MapLibre + PMTiles primary map screen
///   with zero verbose text labels, high-contrast floating controls, route
///   status banner, bootleg control dock, and live GeoJSON barrier overlays.
/// +Movilidad Spec Alignment:
///   - Section 4 & 5: Icon-only HUD using distinct geometric/icon cues and
///     high-contrast surfaces derived from [AccessibilityPalette].
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:mas_mobilidad/backend/backend.dart';
import 'package:mas_mobilidad/platform/map/map_platform.dart';

import 'app_controller.dart';
import 'app_version.dart';
import 'map_overlay_geojson.dart';
import 'widgets/barrier_detail_dialog.dart';
import 'widgets/barrier_report_sheet.dart';
import 'widgets/bootleg_control_dock.dart';
import 'widgets/pictogram_badge.dart';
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
  String? _lastStyleJson;
  bool _styleLoaded = false;
  bool _overlayLayerAdded = false;
  bool _isSyncingOverlays = false;
  bool _pendingOverlaySync = false;

  bool _isPickingLocation = false;
  bool _isCameraDragging = false;
  GeoCoordinate? _pendingPinCoordinate;
  GeoCoordinate? _latestCameraCenter;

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
    _mapController?.onFeatureTapped.remove(_handleFeatureTapped);
    widget.controller.removeListener(_handleControllerChanged);
    super.dispose();
  }

  void _handleControllerChanged() {
    if (_styleLoaded && _mapController != null) {
      unawaited(_syncMapOverlays());
    }
  }

  void _handleMapCreated(MapLibreMapController mapController) {
    _mapController?.onFeatureTapped.remove(_handleFeatureTapped);
    _mapController = mapController;
    mapController.onFeatureTapped.add(_handleFeatureTapped);
  }

  void _handleFeatureTapped(
    Point<double> point,
    LatLng coordinates,
    String id,
    String layerId,
    Annotation? annotation,
  ) {
    if (_isPickingLocation || !mounted) {
      return;
    }
    if (layerId != MapOverlayGeoJsonBuilder.barrierLayerId &&
        layerId != MapOverlayGeoJsonBuilder.barrierHaloLayerId) {
      return;
    }

    final match = _findTappedReport(id, coordinates);
    if (match != null) {
      unawaited(
        showBarrierDetailDialog(
          context: context,
          controller: widget.controller,
          report: match,
        ),
      );
    }
  }

  BarrierReport? _findTappedReport(String featureId, LatLng coordinates) {
    final reports = widget.controller.routeReports;
    for (final report in reports) {
      if (report.reportId == featureId &&
          report.syncStatus != SyncStatus.rejectedByAudit) {
        return report;
      }
    }

    BarrierReport? nearest;
    var bestDistance = double.infinity;
    final tapped = GeoCoordinate(
      latitude: coordinates.latitude,
      longitude: coordinates.longitude,
    );
    for (final report in reports) {
      if (report.syncStatus == SyncStatus.rejectedByAudit) {
        continue;
      }
      final dist = report.coordinate.distanceToMeters(tapped);
      if (dist <= 50.0 && dist < bestDistance) {
        bestDistance = dist;
        nearest = report;
      }
    }
    return nearest;
  }

  void _handleStyleLoaded() {
    _styleLoaded = true;
    _overlayLayerAdded = false;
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
        final rawGeoJson =
            MapOverlayGeoJsonBuilder.buildBarrierFeatureCollection(
          reports: widget.controller.routeReports,
          payload: widget.controller.activeRoutePayload,
          palette: palette,
        );
        final geoJson = Map<String, dynamic>.from(rawGeoJson);

        if (!_overlayLayerAdded) {
          await mapController.addGeoJsonSource(
            MapOverlayGeoJsonBuilder.barrierSourceId,
            geoJson,
          );
          await mapController.addCircleLayer(
            MapOverlayGeoJsonBuilder.barrierSourceId,
            MapOverlayGeoJsonBuilder.barrierHaloLayerId,
            CircleLayerProperties(
              circleRadius: 18.0,
              circleColor:
                  MapOverlayGeoJsonBuilder.toCssHex(palette.backgroundHex),
              circleOpacity: 0.94,
              circleStrokeColor:
                  MapOverlayGeoJsonBuilder.toCssHex(palette.foregroundHex),
              circleStrokeWidth: 2.0,
            ),
          );
          await mapController.addCircleLayer(
            MapOverlayGeoJsonBuilder.barrierSourceId,
            MapOverlayGeoJsonBuilder.barrierLayerId,
            CircleLayerProperties(
              circleRadius: 12.0,
              circleColor: const ['get', 'color'],
              circleStrokeColor:
                  MapOverlayGeoJsonBuilder.toCssHex(palette.foregroundHex),
              circleStrokeWidth: 2.5,
            ),
          );
          _overlayLayerAdded = true;
        } else {
          await mapController.setGeoJsonSource(
            MapOverlayGeoJsonBuilder.barrierSourceId,
            geoJson,
          );
        }
      } while (_pendingOverlaySync && mounted && _styleLoaded);
    } on Object catch (_) {
      // Ignore MapLibre platform channel errors if style or view is torn down.
    } finally {
      _isSyncingOverlays = false;
    }
  }

  Future<void> _zoomIn() async {
    unawaited(HapticFeedback.selectionClick());
    await _mapController?.animateCamera(CameraUpdate.zoomIn());
  }

  Future<void> _zoomOut() async {
    unawaited(HapticFeedback.selectionClick());
    await _mapController?.animateCamera(CameraUpdate.zoomOut());
  }

  Future<void> _recenter() async {
    unawaited(HapticFeedback.selectionClick());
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

  void _startPinPlacement({GeoCoordinate? initialTarget}) {
    unawaited(HapticFeedback.heavyImpact());
    final seed = initialTarget ??
        _latestCameraCenter ??
        widget.controller.initialCenter;
    setState(() {
      _isPickingLocation = true;
      _isCameraDragging = false;
      _pendingPinCoordinate = seed;
    });
  }

  void _cancelPinPlacement() {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _isPickingLocation = false;
      _isCameraDragging = false;
      _pendingPinCoordinate = null;
    });
  }

  Future<void> _confirmPinAndOpenSheet() async {
    unawaited(HapticFeedback.mediumImpact());
    final cameraTarget = _mapController?.cameraPosition?.target;
    final selectedCoord = cameraTarget != null
        ? GeoCoordinate(
            latitude: cameraTarget.latitude,
            longitude: cameraTarget.longitude,
          )
        : (_pendingPinCoordinate ??
            _latestCameraCenter ??
            widget.controller.initialCenter);

    setState(() {
      _isPickingLocation = false;
      _isCameraDragging = false;
      _pendingPinCoordinate = null;
    });

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BarrierReportSheet(
        controller: widget.controller,
        targetCoordinate: selectedCoord,
      ),
    );
    if (mounted) {
      unawaited(_syncMapOverlays());
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final palette = controller.palette;

    if (controller.isInitializing) {
      return _buildLoadingView(palette);
    }

    final styleJson = controller.mapStyleJson;
    if (controller.hasError || styleJson == null) {
      return _buildErrorView(palette, controller.initialize);
    }

    if (styleJson != _lastStyleJson) {
      _lastStyleJson = styleJson;
      _styleLoaded = false;
      _overlayLayerAdded = false;
    }

    final mapWidget = (widget.mapBuilder ?? _buildDefaultMap)(
      context,
      styleJson,
      controller.initialCenter,
      controller.locationReady,
      _handleMapCreated,
    );

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          KeyedSubtree(
            key: ValueKey(styleJson),
            child: mapWidget,
          ),
          if (_isPickingLocation)
            _buildCenterCrosshairPin(palette),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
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
                      child: RouteStatusBanner(controller: controller),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 76),
                      child: _isPickingLocation
                          ? _buildPinConfirmBar(palette)
                          : BootlegControlDock(
                              controller: controller,
                              onRequestPinPlacement: _startPinPlacement,
                            ),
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
      key: ValueKey(styleJson),
      initialCameraPosition: CameraPosition(
        target: LatLng(center.latitude, center.longitude),
        zoom: 15.0,
      ),
      styleString: styleJson,
      trackCameraPosition: true,
      myLocationEnabled: locationEnabled,
      myLocationTrackingMode: locationEnabled
          ? MyLocationTrackingMode.tracking
          : MyLocationTrackingMode.none,
      compassEnabled: true,
      rotateGesturesEnabled: true,
      attributionEnabled: true,
      onMapCreated: onCreated,
      onStyleLoadedCallback: _handleStyleLoaded,
      onCameraMoveStarted: (_) {
        if (_isPickingLocation && mounted && !_isCameraDragging) {
          setState(() => _isCameraDragging = true);
        }
      },
      onCameraMove: (position) {
        final coord = GeoCoordinate(
          latitude: position.target.latitude,
          longitude: position.target.longitude,
        );
        _latestCameraCenter = coord;
        if (_isPickingLocation && mounted) {
          setState(() => _pendingPinCoordinate = coord);
        }
      },
      onCameraIdle: () {
        final target = _mapController?.cameraPosition?.target;
        if (target != null) {
          final coord = GeoCoordinate(
            latitude: target.latitude,
            longitude: target.longitude,
          );
          _latestCameraCenter = coord;
          if (_isPickingLocation && mounted) {
            setState(() {
              _pendingPinCoordinate = coord;
              _isCameraDragging = false;
            });
            return;
          }
        }
        if (_isPickingLocation && mounted && _isCameraDragging) {
          setState(() => _isCameraDragging = false);
        }
      },
      onMapClick: (_, target) {
        if (!_isPickingLocation) {
          return;
        }
        unawaited(HapticFeedback.selectionClick());
        final coord = GeoCoordinate(
          latitude: target.latitude,
          longitude: target.longitude,
        );
        setState(() => _pendingPinCoordinate = coord);
        unawaited(_mapController?.animateCamera(CameraUpdate.newLatLng(target)));
      },
      onMapLongClick: (_, target) {
        final coord = GeoCoordinate(
          latitude: target.latitude,
          longitude: target.longitude,
        );
        _startPinPlacement(initialTarget: coord);
        unawaited(_mapController?.animateCamera(CameraUpdate.newLatLng(target)));
      },
      onUserLocationUpdated: (location) {
        widget.controller.updateLiveLocation(
          GeoCoordinate(
            latitude: location.position.latitude,
            longitude: location.position.longitude,
          ),
        );
      },
    );
  }

  Widget _buildCenterCrosshairPin(AccessibilityPalette palette) {
    final blocked = Color(palette.blockedHex);
    final foreground = Color(palette.foregroundHex);
    final background = Color(palette.backgroundHex);

    return IgnorePointer(
      child: Center(
        key: const Key('pin_placement_marker'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSlide(
              offset: Offset(0, _isCameraDragging ? -0.25 : 0),
              duration: const Duration(milliseconds: 140),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: background.withAlpha(230),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: foreground,
                    width: palette.usesPatternCue ? 3.0 : 2.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: foreground.withAlpha(70),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(Icons.location_pin, size: 38, color: blocked),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: blocked.withAlpha(180),
                shape: BoxShape.circle,
                border: Border.all(color: foreground, width: 2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPinConfirmBar(AccessibilityPalette palette) {
    final coord = _pendingPinCoordinate ??
        _latestCameraCenter ??
        widget.controller.initialCenter;
    final foreground = Color(palette.foregroundHex);
    final optimal = Color(palette.optimalHex);
    final blocked = Color(palette.blockedHex);

    return _HighContrastSurface(
      key: const Key('pin_confirm_bar'),
      palette: palette,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const Key('cancel_pin_button'),
              icon: Icon(Icons.close, color: blocked, size: 26),
              onPressed: _cancelPinPlacement,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.open_with, color: foreground, size: 20),
                  const SizedBox(width: 6),
                  Text(
                    '${coord.latitude.toStringAsFixed(4)}, '
                    '${coord.longitude.toStringAsFixed(4)}',
                    style: TextStyle(
                      color: foreground,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              key: const Key('confirm_pin_button'),
              icon: Icon(Icons.check_circle, color: optimal, size: 30),
              onPressed: _confirmPinAndOpenSheet,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingView(AccessibilityPalette palette) {
    final foreground = Color(palette.foregroundHex);
    return Scaffold(
      body: Center(
        child: _HighContrastSurface(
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
        child: _HighContrastSurface(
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

    return _HighContrastSurface(
      palette: palette,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            key: const Key('app_version_badge'),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Text(
              AppVersion.label,
              style: TextStyle(
                color: Color(palette.foregroundHex),
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Container(
            width: 2,
            height: 28,
            color: Color(palette.foregroundHex).withAlpha(64),
          ),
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
            child: IconButton(
              key: const Key('profile_toggle_button'),
              icon: Icon(
                PictogramIconMapper.iconForProfile(controller.mobilityProfile),
                color: Color(palette.optimalHex),
                size: 28,
              ),
              onPressed: () {
                unawaited(HapticFeedback.selectionClick());
                controller.cycleMobilityProfile();
              },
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
    return _HighContrastSurface(
      palette: palette,
      padding: const EdgeInsets.all(4),
      child: Semantics(
        button: true,
        label: controller.colorVisionMode.name,
        child: IconButton(
          key: const Key('palette_toggle_button'),
          icon: Icon(
            Icons.contrast,
            color: Color(palette.foregroundHex),
            size: 28,
          ),
          onPressed: () {
            unawaited(HapticFeedback.selectionClick());
            controller.cycleColorVisionMode();
          },
        ),
      ),
    );
  }

  Widget _buildBottomRightHud(AccessibilityPalette palette) {
    final foreground = Color(palette.foregroundHex);
    final optimal = Color(palette.optimalHex);
    return _HighContrastSurface(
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

class _HighContrastSurface extends StatelessWidget {
  final AccessibilityPalette palette;
  final EdgeInsetsGeometry padding;
  final Widget child;

  const _HighContrastSurface({
    super.key,
    required this.palette,
    required this.padding,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final background = Color(palette.backgroundHex);
    final foreground = Color(palette.foregroundHex);
    return DecoratedBox(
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
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }
}
