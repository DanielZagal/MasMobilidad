import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mas_mobilidad/backend/backend.dart';
import 'package:mas_mobilidad/platform/offline/offline_platform.dart';
import 'package:nearby_connections/nearby_connections.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeNearbyGateway implements NearbyConnectionsGateway {
  bool advertisingStarted = false;
  bool discoveryStarted = false;
  bool stoppedAll = false;
  String? lastServiceId;

  OnEndpointFound? onEndpointFound;
  OnConnectionInitiated? advInitiated;
  OnConnectionResult? advResult;
  OnDisconnected? advDisconnected;

  OnConnectionInitiated? discInitiated;
  OnConnectionResult? discResult;
  OnDisconnected? discDisconnected;

  OnPayloadReceived? onPayloadReceived;

  final List<String> requestedEndpoints = [];
  final List<String> acceptedEndpoints = [];
  final List<(String, Uint8List)> sentPayloads = [];

  @override
  Future<bool> startAdvertising(
    String userNickName,
    Strategy strategy, {
    required String serviceId,
    required OnConnectionInitiated onConnectionInitiated,
    required OnConnectionResult onConnectionResult,
    required OnDisconnected onDisconnected,
  }) async {
    advertisingStarted = true;
    lastServiceId = serviceId;
    advInitiated = onConnectionInitiated;
    advResult = onConnectionResult;
    advDisconnected = onDisconnected;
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
    discoveryStarted = true;
    lastServiceId = serviceId;
    this.onEndpointFound = onEndpointFound;
    return true;
  }

  @override
  Future<bool> requestConnection(
    String userNickName,
    String endpointId, {
    required OnConnectionInitiated onConnectionInitiated,
    required OnConnectionResult onConnectionResult,
    required OnDisconnected onDisconnected,
  }) async {
    requestedEndpoints.add(endpointId);
    discInitiated = onConnectionInitiated;
    discResult = onConnectionResult;
    discDisconnected = onDisconnected;
    return true;
  }

  @override
  Future<bool> acceptConnection(
    String endpointId, {
    required OnPayloadReceived onPayloadReceived,
  }) async {
    acceptedEndpoints.add(endpointId);
    this.onPayloadReceived = onPayloadReceived;
    return true;
  }

  @override
  Future<void> sendBytesPayload(String endpointId, Uint8List bytes) async {
    sentPayloads.add((endpointId, bytes));
  }

  @override
  Future<void> stopAdvertising() async {}

  @override
  Future<void> stopDiscovery() async {}

  @override
  Future<void> stopAllEndpoints() async {
    stoppedAll = true;
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('AndroidNearbyTransport & AndroidOfflineBackendFactory', () {
    test('Handles discovery handshake, incoming < 15 KB sync, and broadcast',
        () async {
      final gateway = _FakeNearbyGateway();
      final repo = InMemoryLocalStore();
      final transport = AndroidNearbyTransport(
        localEndpointId: 'phone-alpha',
        gateway: gateway,
      );
      final p2p = P2pSyncManager(repository: repo, transport: transport);
      addTearDown(() async {
        await p2p.stop();
        await transport.dispose();
      });

      await p2p.start();
      expect(gateway.advertisingStarted, isTrue);
      expect(gateway.discoveryStarted, isTrue);

      // Simulate discovering a nearby +Movilidad device
      gateway.onEndpointFound?.call(
        'peer-42',
        'phone-beta',
        'com.masmovilidad.p2p',
      );
      await Future<void>.delayed(Duration.zero);
      expect(gateway.requestedEndpoints, ['peer-42']);

      // Simulate handshake initiation -> auto-accept -> CONNECTED
      gateway.discInitiated?.call(
        'peer-42',
        ConnectionInfo('phone-beta', '9999', true),
      );
      await Future<void>.delayed(Duration.zero);
      expect(gateway.acceptedEndpoints, ['peer-42']);

      gateway.discResult?.call('peer-42', Status.CONNECTED);
      expect(transport.connectedPeers, {'peer-42'});

      // Simulate receiving a valid < 15 KB route payload from peer-42
      const incomingPayload = RouteAccessibilityPayload(
        routeId: 'RUTA-NEARBY-01',
        category: RouteCategory.categoryC,
        routeStatusIconCode: PictogramCatalog.iconRojoSillaRuedas,
        confidenceScore: 0.93,
        mobilityProfile: MobilityProfile.manualWheelchair,
        routeAttributeIconCodes: [],
        segmentAlerts: [],
      );
      gateway.onPayloadReceived?.call(
        'peer-42',
        Payload(
          id: 101,
          type: PayloadType.BYTES,
          bytes: Uint8List.fromList(
            utf8.encode(incomingPayload.toCompactJsonString()),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final stored = await repo.getRoutePayload(
        'RUTA-NEARBY-01',
        profile: MobilityProfile.manualWheelchair,
      );
      expect(stored?.category, RouteCategory.categoryC);

      // Broadcast an outbound < 15 KB payload to connected peer-42
      await p2p.broadcastRoutePayload(
        incomingPayload.copyWith(routeId: 'RUTA-OUTBOUND-02'),
      );
      expect(gateway.sentPayloads.length, 1);
      expect(gateway.sentPayloads.first.$1, 'peer-42');

      // Simulate peer disconnect
      gateway.discDisconnected?.call('peer-42');
      expect(transport.connectedPeers, isEmpty);
    });

    test('Rejects oversize (>= 15 KB) outbound Nearby broadcasts', () async {
      final gateway = _FakeNearbyGateway();
      final transport = AndroidNearbyTransport(
        localEndpointId: 'phone-alpha',
        gateway: gateway,
      );
      addTearDown(transport.dispose);

      expect(
        () => transport.broadcastBytes(Uint8List(15360)),
        throwsA(isA<PayloadTooLargeException>()),
      );
    });

    test('AndroidOfflineBackendFactory wires SQLite FFI and offline adapters',
        () async {
      final tempDir =
          await Directory.systemTemp.createTemp('mas_movilidad_bundle_');
      final paths = await OfflinePathsResolver.resolve(
        documentsDirectoryProvider: () async => tempDir,
      );
      final fakeNearby = _FakeNearbyGateway();

      final bundle = await AndroidOfflineBackendFactory.initialize(
        paths: paths,
        databaseFactory: databaseFactoryFfi,
        nearbyGateway: fakeNearby,
      );
      addTearDown(() async {
        await bundle.dispose();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      expect(bundle.backend.repository, isA<SqliteLocalStore>());
      expect(bundle.backend.p2pTransport, isA<AndroidNearbyTransport>());
      expect(bundle.backend.geminiClient.isLiveMode, isFalse);

      await bundle.backend.repository.saveBarrierReport(
        const BarrierReport(
          reportId: 'REP-BUNDLE-1',
          routeId: 'RUTA-BUNDLE',
          coordinate: GeoCoordinate(latitude: 19.43, longitude: -99.14),
          barrierIconCode: PictogramCatalog.iconBanquetaCerrada,
          severityIconCode: PictogramCatalog.iconBloqueoRojo,
          profile: MobilityProfile.manualWheelchair,
          estimatedClearanceMeters: 0.0,
          createdAtEpochMs: 1700000000000,
        ),
      );

      final summary = await bundle.backend.syncCoordinator.runSyncCycle();
      expect(summary.routesAudited, 1);
      expect(
        (await bundle.sqliteStore.getRoutePayload(
          'RUTA-BUNDLE',
          profile: MobilityProfile.manualWheelchair,
        ))
            ?.category,
        RouteCategory.categoryC,
      );
    });
  });
}
