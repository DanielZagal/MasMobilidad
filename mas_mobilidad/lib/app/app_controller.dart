/// Module: app/app_controller.dart
/// Responsibility: Application state controller orchestrating offline backend
///   startup, PMTiles source resolution, GNSS readiness & trace recording,
///   barrier reporting with WebP evidence, community +1 confirmations, P2P
///   Nearby sync, async Gemini sync, mobility profile cycling, and
///   colorblind-safe MapLibre style regeneration.
/// +Movilidad Spec Alignment:
///   - Section 2, 3, 4, 5 & 6: Coordinates offline-first boot, 4 mobility
///     profiles, 4 accessibility palettes, GNSS anomaly detection, P2P <15 KB
///     exchange, and async cloud sync without leaking backend logic into widgets.
/// Verification: Covered by `test/widget_test.dart` and
///   `test/app/app_controller_features_test.dart`.
library;

import 'dart:async';
import 'dart:convert';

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
  final DevicePhotoPicker _photoPicker;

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

  /// Identifier of the currently focused pedestrian route.
  String activeRouteId = 'RUTA-CENTRO-042';

  /// Latest `< 15 KB` accessibility assessment for [activeRouteId] and
  /// [mobilityProfile].
  RouteAccessibilityPayload? activeRoutePayload;

  /// Citizen barrier reports persisted for [activeRouteId].
  List<BarrierReport> routeReports = const [];

  /// All `< 15 KB` route accessibility payloads cached in local storage.
  List<RouteAccessibilityPayload> cachedRoutes = const [];

  /// Count of barrier reports awaiting cloud sync (`pendingLocal` + `sharedP2p`).
  int pendingReportsCount = 0;

  /// Count of recorded GNSS traces not yet synced to cloud audit.
  int unsyncedTracesCount = 0;

  /// Whether live GNSS trace recording is currently active.
  bool isRecordingTrace = false;

  /// Most recent GNSS readiness check outcome.
  GnssReadinessStatus? lastGnssStatus;

  /// Most recently completed GNSS trace session (live or simulated).
  GnssTrace? lastRecordedTrace;

  /// Whether Nearby Connections P2P advertising/discovery is active.
  bool isP2pActive = false;

  /// Whether an asynchronous Gemini cloud sync cycle is in progress.
  bool isSyncing = false;

  /// Outcome summary from the most recent [runAsyncSync] execution.
  SyncCycleSummary? lastSyncSummary;

  /// Last photo capture/picker error, if any.
  Object? lastPhotoError;

  int _idSequence = 0;
  bool _disposed = false;

  /// Creates an [AppController] with optional dependency overrides for testing.
  AppController({
    this._bundleInitializer,
    this._sourceResolver = const PmTilesSourceResolver(),
    this._currentPositionProvider,
    this._photoPicker = const ImagePickerDevicePhotoPicker(),
    this.initialCenter = const GeoCoordinate(
      latitude: 19.4326,
      longitude: -99.1332,
    ),
  });

  /// Photo capture/gallery adapter used by the barrier report sheet.
  DevicePhotoPicker get photoPicker => _photoPicker;

  /// Whether startup encountered an unrecovered error.
  bool get hasError => lastError != null;

  /// Active [AccessibilityPalette] derived from [colorVisionMode].
  AccessibilityPalette get palette =>
      AccessibilityPalette.forMode(colorVisionMode);

  /// Number of GNSS points accepted during the active or latest live session.
  int get recordedTracePointsCount =>
      bundle?.gnssAdapter.acceptedSamplesCount ?? 0;

  /// Number of currently connected P2P Nearby peers.
  int get p2pConnectedPeersCount =>
      bundle?.backend.p2pTransport.connectedPeers.length ?? 0;

  /// Diagnostic counters from [P2pSyncManager], if backend is initialized.
  P2pSyncStats? get p2pStats => bundle?.backend.p2pSyncManager.stats;

  /// Whether the backend is configured to invoke the live Gemini 2.5 Flash API.
  bool get isLiveGemini => bundle?.backend.geminiClient.isLiveMode ?? false;

  /// Initializes the offline backend, resolves the PMTiles map source, checks
  /// GNSS readiness, builds the initial MapLibre stylesheet, and loads local
  /// accessibility state.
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
      isP2pActive = false;
      isRecordingTrace = false;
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

      await refreshLocalState();
    } catch (error) {
      lastError = error;
    } finally {
      isInitializing = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// Reloads reports, traces, pending sync counters, and [activeRoutePayload]
  /// from offline local storage.
  Future<void> refreshLocalState() async {
    final activeBundle = bundle;
    if (activeBundle == null || _disposed) {
      return;
    }

    final repo = activeBundle.backend.repository;
    final allReports = await repo.listBarrierReports(routeId: activeRouteId);
    if (_disposed) return;

    final pendingLocal = await repo.listBarrierReports(
      status: SyncStatus.pendingLocal,
    );
    if (_disposed) return;

    final sharedP2p = await repo.listBarrierReports(
      status: SyncStatus.sharedP2p,
    );
    if (_disposed) return;

    final unsyncedTraces = await repo.listGnssTraces(onlyUnsynced: true);
    if (_disposed) return;

    var routes = await repo.listRoutePayloads();
    if (_disposed) return;

    var payload = await repo.getRoutePayload(
      activeRouteId,
      profile: mobilityProfile,
    );
    if (_disposed) return;

    if (payload == null &&
        (allReports.isNotEmpty || unsyncedTraces.isNotEmpty)) {
      payload = activeBundle.backend.categorizer.categorizeRoute(
        routeId: activeRouteId,
        profile: mobilityProfile,
        reports: allReports,
        traces: unsyncedTraces,
        routeOrigin: initialCenter,
      );
      await repo.saveRoutePayload(payload);
      if (_disposed) return;
      routes = await repo.listRoutePayloads();
      if (_disposed) return;
    }

    routeReports = allReports;
    pendingReportsCount = pendingLocal.length + sharedP2p.length;
    unsyncedTracesCount = unsyncedTraces.length;
    cachedRoutes = routes;
    activeRoutePayload = payload;
    notifyListeners();
  }

  /// Submits a new offline [BarrierReport] with optional compressed WebP
  /// evidence, re-categorizes [activeRouteId], and refreshes local state.
  Future<BarrierReport?> submitBarrierReport({
    required String barrierIconCode,
    required String severityIconCode,
    required double clearanceMeters,
    double? slopePercent,
    double? stepHeightCm,
    bool attachSampleWebpEvidence = false,
    Uint8List? rawPhotoBytes,
    GeoCoordinate? coordinate,
  }) async {
    final activeBundle = bundle;
    if (activeBundle == null || _disposed) {
      return null;
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final seq = _idSequence++;

    PhotoEvidence? evidence;
    if (rawPhotoBytes != null || attachSampleWebpEvidence) {
      final bytes = rawPhotoBytes ?? _buildSampleWebpBuffer();
      final outputDir = activeBundle.paths.rootDirectoryPath != 'in_memory'
          ? activeBundle.paths.webpEvidenceDirectoryPath
          : null;
      final evidenceId = 'EVID-$nowMs-$seq';
      try {
        evidence = await activeBundle.backend.evidenceProcessor.processAndSave(
          evidenceId: evidenceId,
          rawBytes: bytes,
          widthPx: 1280,
          heightPx: 960,
          quality: 75,
          maxDimensionPx: 1280,
          outputDirectoryPath: outputDir,
          includeBase64ForSync: true,
        );
      } on PayloadTooLargeException {
        // High-res mobile photos that exceed the cap are retried at lower
        // quality and resolution automatically.
        evidence = await activeBundle.backend.evidenceProcessor.processAndSave(
          evidenceId: evidenceId,
          rawBytes: bytes,
          widthPx: 800,
          heightPx: 600,
          quality: 50,
          maxDimensionPx: 800,
          outputDirectoryPath: outputDir,
          includeBase64ForSync: true,
        );
      }
      if (_disposed) return null;
    }

    final report = BarrierReport(
      reportId: 'REP-$nowMs-$seq',
      routeId: activeRouteId,
      coordinate: coordinate ?? initialCenter,
      barrierIconCode: barrierIconCode,
      severityIconCode: severityIconCode,
      profile: mobilityProfile,
      estimatedClearanceMeters: clearanceMeters,
      slopePercent: slopePercent,
      stepHeightCm: stepHeightCm,
      confirmationsCount: 1,
      photoEvidence: evidence,
      createdAtEpochMs: nowMs,
      syncStatus: SyncStatus.pendingLocal,
    );

    await activeBundle.backend.repository.saveBarrierReport(report);
    if (_disposed) return null;

    await _recategorizeAndSaveActiveRoute(activeBundle);
    await refreshLocalState();
    return report;
  }

  /// Evaluates a captured photo live via Gemini (or offline mock) to check
  /// whether the photo visually matches [selectedBarrierIconCode].
  ///
  /// Returns `null` if the backend is uninitialized or if network verification
  /// fails, ensuring offline reporting is never blocked.
  Future<PhotoVerificationResult?> verifyBarrierPhoto({
    required Uint8List rawPhotoBytes,
    required String selectedBarrierIconCode,
  }) async {
    final activeBundle = bundle;
    if (activeBundle == null || _disposed || rawPhotoBytes.isEmpty) {
      return null;
    }

    try {
      final processed = await activeBundle.backend.evidenceProcessor
          .processAndSave(
        evidenceId: 'VERIFY-${DateTime.now().millisecondsSinceEpoch}',
        rawBytes: rawPhotoBytes,
        widthPx: 800,
        heightPx: 600,
        quality: 60,
        maxDimensionPx: 800,
        outputDirectoryPath: null,
        includeBase64ForSync: true,
      );
      final base64Image = processed.base64Data ?? base64Encode(rawPhotoBytes);
      return await activeBundle.backend.geminiClient.verifyBarrierPhoto(
        selectedBarrierIconCode: selectedBarrierIconCode,
        imageBase64: base64Image,
        mimeType: processed.mimeType,
      );
    } on BackendException {
      return null;
    }
  }

  /// Increments the community confirmation counter (`+1`) on [reportId],
  /// re-evaluates [activeRouteId] for [mobilityProfile], and refreshes state.
  Future<void> confirmBarrierReport(String reportId) async {
    final activeBundle = bundle;
    if (activeBundle == null || _disposed) {
      return;
    }

    final updated = await activeBundle.backend.repository
        .incrementReportConfirmation(reportId);
    if (_disposed || updated == null) {
      return;
    }

    await _recategorizeAndSaveActiveRoute(activeBundle);
    await refreshLocalState();
  }

  /// Toggles live offline GNSS trace recording and persists finished sessions.
  Future<GnssReadinessStatus> toggleTraceRecording() async {
    final activeBundle = bundle;
    if (activeBundle == null || _disposed) {
      return GnssReadinessStatus.serviceDisabled;
    }

    if (!isRecordingTrace) {
      final status = await activeBundle.gnssAdapter.startTracking(
        traceId: 'TRACE-${DateTime.now().millisecondsSinceEpoch}-${_idSequence++}',
        profile: mobilityProfile,
      );
      if (_disposed) {
        return status;
      }
      lastGnssStatus = status;
      isRecordingTrace = status == GnssReadinessStatus.ready;
      notifyListeners();
      return status;
    }

    final trace = await activeBundle.gnssAdapter.stopAndPersist();
    if (_disposed) {
      return lastGnssStatus ?? GnssReadinessStatus.ready;
    }
    lastRecordedTrace = trace;
    isRecordingTrace = false;
    if (trace != null && trace.anomalies.isNotEmpty) {
      await _recategorizeAndSaveActiveRoute(activeBundle);
    }
    await refreshLocalState();
    return lastGnssStatus ?? GnssReadinessStatus.ready;
  }

  /// Records a deterministic 4-point GNSS trace around [initialCenter] that
  /// triggers both `suddenStop` and `unexpectedUTurn` anomalies for offline
  /// validation and demo workflows.
  Future<GnssTrace?> recordSimulatedAnomalyTrace() async {
    final activeBundle = bundle;
    if (activeBundle == null || _disposed) {
      return null;
    }

    if (isRecordingTrace) {
      await activeBundle.gnssAdapter.stopAndPersist();
      isRecordingTrace = false;
      if (_disposed) return null;
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final recorder = activeBundle.backend.traceRecorder;
    final baseLat = initialCenter.latitude.clamp(-89.0, 89.0);
    final baseLng = initialCenter.longitude;

    recorder.startSession(
      traceId: 'TRACE-SIM-$nowMs-${_idSequence++}',
      profile: mobilityProfile,
    );

    final points = [
      GnssPoint(
        coordinate: GeoCoordinate(
          latitude: baseLat,
          longitude: baseLng,
          accuracyMeters: 5.0,
        ),
        timestampEpochMs: nowMs - 20000,
        speedMetersPerSecond: 1.1,
        headingDegrees: 0.0,
      ),
      GnssPoint(
        coordinate: GeoCoordinate(
          latitude: baseLat + 0.00005,
          longitude: baseLng,
          accuracyMeters: 5.0,
        ),
        timestampEpochMs: nowMs - 15000,
        speedMetersPerSecond: 0.0,
        headingDegrees: 0.0,
      ),
      GnssPoint(
        coordinate: GeoCoordinate(
          latitude: baseLat + 0.00007,
          longitude: baseLng,
          accuracyMeters: 5.0,
        ),
        timestampEpochMs: nowMs - 5000,
        speedMetersPerSecond: 1.0,
        headingDegrees: 180.0,
      ),
      GnssPoint(
        coordinate: GeoCoordinate(
          latitude: baseLat + 0.00002,
          longitude: baseLng,
          accuracyMeters: 5.0,
        ),
        timestampEpochMs: nowMs,
        speedMetersPerSecond: 1.0,
        headingDegrees: 180.0,
      ),
    ];

    for (final point in points) {
      recorder.recordPoint(point);
    }

    final trace = await recorder.finishSession();
    if (_disposed) {
      return trace;
    }
    lastRecordedTrace = trace;
    await _recategorizeAndSaveActiveRoute(activeBundle);
    await refreshLocalState();
    return trace;
  }

  /// Starts or stops Nearby Connections P2P advertising and discovery.
  Future<void> toggleP2p() async {
    final activeBundle = bundle;
    if (activeBundle == null || _disposed) {
      return;
    }

    if (isP2pActive) {
      await activeBundle.backend.p2pSyncManager.stop();
      isP2pActive = false;
    } else {
      await activeBundle.backend.p2pSyncManager.start();
      isP2pActive = true;
    }
    if (_disposed) return;
    await refreshLocalState();
  }

  /// Broadcasts the active route's `< 15 KB` [RouteAccessibilityPayload] over
  /// Nearby Connections P2P, generating a local categorization first if needed.
  Future<bool> broadcastActiveRouteP2p() async {
    final activeBundle = bundle;
    if (activeBundle == null || _disposed) {
      return false;
    }

    final payload = activeRoutePayload ??
        await _recategorizeAndSaveActiveRoute(activeBundle);
    if (_disposed) return false;
    activeRoutePayload = payload;

    await activeBundle.backend.p2pSyncManager.broadcastRoutePayload(payload);
    if (!_disposed) {
      notifyListeners();
    }
    return true;
  }

  /// Executes an asynchronous sync pass through [AsyncSyncCoordinator],
  /// preventing concurrent re-entry and updating [lastSyncSummary].
  Future<SyncCycleSummary?> runAsyncSync() async {
    final activeBundle = bundle;
    if (activeBundle == null || isSyncing || _disposed) {
      return null;
    }

    isSyncing = true;
    notifyListeners();

    try {
      final summary = await activeBundle.backend.syncCoordinator.runSyncCycle(
        broadcastToP2p: isP2pActive,
      );
      if (_disposed) return summary;
      lastSyncSummary = summary;
      await refreshLocalState();
      return summary;
    } finally {
      isSyncing = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// Cycles through all [MobilityProfile] values, updates [activeRoutePayload]
  /// for the selected profile, and notifies listeners.
  void cycleMobilityProfile() {
    const values = MobilityProfile.values;
    final nextIndex = (values.indexOf(mobilityProfile) + 1) % values.length;
    mobilityProfile = values[nextIndex];

    final activeBundle = bundle;
    if (activeBundle != null) {
      final cached = cachedRoutes
          .where(
            (r) =>
                r.routeId == activeRouteId &&
                r.mobilityProfile == mobilityProfile,
          )
          .firstOrNull;
      if (cached != null) {
        activeRoutePayload = cached;
      } else if (routeReports.isNotEmpty) {
        activeRoutePayload = activeBundle.backend.categorizer.categorizeRoute(
          routeId: activeRouteId,
          profile: mobilityProfile,
          reports: routeReports,
          routeOrigin: initialCenter,
        );
      } else {
        activeRoutePayload = null;
      }
      unawaited(refreshLocalState());
    }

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

  /// Updates [initialCenter] from live MapLibre user location callbacks
  /// without forcing a full map reload.
  void updateLiveLocation(GeoCoordinate coordinate) {
    if (!coordinate.isValid || _disposed) {
      return;
    }
    initialCenter = coordinate;
  }

  /// Captures a photo from the device camera or gallery via [photoPicker].
  ///
  /// Returns `null` when the user cancels or if capture fails (recording the
  /// error in [lastPhotoError]).
  Future<Uint8List?> captureBarrierPhoto({required bool fromCamera}) async {
    lastPhotoError = null;
    try {
      return fromCamera
          ? await _photoPicker.captureFromCamera()
          : await _photoPicker.pickFromGallery();
    } on Object catch (e) {
      lastPhotoError = e;
      if (!_disposed) {
        notifyListeners();
      }
      return null;
    }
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

  Future<RouteAccessibilityPayload> _recategorizeAndSaveActiveRoute(
    AndroidOfflineBackendBundle activeBundle,
  ) async {
    final repo = activeBundle.backend.repository;
    final reports = await repo.listBarrierReports(routeId: activeRouteId);
    final traces = await repo.listGnssTraces(onlyUnsynced: true);
    final payload = activeBundle.backend.categorizer.categorizeRoute(
      routeId: activeRouteId,
      profile: mobilityProfile,
      reports: reports,
      traces: traces,
      routeOrigin: initialCenter,
    );
    await repo.saveRoutePayload(payload);
    return payload;
  }

  static Uint8List _buildSampleWebpBuffer() {
    final bytes = Uint8List(32);
    bytes[0] = 0x52; // R
    bytes[1] = 0x49; // I
    bytes[2] = 0x46; // F
    bytes[3] = 0x46; // F
    bytes[4] = 24;
    bytes[8] = 0x57; // W
    bytes[9] = 0x45; // E
    bytes[10] = 0x42; // B
    bytes[11] = 0x50; // P
    bytes[12] = 0x56; // V
    bytes[13] = 0x50; // P
    bytes[14] = 0x38; // 8
    bytes[15] = 0x20; // ' '
    bytes[16] = 12;
    return bytes;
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
