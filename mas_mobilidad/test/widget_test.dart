/// Module: test/widget_test.dart
/// Responsibility: Widget tests verifying +Movilidad's thin App Shell,
///   loading-to-map transition, 100% icon-driven HUD, mobility profile &
///   colorblind palette selection, route selector, active iconographic
///   navigation HUD, barrier reporting, route status banner, route alerts
///   sheet, diagnostics sheet, P2P, and async sync without real SQLite disk or
///   GPS/P2P/WebP hardware plugins.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mas_mobilidad/app/app_controller.dart';
import 'package:mas_mobilidad/backend/backend.dart';
import 'package:mas_mobilidad/main.dart';
import 'package:mas_mobilidad/platform/map/map_platform.dart';
import 'package:mas_mobilidad/platform/offline/offline_platform.dart';
import 'package:nearby_connections/nearby_connections.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeGeolocatorGateway implements GeolocatorGateway {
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
      const Stream<Position>.empty();
}

class _FakeNearbyGateway implements NearbyConnectionsGateway {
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
  }) async =>
      true;

  @override
  Future<void> sendBytesPayload(String endpointId, Uint8List bytes) async {}

  @override
  Future<bool> startAdvertising(
    String userNickName,
    Strategy strategy, {
    required String serviceId,
    required OnConnectionInitiated onConnectionInitiated,
    required OnConnectionResult onConnectionResult,
    required OnDisconnected onDisconnected,
  }) async =>
      true;

  @override
  Future<bool> startDiscovery(
    String userNickName,
    Strategy strategy, {
    required String serviceId,
    required OnEndpointFound onEndpointFound,
    required OnEndpointLost onEndpointLost,
  }) async =>
      true;

  @override
  Future<void> stopAdvertising() async {}

  @override
  Future<void> stopAllEndpoints() async {}

  @override
  Future<void> stopDiscovery() async {}
}

final Uint8List _sampleWebpHeaderBytes = Uint8List.fromList([
  0x52, 0x49, 0x46, 0x46, // RIFF
  0x08, 0x00, 0x00, 0x00, // size
  0x57, 0x45, 0x42, 0x50, // WEBP
  0x56, 0x50, 0x38, 0x20, // VP8
]);

