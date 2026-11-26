/// Module: test/widget_test.dart
/// Responsibility: Widget tests verifying +Movilidad's thin App Shell,
///   loading-to-map transition, 100% icon-driven HUD, mobility profile cycling,
///   and colorblind palette style updates without real SQLite disk or GPS/P2P
///   hardware plugins.
library;

import 'dart:async';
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

Future<AndroidOfflineBackendBundle> _createInMemoryBundle() {
  return AndroidOfflineBackendFactory.initialize(
    paths: const OfflinePaths(
      rootDirectoryPath: 'in_memory',
      sqliteDatabasePath: inMemoryDatabasePath,
      webpEvidenceDirectoryPath: 'in_memory/webp',
      pmTilesDirectoryPath: 'in_memory/pmtiles',
    ),
    databaseFactory: databaseFactoryFfiNoIsolate,
    geolocatorGateway: _FakeGeolocatorGateway(),
    nearbyGateway: _FakeNearbyGateway(),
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
}
