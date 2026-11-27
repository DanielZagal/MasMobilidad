/// Module: test/app/app_controller_features_test.dart
/// Responsibility: Unit and integration tests verifying expanded [AppController]
///   workflows (barrier reporting with WebP evidence & map picking, +1
///   confirmation, live and simulated GNSS anomaly traces, multi-route
///   accessibility ranking, active iconographic navigation, P2P Nearby
///   toggle/broadcast, async Gemini sync, explicit profile & palette selection)
///   and [MapOverlayGeoJsonBuilder] GeoJSON output.
/// +Movilidad Spec Alignment:
///   - Section 1-6: Verifies offline-first storage, < 15 KB JSON payloads,
///     WebP evidence, GNSS anomalies, route Cat A/B/C polylines, P2P sharing,
///     and colorblind GeoJSON styling without disk or hardware plugins.
/// Verification: Executed via `flutter test test/app/app_controller_features_test.dart`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mas_mobilidad/app/app_controller.dart';
import 'package:mas_mobilidad/app/map_overlay_geojson.dart';
import 'package:mas_mobilidad/backend/backend.dart';
import 'package:mas_mobilidad/platform/map/map_platform.dart';
import 'package:mas_mobilidad/platform/offline/offline_platform.dart';
import 'package:nearby_connections/nearby_connections.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeGeolocatorGateway implements GeolocatorGateway {
  final StreamController<Position> _positionController =
      StreamController<Position>.broadcast();

  void emitPosition(Position position) {
    _positionController.add(position);
  }

  Future<void> close() => _positionController.close();

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<LocationPermission> requestPermission() async =>
      LocationPermission.whileInUse;

  @override
  Stream<Position> positionStream(LocationSettings settings) =>
      _positionController.stream;
}

class _FakeNearbyGateway implements NearbyConnectionsGateway {
  bool advertising = false;
  bool discovering = false;
  final List<(String endpointId, Uint8List bytes)> sentPayloads = [];
  OnEndpointFound? _onEndpointFound;
  OnConnectionInitiated? _onAdvConnectionInitiated;
  OnConnectionResult? _onAdvConnectionResult;

  Future<void> simulatePeerConnected(String endpointId) async {
    _onEndpointFound?.call(endpointId, endpointId, 'com.masmovilidad.p2p');
    _onAdvConnectionInitiated?.call(
      endpointId,
      ConnectionInfo(endpointId, 'token', false),
    );
    _onAdvConnectionResult?.call(endpointId, Status.CONNECTED);
  }

  @override
  Future<bool> acceptConnection(
    String endpointId, {
    required OnPayloadReceived onPayloadReceived,
  }) async =>
      true;

  @override
  Future<bool> requestConnection(
    String userNickName,
    String endpointId, {
    required OnConnectionInitiated onConnectionInitiated,
    required OnConnectionResult onConnectionResult,
    required OnDisconnected onDisconnected,
  }) async {
    onConnectionInitiated(
      endpointId,
      ConnectionInfo(endpointId, 'token', true),
    );
    onConnectionResult(endpointId, Status.CONNECTED);
    return true;
  }

  @override
  Future<void> sendBytesPayload(String endpointId, Uint8List bytes) async {
    sentPayloads.add((endpointId, bytes));
  }

  @override
  Future<bool> startAdvertising(
    String userNickName,
    Strategy strategy, {
    required String serviceId,
    required OnConnectionInitiated onConnectionInitiated,
    required OnConnectionResult onConnectionResult,
    required OnDisconnected onDisconnected,
  }) async {
    advertising = true;
    _onAdvConnectionInitiated = onConnectionInitiated;
    _onAdvConnectionResult = onConnectionResult;
    return true;
  }

  @override
  Future<bool> startDiscovery(
    String userNickName,
    Strategy strategy, {
    required String serviceId,
    required OnEndpointFound onEndpointFound,
    required OnEndpointLost onEndpointLost,
  }) async {
    discovering = true;
    _onEndpointFound = onEndpointFound;
    return true;
  }

  @override
  Future<void> stopAdvertising() async {
    advertising = false;
  }

  @override
  Future<void> stopAllEndpoints() async {}

  @override
  Future<void> stopDiscovery() async {
    discovering = false;
  }
}

