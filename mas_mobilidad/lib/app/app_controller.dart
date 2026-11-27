/// Module: app/app_controller.dart
/// Responsibility: Application state controller orchestrating offline backend
///   startup, PMTiles source resolution, GNSS readiness & trace recording,
///   multi-route accessibility ranking (Cat A/B/C), iconographic navigation,
///   barrier reporting with WebP evidence & map picking, community +1
///   confirmations, P2P Nearby sync, async Gemini sync, mobility profile
///   selection, and colorblind-safe MapLibre style regeneration.
/// +Movilidad Spec Alignment:
///   - Section 1-6: Coordinates offline-first boot, 4 mobility profiles,
///     4 accessibility palettes, GNSS anomaly detection, P2P <15 KB exchange,
///     and async cloud sync without touching backend contracts.
/// Verification: Covered by `test/widget_test.dart` and
///   `test/app/app_controller_features_test.dart`.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mas_mobilidad/backend/backend.dart';
import 'package:mas_mobilidad/platform/map/map_platform.dart';
import 'package:mas_mobilidad/platform/offline/offline_platform.dart';

import 'map_overlay_geojson.dart';

/// Application state coordinator driving [MasMobilidadApp] and [IconMapScreen].
class AppController extends ChangeNotifier {
  static const List<String> _defaultRouteIds = [
    'RUTA-CENTRO-042',
    'RUTA-ALAMEDA-018',
    'RUTA-JUAREZ-007',
  ];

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

  /// Latest live GNSS coordinate resolved while running or recentering.
  GeoCoordinate? currentPosition;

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

  /// Whether step-by-step iconographic pedestrian navigation is active.
  bool isNavigating = false;

  /// Index into [activeRoutePayload.segmentAlerts] while navigating.
  int activeAlertStepIndex = 0;

  /// Whether the user is picking a barrier coordinate directly on the map.
  bool isPickingReportLocation = false;

  /// Coordinate tapped on the map for the next barrier report, if set.
  GeoCoordinate? pickedReportCoordinate;

  /// Unacknowledged packets accepted from nearby P2P peers.
  int p2pNewlyReceivedCount = 0;

  /// Machine-readable warning code for non-blocking iconographic HUD alerts
  /// (for example `GNSS_DISABLED`, `GNSS_DENIED`, `SYNC_ERROR`, `P2P_EMPTY`).
  String? lastUiWarningCode;

  int _lastSeenP2pAcceptedCount = 0;
  int _idSequence = 0;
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

  /// All registered offline `.pmtiles` region packs in [PmTilesCatalog].
  List<PmTilesRegionPack> get offlineMapPacks =>
      bundle?.backend.pmTilesCatalog.listAllPacks() ?? const [];

  /// Confirmed locally installed `.pmtiles` packs on disk.
  List<PmTilesRegionPack> get installedOfflineMapPacks =>
      bundle?.backend.pmTilesCatalog.listAvailableOfflinePacks() ?? const [];

  /// Coordinate used by default when submitting a barrier report.
  GeoCoordinate get effectiveReportCoordinate =>
      pickedReportCoordinate ?? currentPosition ?? initialCenter;

  /// Ordered list of route IDs available in the frontend route switcher.
  List<String> get availableRouteIds {
    final ordered = <String>[..._defaultRouteIds];
    for (final payload in cachedRoutes) {
      if (!ordered.contains(payload.routeId)) {
        ordered.add(payload.routeId);
      }
    }
    if (!ordered.contains(activeRouteId)) {
      ordered.insert(0, activeRouteId);
    }
    return List.unmodifiable(ordered);
  }

  /// Payloads mapped by `ruta_id` for the current [mobilityProfile].
  Map<String, RouteAccessibilityPayload> get routePayloadsById {
    final map = <String, RouteAccessibilityPayload>{};
    for (final payload in cachedRoutes) {
      if (payload.mobilityProfile == mobilityProfile) {
        map[payload.routeId] = payload;
      }
    }
    if (activeRoutePayload != null &&
        activeRoutePayload!.mobilityProfile == mobilityProfile) {
      map[activeRouteId] = activeRoutePayload!;
    }
    return Map.unmodifiable(map);
  }

