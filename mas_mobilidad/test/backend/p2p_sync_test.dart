import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mas_mobilidad/backend/backend.dart';

void main() {
  group('P2P Offline Sync (Nearby Connections Simulator)', () {
    test('Transfers < 15 KB payload between offline peers and deduplicates',
        () async {
      final mesh = LoopbackNearbyMesh();
      final repoA = InMemoryLocalStore();
      final repoB = InMemoryLocalStore();

      final p2pA = P2pSyncManager(
        repository: repoA,
        transport: mesh.createPeer('device-a'),
      );
      final p2pB = P2pSyncManager(
        repository: repoB,
        transport: mesh.createPeer('device-b'),
      );
      addTearDown(() async {
        await p2pA.stop();
        await p2pB.stop();
      });

      await p2pA.start();
      await p2pB.start();

      const payload = RouteAccessibilityPayload(
        routeId: 'RUTA-P2P-01',
        category: RouteCategory.categoryB,
        routeStatusIconCode: PictogramCatalog.iconAmarilloSillaRuedas,
        confidenceScore: 0.84,
        mobilityProfile: MobilityProfile.manualWheelchair,
        routeAttributeIconCodes: [PictogramCatalog.iconRampaContinua],
        segmentAlerts: [
          SegmentAlert(
            coordinate: GeoCoordinate(latitude: 19.4338, longitude: -99.1412),
            barrierIconCode: PictogramCatalog.iconEstrechamientoBanqueta,
            severityIconCode: PictogramCatalog.iconPrecaucionAmarillo,
            distanceMeters: 15,
            clearanceWidthMeters: 1.4,
            maneuverIconCode: PictogramCatalog.iconMantenerIzquierda,
          ),
        ],
      );

      await p2pA.broadcastRoutePayload(payload);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final storedOnB = await repoB.getRoutePayload(
        'RUTA-P2P-01',
        profile: MobilityProfile.manualWheelchair,
      );
      expect(storedOnB, isNotNull);
      expect(storedOnB!.confidenceScore, 0.84);
      expect(p2pA.stats.sentCount, 1);
      expect(p2pB.stats.receivedAcceptedCount, 1);

      // Re-broadcasting identical payload is counted as duplicate on B.
      await p2pA.broadcastRoutePayload(payload);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(p2pB.stats.receivedDuplicateCount, 1);
    });

    test('Rejects oversize (>= 15 KB) and malformed packets without crashing',
        () async {
      final mesh = LoopbackNearbyMesh();
      final transportA = mesh.createPeer('rogue-peer');
      final transportB = mesh.createPeer('listener-peer');
      final repoB = InMemoryLocalStore();

      final p2pB = P2pSyncManager(
        repository: repoB,
        transport: transportB,
      );
      addTearDown(() async {
        await p2pB.stop();
        await transportA.dispose();
        await transportB.dispose();
      });

      await transportA.startAdvertising('com.masmovilidad.p2p');
      await p2pB.start();

      // Oversize packet (>= 15360 bytes)
      await transportA.broadcastBytes(Uint8List(16000));
      // Malformed JSON packet
      await transportA.broadcastBytes(
        Uint8List.fromList(utf8.encode('{"not":"valid_contract"}')),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(p2pB.stats.receivedRejectedCount, 2);
      expect(await repoB.listRoutePayloads(), isEmpty);
    });

    test('Escalates stored route category when peer reports a confirmed block',
        () async {
      final mesh = LoopbackNearbyMesh();
      final repoA = InMemoryLocalStore();
      final repoB = InMemoryLocalStore();

      // Peer B initially holds an optimal Category A version.
      await repoB.saveRoutePayload(
        const RouteAccessibilityPayload(
          routeId: 'RUTA-MERGE-01',
          category: RouteCategory.categoryA,
          routeStatusIconCode: PictogramCatalog.iconVerdeSillaRuedas,
          confidenceScore: 0.90,
          mobilityProfile: MobilityProfile.manualWheelchair,
          routeAttributeIconCodes: [PictogramCatalog.iconRampaContinua],
          segmentAlerts: [],
        ),
      );

      final p2pA = P2pSyncManager(
        repository: repoA,
        transport: mesh.createPeer('peer-a'),
      );
      final p2pB = P2pSyncManager(
        repository: repoB,
        transport: mesh.createPeer('peer-b'),
      );
      addTearDown(() async {
        await p2pA.stop();
        await p2pB.stop();
      });

      await p2pA.start();
      await p2pB.start();

      await p2pA.broadcastRoutePayload(
        const RouteAccessibilityPayload(
          routeId: 'RUTA-MERGE-01',
          category: RouteCategory.categoryC,
          routeStatusIconCode: PictogramCatalog.iconRojoSillaRuedas,
          confidenceScore: 0.78,
          mobilityProfile: MobilityProfile.manualWheelchair,
          routeAttributeIconCodes: [],
          segmentAlerts: [],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final mergedOnB = await repoB.getRoutePayload(
        'RUTA-MERGE-01',
        profile: MobilityProfile.manualWheelchair,
      );
      expect(mergedOnB?.category, RouteCategory.categoryC);
    });
  });
}
