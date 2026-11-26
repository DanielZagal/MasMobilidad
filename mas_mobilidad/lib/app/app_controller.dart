/// Module: app/app_controller.dart
/// Responsibility: Thin application state controller orchestrating offline
///   backend startup, PMTiles source resolution, GNSS readiness, mobility
///   profile cycling, and colorblind-safe MapLibre style regeneration.
/// +Movilidad Spec Alignment:
///   - Section 2, 3, 4 & 5: Coordinates offline-first boot, 4 mobility profiles,
///     and 4 accessibility palettes without leaking backend logic into widgets.
/// Verification: Covered by `test/widget_test.dart`.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mas_mobilidad/backend/backend.dart';
import 'package:mas_mobilidad/platform/map/map_platform.dart';
import 'package:mas_mobilidad/platform/offline/offline_platform.dart';

/// Application state coordinator driving [MasMobilidadApp] and [IconMapScreen].
class AppController extends ChangeNotifier {
  final Future<AndroidOfflineBackendBundle> Function()? _bundleInitializer;
  final PmTilesSourceResolver _sourceResolver;
  final Future<GeoCoordinate?> Function()? _currentPositionProvider;

  /// Assembled offline backend and hardware adapters once initialized.
  AndroidOfflineBackendBundle? bundle;

  /// Active resolved PMTiles vector map source (local archive or CDN stream).
  ResolvedPmTilesSource? activeMapSource;

  /// MapLibre v8 JSON stylesheet for the active source and [palette].
  String? mapStyleJson;

  /// Whether [initialize] is currently executing.
  bool isInitializing = false;

  /// Whether location services and runtime permissions are granted.
  bool locationReady = false;

  /// Last initialization error, if startup failed.
  Object? lastError;

  /// Initial/latest map center coordinate (defaults to Mexico City Zócalo).
  GeoCoordinate initialCenter;

  /// Active pedestrian mobility profile.
  MobilityProfile mobilityProfile = MobilityProfile.manualWheelchair;

  /// Active color vision accessibility palette mode.
  ColorVisionMode colorVisionMode = ColorVisionMode.universalDefault;

  bool _disposed = false;

  /// Creates an [AppController] with optional dependency overrides for testing.
  AppController({
    this._bundleInitializer,
    this._sourceResolver = const PmTilesSourceResolver(),
    this._currentPositionProvider,
    this.initialCenter = const GeoCoordinate(
      latitude: 19.4326,
      longitude: -99.1332,
    ),
  });

  /// Whether startup encountered an unrecovered error.
  bool get hasError => lastError != null;

  /// Active [AccessibilityPalette] derived from [colorVisionMode].
  AccessibilityPalette get palette =>
      AccessibilityPalette.forMode(colorVisionMode);

  /// Initializes the offline backend, resolves the PMTiles map source, checks
  /// GNSS readiness, and builds the initial MapLibre stylesheet.
  Future<void> initialize() async {
    if (_disposed) {
      return;
    }
    isInitializing = true;
    lastError = null;
    notifyListeners();

    try {
      final previousBundle = bundle;
      bundle = null;
      if (previousBundle != null) {
        await previousBundle.dispose();
      }

      final initializedBundle = await (_bundleInitializer?.call() ??
          AndroidOfflineBackendFactory.initialize());
      if (_disposed) {
        await initializedBundle.dispose();
        return;
      }
      bundle = initializedBundle;

      activeMapSource = await _sourceResolver.resolve(
        catalog: initializedBundle.backend.pmTilesCatalog,
      );

      locationReady = await initializedBundle.gnssAdapter.ensureReady() ==
          GnssReadinessStatus.ready;

      if (locationReady) {
        final bootFix = await _resolveBootPositionSafe();
        if (bootFix != null) {
          initialCenter = bootFix;
        }
      }

      mapStyleJson = PmTilesStyleBuilder.buildStyleJson(
        pmtilesSourceUrl: activeMapSource!.sourceUrl,
        palette: palette,
      );
    } catch (error) {
      lastError = error;
    } finally {
      isInitializing = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// Cycles through all [MobilityProfile] values and notifies listeners.
  void cycleMobilityProfile() {
    const values = MobilityProfile.values;
    final nextIndex = (values.indexOf(mobilityProfile) + 1) % values.length;
    mobilityProfile = values[nextIndex];
    notifyListeners();
  }

  /// Cycles through all [ColorVisionMode] values, rebuilds [mapStyleJson], and
  /// notifies listeners.
  void cycleColorVisionMode() {
    const values = ColorVisionMode.values;
    final nextIndex = (values.indexOf(colorVisionMode) + 1) % values.length;
    colorVisionMode = values[nextIndex];
    final source = activeMapSource;
    if (source != null) {
      mapStyleJson = PmTilesStyleBuilder.buildStyleJson(
        pmtilesSourceUrl: source.sourceUrl,
        palette: palette,
      );
    }
    notifyListeners();
  }

  /// Resolves a live GNSS coordinate if available, updates [initialCenter], and
  /// returns it.
  Future<GeoCoordinate?> resolveCurrentLocation() async {
    final fix = await _readLivePositionSafe();
    if (fix != null) {
      initialCenter = fix;
      if (!isInitializing && !_disposed) {
        notifyListeners();
      }
    }
    return fix;
  }

  Future<GeoCoordinate?> _resolveBootPositionSafe() async {
    final customProvider = _currentPositionProvider;
    if (customProvider != null) {
      try {
        return await customProvider();
      } on Object catch (_) {
        return null;
      }
    }

    try {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null) {
        return _toGeoCoordinate(lastKnown);
      }
    } on Object catch (_) {
      // Ignore plugin failures indoors or on unsupported platforms.
    }

    return _getCurrentPositionWithTimeout();
  }

  Future<GeoCoordinate?> _readLivePositionSafe() async {
    final customProvider = _currentPositionProvider;
    if (customProvider != null) {
      try {
        return await customProvider();
      } on Object catch (_) {
        return null;
      }
    }

    final liveFix = await _getCurrentPositionWithTimeout();
    if (liveFix != null) {
      return liveFix;
    }

    try {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null) {
        return _toGeoCoordinate(lastKnown);
      }
    } on Object catch (_) {
      // Ignore fallback failure when location cache is unavailable.
    }
    return null;
  }

  Future<GeoCoordinate?> _getCurrentPositionWithTimeout() async {
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 4),
        ),
      );
      return _toGeoCoordinate(position);
    } on Object catch (_) {
      return null;
    }
  }

  GeoCoordinate _toGeoCoordinate(Position position) {
    return GeoCoordinate(
      latitude: position.latitude,
      longitude: position.longitude,
      altitudeMeters: position.altitude.isFinite ? position.altitude : null,
      accuracyMeters: position.accuracy.isFinite ? position.accuracy : null,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    final existingBundle = bundle;
    bundle = null;
    if (existingBundle != null) {
      unawaited(existingBundle.dispose());
    }
    super.dispose();
  }
}