  /// Route corridors around [initialCenter] rendered on MapLibre as Category A/B/C
  /// accessible pedestrian paths.
  List<PedestrianRouteCorridor> get routeCorridors {
    final lat = initialCenter.latitude;
    final lng = initialCenter.longitude;

    final baseCorridors = <PedestrianRouteCorridor>[
      PedestrianRouteCorridor(
        routeId: 'RUTA-CENTRO-042',
        waypoints: [
          GeoCoordinate(latitude: lat - 0.0014, longitude: lng - 0.0016),
          GeoCoordinate(latitude: lat - 0.0005, longitude: lng - 0.0007),
          GeoCoordinate(latitude: lat, longitude: lng),
          GeoCoordinate(latitude: lat + 0.0008, longitude: lng + 0.0009),
          GeoCoordinate(latitude: lat + 0.0016, longitude: lng + 0.0015),
        ],
      ),
      PedestrianRouteCorridor(
        routeId: 'RUTA-ALAMEDA-018',
        waypoints: [
          GeoCoordinate(latitude: lat - 0.0014, longitude: lng - 0.0016),
          GeoCoordinate(latitude: lat - 0.0010, longitude: lng + 0.0006),
          GeoCoordinate(latitude: lat + 0.0002, longitude: lng + 0.0018),
          GeoCoordinate(latitude: lat + 0.0016, longitude: lng + 0.0015),
        ],
      ),
      PedestrianRouteCorridor(
        routeId: 'RUTA-JUAREZ-007',
        waypoints: [
          GeoCoordinate(latitude: lat - 0.0014, longitude: lng - 0.0016),
          GeoCoordinate(latitude: lat + 0.0003, longitude: lng - 0.0020),
          GeoCoordinate(latitude: lat + 0.0015, longitude: lng - 0.0008),
          GeoCoordinate(latitude: lat + 0.0016, longitude: lng + 0.0015),
        ],
      ),
    ];

    return List.unmodifiable(baseCorridors);
  }

  /// Evaluates all [availableRouteIds] for the active [mobilityProfile] and
  /// returns them sorted from best accessibility (Cat A) to degraded (Cat C).
  List<RouteAccessibilityPayload> get sortedRouteAlternatives {
    final byId = routePayloadsById;
    final list = availableRouteIds
        .map(
          (id) =>
              byId[id] ??
              RouteAccessibilityPayload(
                routeId: id,
                category: RouteCategory.categoryA,
                routeStatusIconCode: PictogramCatalog.routeStatusIconFor(
                  RouteCategory.categoryA,
                  mobilityProfile,
                ),
                confidenceScore: 0.90,
                mobilityProfile: mobilityProfile,
                routeAttributeIconCodes: const [
                  PictogramCatalog.iconRampaContinua,
                  PictogramCatalog.iconPavimentoRegular,
                  PictogramCatalog.iconAnchoMinimoOk,
                ],
                segmentAlerts: const [],
              ),
        )
        .toList();

    list.sort((a, b) {
      final weightCmp =
          a.category.priorityWeight.compareTo(b.category.priorityWeight);
      if (weightCmp != 0) {
        return weightCmp;
      }
      if (a.routeId == activeRouteId && b.routeId != activeRouteId) {
        return -1;
      }
      if (b.routeId == activeRouteId && a.routeId != activeRouteId) {
        return 1;
      }
      return b.confidenceScore.compareTo(a.confidenceScore);
    });
    return List.unmodifiable(list);
  }

  /// Active segment alert during step-by-step iconographic navigation.
  SegmentAlert? get activeNavigationAlert {
    final alerts = activeRoutePayload?.segmentAlerts;
    if (alerts == null || alerts.isEmpty) {
      return null;
    }
    final clampedIndex = activeAlertStepIndex.clamp(0, alerts.length - 1);
    return alerts[clampedIndex];
  }

  /// Primary maneuver pictogram displayed by the active navigation HUD.
  String get activeNavigationManeuverCode {
    final alert = activeNavigationAlert;
    if (alert != null) {
      return alert.maneuverIconCode;
    }
    if (activeRoutePayload?.category == RouteCategory.categoryC) {
      return PictogramCatalog.iconDesvioAlternativo;
    }
    return PictogramCatalog.iconContinuarFrente;
  }

