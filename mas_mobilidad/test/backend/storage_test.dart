import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mas_mobilidad/backend/backend.dart';

void main() {
  Future<void> verifyRepositoryContract(LocalDatabaseRepository repo) async {
    const payloadWheelchair = RouteAccessibilityPayload(
      routeId: 'RUTA-01',
      category: RouteCategory.categoryC,
      routeStatusIconCode: PictogramCatalog.iconRojoSillaRuedas,
      confidenceScore: 0.91,
      mobilityProfile: MobilityProfile.manualWheelchair,
      routeAttributeIconCodes: [],
      segmentAlerts: [],
    );
    const payloadCrutches = RouteAccessibilityPayload(
      routeId: 'RUTA-01',
      category: RouteCategory.categoryB,
      routeStatusIconCode: PictogramCatalog.iconEstadoPrecaucion,
      confidenceScore: 0.87,
      mobilityProfile: MobilityProfile.crutchesOrWalker,
      routeAttributeIconCodes: [PictogramCatalog.iconAnchoMinimoOk],
      segmentAlerts: [],
    );

    await repo.saveRoutePayload(payloadWheelchair);
    await repo.saveRoutePayload(payloadCrutches);

    final loadedWheelchair = await repo.getRoutePayload(
      'RUTA-01',
      profile: MobilityProfile.manualWheelchair,
    );
    final loadedCrutches = await repo.getRoutePayload(
      'RUTA-01',
      profile: MobilityProfile.crutchesOrWalker,
    );
    expect(loadedWheelchair?.category, RouteCategory.categoryC);
    expect(loadedCrutches?.category, RouteCategory.categoryB);
    expect((await repo.listRoutePayloads()).length, 2);

    const report = BarrierReport(
      reportId: 'REP-1',
      routeId: 'RUTA-01',
      coordinate: GeoCoordinate(latitude: 19.43, longitude: -99.14),
      barrierIconCode: PictogramCatalog.iconEscalonSinRampa,
      severityIconCode: PictogramCatalog.iconBloqueoRojo,
      profile: MobilityProfile.manualWheelchair,
      estimatedClearanceMeters: 1.2,
      createdAtEpochMs: 1700000000000,
    );
    await repo.saveBarrierReport(report);
    final confirmed = await repo.incrementReportConfirmation('REP-1');
    expect(confirmed?.confirmationsCount, 2);

    await repo.updateReportSyncStatus('REP-1', SyncStatus.syncedCloud);
    final syncedReports =
        await repo.listBarrierReports(status: SyncStatus.syncedCloud);
    expect(syncedReports.length, 1);

    const trace = GnssTrace(
      traceId: 'TR-1',
      profile: MobilityProfile.manualWheelchair,
      points: [],
      anomalies: [],
      startedAtEpochMs: 1000,
      endedAtEpochMs: 2000,
    );
    await repo.saveGnssTrace(trace);
    expect((await repo.listGnssTraces(onlyUnsynced: true)).length, 1);
    await repo.markTraceSynced('TR-1');
    expect((await repo.listGnssTraces(onlyUnsynced: true)), isEmpty);

    await repo.setLastSyncEpochMs(1700000012345);
    expect(await repo.getLastSyncEpochMs(), 1700000012345);
  }

  group('Storage Repositories & SQLite Schema', () {
    test('InMemoryLocalStore satisfies full repository contract', () async {
      final store = InMemoryLocalStore();
      await verifyRepositoryContract(store);
      await store.clearAll();
      expect(await store.listRoutePayloads(), isEmpty);
    });

    test('JsonFileLocalStore persists atomically and reloads from disk',
        () async {
      final tempDir =
          await Directory.systemTemp.createTemp('mas_mobilidad_store_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final storeA = JsonFileLocalStore.inDirectory(tempDir.path);
      await verifyRepositoryContract(storeA);

      // Simulate cold app restart with a fresh JsonFileLocalStore instance.
      final storeB = JsonFileLocalStore.inDirectory(tempDir.path);
      final reloadedRoute = await storeB.getRoutePayload(
        'RUTA-01',
        profile: MobilityProfile.manualWheelchair,
      );
      expect(reloadedRoute?.confidenceScore, 0.91);
      expect(
        (await storeB.getBarrierReport('REP-1'))?.confirmationsCount,
        2,
      );
      expect(await storeB.getLastSyncEpochMs(), 1700000012345);
    });

    test('SqliteSchema defines canonical tables and indexes', () {
      expect(SqliteSchema.schemaVersion, 1);
      final ddl = SqliteSchema.allInitializationStatements.join('\n');
      expect(ddl, contains('CREATE TABLE IF NOT EXISTS routes'));
      expect(ddl, contains('CREATE TABLE IF NOT EXISTS barrier_reports'));
      expect(ddl, contains('CREATE TABLE IF NOT EXISTS gnss_traces'));
      expect(ddl, contains('CREATE TABLE IF NOT EXISTS sync_metadata'));
      expect(ddl, contains('idx_reports_route_status'));
    });
  });
}