Future<AndroidOfflineBackendBundle> _createInMemoryBundle({
  required _FakeGeolocatorGateway geolocatorGateway,
  required _FakeNearbyGateway nearbyGateway,
}) {
  return AndroidOfflineBackendFactory.initialize(
    paths: const OfflinePaths(
      rootDirectoryPath: 'in_memory',
      sqliteDatabasePath: inMemoryDatabasePath,
      webpEvidenceDirectoryPath: 'in_memory/webp',
      pmTilesDirectoryPath: 'in_memory/pmtiles',
    ),
    databaseFactory: databaseFactoryFfiNoIsolate,
    geolocatorGateway: geolocatorGateway,
    nearbyGateway: nearbyGateway,
    webpCompressDelegate: (
      rawBytes, {
      required int quality,
      required int maxDimensionPx,
    }) async =>
        rawBytes,
  );
}

Position _position({
  required double lat,
  required double lng,
  double speed = 1.0,
  double heading = 0.0,
  DateTime? timestamp,
}) {
  return Position(
    longitude: lng,
    latitude: lat,
    timestamp: timestamp ?? DateTime.now(),
    accuracy: 4.0,
    altitude: 2240.0,
    altitudeAccuracy: 2.0,
    heading: heading,
    headingAccuracy: 5.0,
    speed: speed,
    speedAccuracy: 0.2,
  );
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('MapOverlayGeoJsonBuilder', () {
    test('toCssHex formats ARGB integers as uppercase #RRGGBB', () {
      expect(MapOverlayGeoJsonBuilder.toCssHex(0xFF005BBB), '#005BBB');
      expect(MapOverlayGeoJsonBuilder.toCssHex(0x0000000F), '#00000F');
      expect(MapOverlayGeoJsonBuilder.toCssHex(0xFF9E1B42), '#9E1B42');
    });

    test(
      'builds FeatureCollection from active reports, skips rejected reports, and maps palette colors',
      () {
        final palette = AccessibilityPalette.forMode(
          ColorVisionMode.tritanopia,
        );
        final reports = [
          const BarrierReport(
            reportId: 'r-1',
            routeId: 'RUTA-CENTRO-042',
            coordinate: GeoCoordinate(latitude: 19.4326, longitude: -99.1332),
            barrierIconCode: PictogramCatalog.iconBanquetaCerrada,
            severityIconCode: PictogramCatalog.iconBloqueoRojo,
            profile: MobilityProfile.manualWheelchair,
            estimatedClearanceMeters: 0.4,
            createdAtEpochMs: 1000,
            syncStatus: SyncStatus.pendingLocal,
          ),
          const BarrierReport(
            reportId: 'r-2',
            routeId: 'RUTA-CENTRO-042',
            coordinate: GeoCoordinate(latitude: 19.4330, longitude: -99.1340),
            barrierIconCode: PictogramCatalog.iconEstrechamientoBanqueta,
            severityIconCode: PictogramCatalog.iconPrecaucionAmarillo,
            profile: MobilityProfile.manualWheelchair,
            estimatedClearanceMeters: 0.85,
            createdAtEpochMs: 2000,
            syncStatus: SyncStatus.sharedP2p,
          ),
          const BarrierReport(
            reportId: 'r-rejected',
            routeId: 'RUTA-CENTRO-042',
            coordinate: GeoCoordinate(latitude: 19.4340, longitude: -99.1350),
            barrierIconCode: PictogramCatalog.iconObstaculoTemporal,
            severityIconCode: PictogramCatalog.iconOptimoVerde,
            profile: MobilityProfile.manualWheelchair,
            estimatedClearanceMeters: 1.5,
            createdAtEpochMs: 3000,
            syncStatus: SyncStatus.rejectedByAudit,
          ),
        ];

        final geoJson = MapOverlayGeoJsonBuilder.buildBarrierFeatureCollection(
          reports: reports,
          payload: null,
          palette: palette,
        );

        expect(geoJson['type'], 'FeatureCollection');
        final features = geoJson['features'] as List<Object?>;
        expect(features, hasLength(2));

        final first = features[0] as Map<String, Object?>;
        final firstGeometry = first['geometry'] as Map<String, Object?>;
        final firstProps = first['properties'] as Map<String, Object?>;
        expect(firstGeometry['type'], 'Point');
        expect(firstGeometry['coordinates'], [-99.1332, 19.4326]);
        expect(firstProps['color'], '#7A1C32');
        expect(firstProps['severity'], PictogramCatalog.iconBloqueoRojo);
        expect(firstProps['icon'], PictogramCatalog.iconBanquetaCerrada);
        expect(firstProps['clearance'], 0.4);

        final second = features[1] as Map<String, Object?>;
        final secondProps = second['properties'] as Map<String, Object?>;
        expect(secondProps['color'], '#D9483B');
        expect(secondProps['severity'], PictogramCatalog.iconPrecaucionAmarillo);
        expect(secondProps['clearance'], 0.85);
      },
    );

    test(
      'falls back to payload segmentAlerts when reports list is empty',
      () {
        final palette = AccessibilityPalette.forMode(
          ColorVisionMode.universalDefault,
        );
        const payload = RouteAccessibilityPayload(
          routeId: 'RUTA-CENTRO-042',
          category: RouteCategory.categoryA,
          routeStatusIconCode: PictogramCatalog.iconVerdeSillaRuedas,
          confidenceScore: 0.92,
          mobilityProfile: MobilityProfile.manualWheelchair,
          routeAttributeIconCodes: [PictogramCatalog.iconAnchoMinimoOk],
          segmentAlerts: [
            SegmentAlert(
              coordinate: GeoCoordinate(latitude: 19.4310, longitude: -99.1320),
              barrierIconCode: PictogramCatalog.iconPavimentoRegular,
              severityIconCode: PictogramCatalog.iconOptimoVerde,
              distanceMeters: 42.0,
              clearanceWidthMeters: 1.6,
              maneuverIconCode: PictogramCatalog.iconContinuarFrente,
            ),
          ],
        );

        final geoJson = MapOverlayGeoJsonBuilder.buildBarrierFeatureCollection(
          reports: const [],
          payload: payload,
          palette: palette,
        );

        final features = geoJson['features'] as List<Object?>;
        expect(features, hasLength(1));
        final feature = features.single as Map<String, Object?>;
        final geometry = feature['geometry'] as Map<String, Object?>;
        final props = feature['properties'] as Map<String, Object?>;
        expect(geometry['coordinates'], [-99.1320, 19.4310]);
        expect(props['color'], '#005BBB');
        expect(props['severity'], PictogramCatalog.iconOptimoVerde);
        expect(props['icon'], PictogramCatalog.iconPavimentoRegular);
        expect(props['clearance'], 1.6);
      },
    );

    test(
      'builds route LineString FeatureCollection with Category A/B/C colors and active width',
      () {
        final palette = AccessibilityPalette.forMode(
          ColorVisionMode.universalDefault,
        );
        final corridors = [
          const PedestrianRouteCorridor(
            routeId: 'RUTA-CENTRO-042',
            waypoints: [
              GeoCoordinate(latitude: 19.432, longitude: -99.134),
              GeoCoordinate(latitude: 19.433, longitude: -99.133),
            ],
          ),
          const PedestrianRouteCorridor(
            routeId: 'RUTA-ALAMEDA-018',
            waypoints: [
              GeoCoordinate(latitude: 19.432, longitude: -99.134),
              GeoCoordinate(latitude: 19.434, longitude: -99.132),
            ],
          ),
        ];

        final routeGeoJson = MapOverlayGeoJsonBuilder.buildRouteFeatureCollection(
          corridors: corridors,
          activeRouteId: 'RUTA-CENTRO-042',
          payloadsByRouteId: const {
            'RUTA-CENTRO-042': RouteAccessibilityPayload(
              routeId: 'RUTA-CENTRO-042',
              category: RouteCategory.categoryC,
              routeStatusIconCode: PictogramCatalog.iconRojoSillaRuedas,
              confidenceScore: 0.91,
              mobilityProfile: MobilityProfile.manualWheelchair,
              routeAttributeIconCodes: [],
              segmentAlerts: [],
            ),
          },
          palette: palette,
        );

        final features = routeGeoJson['features'] as List<Object?>;
        expect(features, hasLength(2));

        final blocked = features[0] as Map<String, Object?>;
        final blockedProps = blocked['properties'] as Map<String, Object?>;
        expect(blockedProps['category'], RouteCategory.categoryC.wireCode);
        expect(blockedProps['color'], '#9E1B42');
        expect(blockedProps['is_active'], isTrue);
        expect(blockedProps['width'], 7.0);

        final optimal = features[1] as Map<String, Object?>;
        final optimalProps = optimal['properties'] as Map<String, Object?>;
        expect(optimalProps['category'], RouteCategory.categoryA.wireCode);
        expect(optimalProps['color'], '#005BBB');
        expect(optimalProps['is_active'], isFalse);
        expect(optimalProps['width'], 4.0);
      },
    );
  });

  group('AppController expanded features', () {
    late _FakeGeolocatorGateway geolocatorGateway;
    late _FakeNearbyGateway nearbyGateway;
    late AppController controller;

    setUp(() async {
      geolocatorGateway = _FakeGeolocatorGateway();
      nearbyGateway = _FakeNearbyGateway();
      controller = AppController(
        bundleInitializer: () => _createInMemoryBundle(
          geolocatorGateway: geolocatorGateway,
          nearbyGateway: nearbyGateway,
        ),
        sourceResolver: PmTilesSourceResolver(
          httpGet: (_) async => '[{"key":"20261126.pmtiles"}]',
        ),
        currentPositionProvider: () async => const GeoCoordinate(
          latitude: 19.4326,
          longitude: -99.1332,
        ),
      );
      await controller.initialize();
    });

    tearDown(() async {
      await geolocatorGateway.close();
      controller.dispose();
    });

    test(
      'submits barrier report with WebP evidence, confirms +1, and updates profile payload',
      () async {
        expect(controller.activeRouteId, 'RUTA-CENTRO-042');
        expect(controller.pendingReportsCount, 0);
        expect(controller.isLiveGemini, isFalse);

        final report = await controller.submitBarrierReport(
          barrierIconCode: PictogramCatalog.iconObstaculoTemporal,
          severityIconCode: PictogramCatalog.iconBloqueoRojo,
          clearanceMeters: 1.0,
          attachSampleWebpEvidence: true,
        );

        expect(report, isNotNull);
        expect(report!.photoEvidence, isNotNull);
        expect(report.photoEvidence!.mimeType, 'image/webp');
        expect(report.photoEvidence!.byteSize, 32);
        expect(report.photoEvidence!.base64Data, isNotNull);
        expect(controller.routeReports, hasLength(1));
        expect(controller.pendingReportsCount, 1);
        expect(controller.activeRoutePayload, isNotNull);
        expect(
          controller.activeRoutePayload!.category,
          RouteCategory.categoryB,
        );
        expect(controller.activeRoutePayload!.utf8ByteSize, lessThan(15360));
        expect(controller.cachedRoutes, isNotEmpty);

        // +1 confirmation escalates ICON_BLOQUEO_ROJO (confirmations >= 2) to Category C.
        await controller.confirmBarrierReport(report.reportId);
        expect(controller.routeReports.single.confirmationsCount, 2);
        expect(
          controller.activeRoutePayload!.category,
          RouteCategory.categoryC,
        );

        // Cycling mobility profile immediately switches/evaluates activeRoutePayload.
        controller.cycleMobilityProfile();
        expect(
          controller.mobilityProfile,
          MobilityProfile.electricWheelchair,
        );
        expect(
          controller.activeRoutePayload?.mobilityProfile,
          MobilityProfile.electricWheelchair,
        );
      },
    );

    test(
      'ranks Category A alternatives ahead of blocked Category C routes, supports navigation and pin picking',
      () async {
        await controller.submitBarrierReport(
          barrierIconCode: PictogramCatalog.iconBanquetaCerrada,
          severityIconCode: PictogramCatalog.iconBloqueoRojo,
          clearanceMeters: 0.4,
        );
        expect(
          controller.activeRoutePayload?.category,
          RouteCategory.categoryC,
        );

        final ranked = controller.sortedRouteAlternatives;
        expect(ranked.first.category, RouteCategory.categoryA);
        expect(ranked.last.routeId, 'RUTA-CENTRO-042');
        expect(ranked.last.category, RouteCategory.categoryC);

        // Toggle active navigation and verify maneuver & nearest report lookup.
        controller.toggleNavigation();
        expect(controller.isNavigating, isTrue);
        expect(
          controller.activeNavigationManeuverCode,
          PictogramCatalog.iconDesvioAlternativo,
        );
        expect(
          controller.findNearestReport(controller.initialCenter),
          isNotNull,
        );

        // Pick coordinate on map and submit report at picked location.
        controller.startPickingReportLocation();
        expect(controller.isPickingReportLocation, isTrue);
        const picked = GeoCoordinate(latitude: 19.4335, longitude: -99.1345);
        controller.setPickedReportLocation(picked);
        expect(controller.isPickingReportLocation, isFalse);
        expect(controller.effectiveReportCoordinate, picked);

        final customLocReport = await controller.submitBarrierReport(
          barrierIconCode: PictogramCatalog.iconEscalonSinRampa,
          severityIconCode: PictogramCatalog.iconBloqueoRojo,
          clearanceMeters: 0.8,
        );
        expect(customLocReport?.coordinate, picked);
        expect(controller.pickedReportCoordinate, isNull);

        // Switch to an optimal alternative route.
        await controller.selectRoute('RUTA-ALAMEDA-018');
        expect(controller.activeRouteId, 'RUTA-ALAMEDA-018');
        expect(controller.activeAlertStepIndex, 0);

        // Explicit profile and color vision selectors work directly.
        controller.selectMobilityProfile(MobilityProfile.crutchesOrWalker);
        expect(controller.mobilityProfile, MobilityProfile.crutchesOrWalker);
        controller.selectColorVisionMode(ColorVisionMode.achromatopsia);
        expect(controller.colorVisionMode, ColorVisionMode.achromatopsia);
        expect(controller.palette.usesPatternCue, isTrue);
      },
    );

    test(
      'records simulated anomaly trace with suddenStop and unexpectedUTurn',
      () async {
        final trace = await controller.recordSimulatedAnomalyTrace();

        expect(trace, isNotNull);
        expect(trace!.points, hasLength(4));
        expect(
          trace.anomalies.map((a) => a.type),
          containsAll([
            TelemetryAnomalyType.suddenStop,
            TelemetryAnomalyType.unexpectedUTurn,
          ]),
        );
        expect(controller.lastRecordedTrace?.traceId, trace.traceId);
        expect(controller.unsyncedTracesCount, 1);
        expect(controller.activeRoutePayload, isNotNull);
        expect(
          controller.activeRoutePayload!.category,
          RouteCategory.categoryB,
        );
      },
    );

    test(
      'toggles live GNSS trace recording and persists accepted positions',
      () async {
        final startStatus = await controller.toggleTraceRecording();
        expect(startStatus, GnssReadinessStatus.ready);
        expect(controller.isRecordingTrace, isTrue);
        expect(controller.lastGnssStatus, GnssReadinessStatus.ready);

        final t0 = DateTime.now();
        geolocatorGateway.emitPosition(
          _position(lat: 19.4326, lng: -99.1332, speed: 1.1, timestamp: t0),
        );
        geolocatorGateway.emitPosition(
          _position(
            lat: 19.4328,
            lng: -99.1332,
            speed: 1.0,
            timestamp: t0.add(const Duration(seconds: 4)),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(controller.recordedTracePointsCount, 2);

        await controller.toggleTraceRecording();
        expect(controller.isRecordingTrace, isFalse);
        expect(controller.lastRecordedTrace, isNotNull);
        expect(controller.lastRecordedTrace!.points, hasLength(2));
        expect(controller.unsyncedTracesCount, 1);
      },
    );

    test(
      'toggles P2P Nearby sync, broadcasts active route < 15 KB, and runs async sync',
      () async {
        await controller.submitBarrierReport(
          barrierIconCode: PictogramCatalog.iconBanquetaCerrada,
          severityIconCode: PictogramCatalog.iconBloqueoRojo,
          clearanceMeters: 0.5,
          attachSampleWebpEvidence: true,
        );
        await controller.recordSimulatedAnomalyTrace();

        expect(controller.pendingReportsCount, 1);
        expect(controller.unsyncedTracesCount, 1);

        // Start P2P and connect a simulated nearby peer.
        await controller.toggleP2p();
        expect(controller.isP2pActive, isTrue);
        expect(nearbyGateway.advertising, isTrue);
        expect(nearbyGateway.discovering, isTrue);

        await nearbyGateway.simulatePeerConnected('peer-01');
        expect(controller.p2pConnectedPeersCount, 1);

        final sentOk = await controller.broadcastActiveRouteP2p();
        expect(sentOk, isTrue);
        expect(controller.p2pStats?.sentCount, 1);
        expect(nearbyGateway.sentPayloads, hasLength(1));
        expect(nearbyGateway.sentPayloads.single.$2.length, lessThan(15360));
        final decoded = jsonDecode(
          utf8.decode(nearbyGateway.sentPayloads.single.$2),
        ) as Map<String, dynamic>;
        expect(decoded['ruta_id'], 'RUTA-CENTRO-042');

        // Run async sync (audits via MockGeminiAuditClient & broadcasts to P2P).
        final summary = await controller.runAsyncSync();
        expect(summary, isNotNull);
        expect(summary!.hasErrors, isFalse);
        expect(summary.routesAudited, 1);
        expect(summary.reportsSynced, 1);
        expect(summary.tracesSynced, 1);
        expect(summary.p2pBroadcastCount, 1);
        expect(summary.usedLiveGemini, isFalse);

        expect(controller.isSyncing, isFalse);
        expect(controller.lastSyncSummary, same(summary));
        expect(controller.pendingReportsCount, 0);
        expect(controller.unsyncedTracesCount, 0);
        expect(controller.p2pStats?.sentCount, 2);

        // Stop P2P.
        await controller.toggleP2p();
        expect(controller.isP2pActive, isFalse);
        expect(nearbyGateway.advertising, isFalse);
        expect(nearbyGateway.discovering, isFalse);
      },
    );
  });
}