  /// Initializes the offline backend, resolves the PMTiles map source, checks
  /// GNSS readiness, builds the initial MapLibre stylesheet, and loads local
  /// accessibility state.
  Future<void> initialize() async {
    if (_disposed) {
      return;
    }
    isInitializing = true;
    lastError = null;
    lastUiWarningCode = null;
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

      final gnssStatus = await initializedBundle.gnssAdapter.ensureReady();
      lastGnssStatus = gnssStatus;
      locationReady = gnssStatus == GnssReadinessStatus.ready;

      if (locationReady) {
        final bootFix = await _resolveBootPositionSafe();
        if (bootFix != null) {
          initialCenter = bootFix;
          currentPosition = bootFix;
        }
      } else {
        lastUiWarningCode = _warningCodeForGnss(gnssStatus);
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

  /// Reloads reports, traces, pending sync counters, P2P delta counters, and
  /// [activeRoutePayload] from offline local storage.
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

    final accepted = activeBundle.backend.p2pSyncManager.stats.receivedAcceptedCount;
    if (accepted > _lastSeenP2pAcceptedCount) {
      p2pNewlyReceivedCount += accepted - _lastSeenP2pAcceptedCount;
      _lastSeenP2pAcceptedCount = accepted;
    }

    routeReports = allReports;
    pendingReportsCount = pendingLocal.length + sharedP2p.length;
    unsyncedTracesCount = unsyncedTraces.length;
    cachedRoutes = routes;
    activeRoutePayload = payload;
    _clampNavigationStep();
    notifyListeners();
  }

  /// Switches the active pedestrian route to [routeId] and refreshes its state.
  Future<void> selectRoute(String routeId) async {
    if (_disposed || routeId.trim().isEmpty || routeId == activeRouteId) {
      return;
    }
    activeRouteId = routeId;
    activeAlertStepIndex = 0;
    await refreshLocalState();
  }

  /// Toggles iconographic step-by-step pedestrian navigation.
  void toggleNavigation() {
    isNavigating = !isNavigating;
    activeAlertStepIndex = 0;
    notifyListeners();
  }

  /// Advances to the next segment alert during active navigation.
  void nextNavigationStep() {
    final alerts = activeRoutePayload?.segmentAlerts;
    if (alerts == null || alerts.isEmpty) {
      return;
    }
    if (activeAlertStepIndex + 1 < alerts.length) {
      activeAlertStepIndex++;
      notifyListeners();
    }
  }

  /// Moves back to the previous segment alert during active navigation.
  void previousNavigationStep() {
    if (activeAlertStepIndex > 0) {
      activeAlertStepIndex--;
      notifyListeners();
    }
  }

  /// Enables interactive map tapping to choose a barrier coordinate.
  void startPickingReportLocation() {
    isPickingReportLocation = true;
    notifyListeners();
  }

  /// Stores a tapped [coordinate] for the next barrier report.
  void setPickedReportLocation(GeoCoordinate coordinate) {
    pickedReportCoordinate = coordinate;
    isPickingReportLocation = false;
    notifyListeners();
  }

  /// Cancels interactive map coordinate picking.
  void cancelPickingReportLocation() {
    isPickingReportLocation = false;
    notifyListeners();
  }

  /// Clears any previously picked barrier report coordinate.
  void clearPickedReportLocation() {
    pickedReportCoordinate = null;
    isPickingReportLocation = false;
    notifyListeners();
  }

  /// Resets the unread P2P notification badge counter.
  void acknowledgeP2pUpdates() {
    if (p2pNewlyReceivedCount == 0) {
      return;
    }
    p2pNewlyReceivedCount = 0;
    notifyListeners();
  }

  /// Dismisses any non-blocking HUD warning badge.
  void clearUiWarning() {
    if (lastUiWarningCode == null) {
      return;
    }
    lastUiWarningCode = null;
    notifyListeners();
  }

  /// Returns the closest non-rejected [BarrierReport] within [maxMeters] of
  /// [tapCoordinate], or `null` if none is nearby.
  BarrierReport? findNearestReport(
    GeoCoordinate tapCoordinate, {
    double maxMeters = 35.0,
  }) {
    BarrierReport? closest;
    var bestDistance = maxMeters;
    for (final report in routeReports) {
      if (report.syncStatus == SyncStatus.rejectedByAudit) {
        continue;
      }
      final dist = report.coordinate.distanceToMeters(tapCoordinate);
      if (dist <= bestDistance) {
        bestDistance = dist;
        closest = report;
      }
    }
    return closest;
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
      evidence = await activeBundle.backend.evidenceProcessor.processAndSave(
        evidenceId: 'EVID-$nowMs-$seq',
        rawBytes: bytes,
        widthPx: 640,
        heightPx: 480,
        outputDirectoryPath: outputDir,
        includeBase64ForSync: true,
      );
      if (_disposed) return null;
    }

    final reportCoordinate = coordinate ?? effectiveReportCoordinate;
    final report = BarrierReport(
      reportId: 'REP-$nowMs-$seq',
      routeId: activeRouteId,
      coordinate: reportCoordinate,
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

    pickedReportCoordinate = null;
    isPickingReportLocation = false;
    await _recategorizeAndSaveActiveRoute(activeBundle);
    await refreshLocalState();
    return report;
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
        traceId:
            'TRACE-${DateTime.now().millisecondsSinceEpoch}-${_idSequence++}',
        profile: mobilityProfile,
      );
      if (_disposed) {
        return status;
      }
      lastGnssStatus = status;
      locationReady = status == GnssReadinessStatus.ready;
      isRecordingTrace = locationReady;
      if (!locationReady) {
        lastUiWarningCode = _warningCodeForGnss(status);
      } else if (lastUiWarningCode == 'GNSS_DISABLED' ||
          lastUiWarningCode == 'GNSS_DENIED') {
        lastUiWarningCode = null;
      }
      notifyListeners();
      return status;
    }

