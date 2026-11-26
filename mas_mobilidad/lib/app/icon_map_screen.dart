/// Module: app/icon_map_screen.dart
/// Responsibility: 100% icon-driven MapLibre + PMTiles primary map screen
///   with zero verbose text labels, high-contrast floating controls, profile
///   cycling, colorblind palette switching, and GNSS recenter.
/// +Movilidad Spec Alignment:
///   - Section 4 & 5: Icon-only HUD using distinct geometric/icon cues and
///     high-contrast surfaces derived from [AccessibilityPalette].
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:mas_mobilidad/backend/backend.dart';
import 'package:mas_mobilidad/platform/map/map_platform.dart';

import 'app_controller.dart';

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

  void _handleMapCreated(MapLibreMapController mapController) {
    _mapController = mapController;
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
      return _buildLoadingView(palette);
    }

    final styleJson = controller.mapStyleJson;
    if (controller.hasError || styleJson == null) {
      return _buildErrorView(palette, controller.initialize);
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
      myLocationEnabled: locationEnabled,
      myLocationTrackingMode: locationEnabled
          ? MyLocationTrackingMode.tracking
          : MyLocationTrackingMode.none,
      compassEnabled: true,
      rotateGesturesEnabled: true,
      attributionEnabled: true,
      onMapCreated: onCreated,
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
                _iconForProfile(controller.mobilityProfile),
                color: Color(palette.optimalHex),
                size: 28,
              ),
              onPressed: controller.cycleMobilityProfile,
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
          onPressed: controller.cycleColorVisionMode,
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

  static IconData _iconForProfile(MobilityProfile profile) {
    return switch (profile) {
      MobilityProfile.manualWheelchair => Icons.accessible,
      MobilityProfile.electricWheelchair => Icons.accessible_forward,
      MobilityProfile.crutchesOrWalker => Icons.elderly,
      MobilityProfile.olderAdultOrTemporary => Icons.directions_walk,
    };
  }
}

class _HighContrastSurface extends StatelessWidget {
  final AccessibilityPalette palette;
  final EdgeInsetsGeometry padding;
  final Widget child;

  const _HighContrastSurface({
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
        color: background.withAlpha(242),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: foreground,
          width: palette.usesPatternCue ? 3.0 : 2.0,
        ),
        boxShadow: [
          BoxShadow(
            color: foreground.withAlpha(48),
            blurRadius: 8,
            offset: const Offset(0, 3),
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