Future<AndroidOfflineBackendBundle> _createInMemoryBundle({
  Directory? tempDir,
}) {
  final rootPath = tempDir?.path ?? 'in_memory';
  return AndroidOfflineBackendFactory.initialize(
    paths: OfflinePaths(
      rootDirectoryPath: rootPath,
      sqliteDatabasePath: inMemoryDatabasePath,
      webpEvidenceDirectoryPath: '$rootPath${Platform.pathSeparator}webp',
      pmTilesDirectoryPath: '$rootPath${Platform.pathSeparator}pmtiles',
    ),
    databaseFactory: databaseFactoryFfiNoIsolate,
    geolocatorGateway: _FakeGeolocatorGateway(),
    nearbyGateway: _FakeNearbyGateway(),
    webpCompressDelegate: (
      rawBytes, {
      required quality,
      required maxDimensionPx,
    }) async {
      if (WebpEvidenceProcessor.hasValidWebpHeader(rawBytes)) {
        return rawBytes;
      }
      return _sampleWebpHeaderBytes;
    },
  );
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  testWidgets(
    'MasMobilidadApp boots to 100% icon-driven PMTiles map and cycles profile & palette',
    (WidgetTester tester) async {
      final bundleCompleter = Completer<AndroidOfflineBackendBundle>();
      final controller = AppController(
        bundleInitializer: () => bundleCompleter.future,
        sourceResolver: PmTilesSourceResolver(
          httpGet: (_) async => '[{"key":"20261126.pmtiles"}]',
        ),
        currentPositionProvider: () async => const GeoCoordinate(
          latitude: 19.4338,
          longitude: -99.1412,
        ),
      );
      addTearDown(controller.dispose);

      String? capturedStyleJson;
      GeoCoordinate? capturedCenter;
      bool? capturedLocationEnabled;

      await tester.pumpWidget(
        MasMobilidadApp(
          controller: controller,
          mapBuilder: (context, styleJson, center, locationEnabled, _) {
            capturedStyleJson = styleJson;
            capturedCenter = center;
            capturedLocationEnabled = locationEnabled;
            return const SizedBox.expand(
              key: Key('fake_map_view'),
            );
          },
        ),
      );

      // Loading indicator is shown while backend initialization is pending.
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byIcon(Icons.map), findsOneWidget);
      expect(find.byType(Text), findsNothing);

      // Finish in-memory bundle initialization and pump frames to render map.
      final bundle = await _createInMemoryBundle();
      bundleCompleter.complete(bundle);
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('fake_map_view')), findsOneWidget);
      expect(find.byKey(const Key('route_status_banner')), findsOneWidget);
      expect(find.byKey(const Key('bootleg_control_dock')), findsOneWidget);
      expect(find.byType(Text), findsNothing);
      expect(find.byIcon(Icons.cloud_done), findsOneWidget);
      expect(capturedLocationEnabled, isTrue);
      expect(
        capturedCenter,
        const GeoCoordinate(latitude: 19.4338, longitude: -99.1412),
      );
      expect(
        capturedStyleJson,
        contains('pmtiles://https://build.protomaps.com/20261126.pmtiles'),
      );
      expect(capturedStyleJson, contains('#005BBB'));

      // Cycle through all 4 mobility profiles.
      expect(controller.mobilityProfile, MobilityProfile.manualWheelchair);
      expect(find.byIcon(Icons.accessible), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile_toggle_button')));
      await tester.pump();
      expect(controller.mobilityProfile, MobilityProfile.electricWheelchair);
      expect(find.byIcon(Icons.accessible_forward), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile_toggle_button')));
      await tester.pump();
      expect(controller.mobilityProfile, MobilityProfile.crutchesOrWalker);
      expect(find.byIcon(Icons.elderly), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile_toggle_button')));
      await tester.pump();
      expect(
        controller.mobilityProfile,
        MobilityProfile.olderAdultOrTemporary,
      );
      expect(find.byIcon(Icons.directions_walk), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile_toggle_button')));
      await tester.pump();
      expect(controller.mobilityProfile, MobilityProfile.manualWheelchair);

      // Cycle through ColorVisionModes and verify styleJson updates colors.
      expect(controller.colorVisionMode, ColorVisionMode.universalDefault);

      await tester.tap(find.byKey(const Key('palette_toggle_button')));
      await tester.pump();
      expect(
        controller.colorVisionMode,
        ColorVisionMode.protanopiaDeuteranopia,
      );

      await tester.tap(find.byKey(const Key('palette_toggle_button')));
      await tester.pump();
      expect(controller.colorVisionMode, ColorVisionMode.tritanopia);
      expect(capturedStyleJson, contains('#007A78'));

      await tester.tap(find.byKey(const Key('palette_toggle_button')));
      await tester.pump();
      expect(controller.colorVisionMode, ColorVisionMode.achromatopsia);
      expect(capturedStyleJson, contains('#9CA3AF'));
    },
  );

  testWidgets(
    'Icon-driven dock supports barrier reporting, route banner updates, accessibility sheet, route selector, navigation HUD, diagnostics, P2P, and sync',
    (WidgetTester tester) async {
      final tempDir = Directory.systemTemp.createTempSync('mas_mov_widget_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final controller = AppController(
        bundleInitializer: () => _createInMemoryBundle(tempDir: tempDir),
        sourceResolver: PmTilesSourceResolver(
          httpGet: (_) async => '[{"key":"20261126.pmtiles"}]',
        ),
        currentPositionProvider: () async => const GeoCoordinate(
          latitude: 19.4338,
          longitude: -99.1412,
        ),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MasMobilidadApp(
          controller: controller,
          mapBuilder: (context, styleJson, center, locationEnabled, _) {
            return const SizedBox.expand(
              key: Key('fake_map_view'),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      // 0. Open ProfileAndPaletteSheet directly and select profile & Achromatopsia.
      await tester.tap(find.byKey(const Key('open_accessibility_sheet_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile_palette_sheet')), findsOneWidget);

      await tester.tap(
        find.byKey(
          Key('select_profile_${MobilityProfile.electricWheelchair.wireCode}'),
        ),
      );
      await tester.pump();
      expect(controller.mobilityProfile, MobilityProfile.electricWheelchair);

      await tester.tap(
        find.byKey(Key('select_palette_${ColorVisionMode.achromatopsia.name}')),
      );
      await tester.pump();
      expect(controller.colorVisionMode, ColorVisionMode.achromatopsia);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // Restore manualWheelchair + universalDefault via sheet.
      await tester.tap(find.byKey(const Key('open_accessibility_sheet_button')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          Key('select_profile_${MobilityProfile.manualWheelchair.wireCode}'),
        ),
      );
      await tester.tap(
        find.byKey(
          Key('select_palette_${ColorVisionMode.universalDefault.name}'),
        ),
      );
      await tester.pump();
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // 1. Open BarrierReportSheet and submit a Category C barrier with WebP.
      await tester.tap(find.byKey(const Key('open_report_sheet_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('barrier_report_sheet')), findsOneWidget);

      await tester.tap(
        find.byKey(
          const Key('barrier_choice_${PictogramCatalog.iconBanquetaCerrada}'),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('attach_webp_toggle')));
      await tester.pump();

      await tester.tap(find.byKey(const Key('submit_barrier_button')));
      await tester.pumpAndSettle();

      expect(
        controller.activeRoutePayload?.category,
        RouteCategory.categoryC,
      );
      expect(controller.pendingReportsCount, 1);

      final bannerFinder = find.byKey(const Key('route_status_banner'));
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.byIcon(Icons.block),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.byType(Text),
        ),
        findsWidgets,
      );

      // Toggle active iconographic navigation HUD from dock.
      await tester.tap(find.byKey(const Key('toggle_navigation_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('navigation_banner')), findsOneWidget);

      await tester.tap(find.byKey(const Key('stop_navigation_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('route_status_banner')), findsOneWidget);

      // Tap banner to open RouteAlertsSheet and confirm the submitted report.
      await tester.tap(bannerFinder);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('route_alerts_sheet')), findsOneWidget);
      expect(find.byIcon(Icons.photo_camera), findsOneWidget);

      final reportId = controller.routeReports.first.reportId;
      await tester.tap(find.byKey(Key('confirm_report_$reportId')));
      await tester.pumpAndSettle();
      expect(controller.routeReports.first.confirmationsCount, 2);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // Open RouteSelectorSheet and switch to an optimal alternative route, then back.
      await tester.tap(find.byKey(const Key('open_routes_sheet_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('route_selector_sheet')), findsOneWidget);

      await tester.tap(find.byKey(const Key('route_choice_RUTA-ALAMEDA-018')));
      await tester.pumpAndSettle();
      expect(controller.activeRouteId, 'RUTA-ALAMEDA-018');

      await tester.tap(find.byKey(const Key('open_routes_sheet_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('route_choice_RUTA-CENTRO-042')));
      await tester.pumpAndSettle();
      expect(controller.activeRouteId, 'RUTA-CENTRO-042');

      // 2. Open DiagnosticsSheet, simulate anomaly trace, toggle P2P, broadcast,
      // and run async sync.
      await tester.tap(find.byKey(const Key('open_diagnostics_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('diagnostics_sheet')), findsOneWidget);

      await tester.tap(find.byKey(const Key('simulate_anomaly_button')));
      await tester.pumpAndSettle();
      expect(controller.unsyncedTracesCount, 1);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('toggle_p2p_button')));
      await tester.pumpAndSettle();
      expect(controller.isP2pActive, isTrue);

      await tester.tap(find.byKey(const Key('open_diagnostics_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('broadcast_p2p_modal_button')));
      await tester.pumpAndSettle();
      expect(controller.p2pStats?.sentCount, greaterThanOrEqualTo(1));

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('run_sync_button')));
      await tester.pumpAndSettle();

      expect(controller.pendingReportsCount, 0);
      expect(controller.unsyncedTracesCount, 0);
    },
  );
}