    final trace = await activeBundle.gnssAdapter.stopAndPersist();
    if (_disposed) {
      return lastGnssStatus ?? GnssReadinessStatus.ready;
    }
    lastRecordedTrace = trace;
    isRecordingTrace = false;
    if (trace != null && trace.points.isNotEmpty) {
      currentPosition = trace.points.last.coordinate;
    }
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

    try {
      if (isP2pActive) {
        await activeBundle.backend.p2pSyncManager.stop();
        isP2pActive = false;
      } else {
        await activeBundle.backend.p2pSyncManager.start();
        isP2pActive = true;
      }
      if (lastUiWarningCode == 'P2P_ERROR') {
        lastUiWarningCode = null;
      }
    } on BackendException {
      isP2pActive = false;
      lastUiWarningCode = 'P2P_ERROR';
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
      lastUiWarningCode = summary.hasErrors ? 'SYNC_ERROR' : null;
      await refreshLocalState();
      return summary;
    } finally {
      isSyncing = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  /// Explicitly selects [profile], updates [activeRoutePayload] for that
  /// profile, and notifies listeners.
  void selectMobilityProfile(MobilityProfile profile) {
    if (mobilityProfile == profile) {
      return;
    }
    mobilityProfile = profile;
    activeAlertStepIndex = 0;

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

  /// Cycles through all [MobilityProfile] values, updates [activeRoutePayload]
  /// for the selected profile, and notifies listeners.
  void cycleMobilityProfile() {
    const values = MobilityProfile.values;
    final nextIndex = (values.indexOf(mobilityProfile) + 1) % values.length;
    selectMobilityProfile(values[nextIndex]);
  }

  /// Explicitly selects [mode], rebuilds [mapStyleJson], and notifies listeners.
  void selectColorVisionMode(ColorVisionMode mode) {
    if (colorVisionMode == mode) {
      return;
    }
    colorVisionMode = mode;
    final source = activeMapSource;
    if (source != null) {
      mapStyleJson = PmTilesStyleBuilder.buildStyleJson(
        pmtilesSourceUrl: source.sourceUrl,
        palette: palette,
      );
    }
    notifyListeners();
  }

  /// Cycles through all [ColorVisionMode] values, rebuilds [mapStyleJson], and
  /// notifies listeners.
  void cycleColorVisionMode() {
    const values = ColorVisionMode.values;
    final nextIndex = (values.indexOf(colorVisionMode) + 1) % values.length;
    selectColorVisionMode(values[nextIndex]);
  }

  /// Resolves a live GNSS coordinate if available, updates [initialCenter] and
  /// [currentPosition], and returns it.
  Future<GeoCoordinate?> resolveCurrentLocation() async {
    final fix = await _readLivePositionSafe();
    if (fix != null) {
      initialCenter = fix;
      currentPosition = fix;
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

  void _clampNavigationStep() {
    final alerts = activeRoutePayload?.segmentAlerts;
    if (alerts == null || alerts.isEmpty) {
      activeAlertStepIndex = 0;
    } else if (activeAlertStepIndex >= alerts.length) {
      activeAlertStepIndex = alerts.length - 1;
    }
  }

  static String? _warningCodeForGnss(GnssReadinessStatus status) {
    return switch (status) {
      GnssReadinessStatus.ready => null,
      GnssReadinessStatus.serviceDisabled => 'GNSS_DISABLED',
      GnssReadinessStatus.permissionDenied ||
      GnssReadinessStatus.permissionDeniedForever =>
        'GNSS_DENIED',
    };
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
