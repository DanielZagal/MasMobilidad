import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mas_mobilidad/backend/backend.dart';
import 'package:mas_mobilidad/platform/offline/offline_platform.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('OfflinePathsResolver & SqliteLocalStore (Real SQLite FFI)', () {
    test('OfflinePathsResolver creates sandbox directories', () async {
      final tempDir =
          await Directory.systemTemp.createTemp('mas_movilidad_paths_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final paths = await OfflinePathsResolver.resolve(
        documentsDirectoryProvider: () async => tempDir,
      );

      expect(Directory(paths.rootDirectoryPath).existsSync(), isTrue);
      expect(Directory(paths.webpEvidenceDirectoryPath).existsSync(), isTrue);
      expect(Directory(paths.pmTilesDirectoryPath).existsSync(), isTrue);
      expect(paths.sqliteDatabasePath, endsWith('mas_movilidad.db'));
    });

    test('Persists routes, reports with WebP evidence, and GNSS traces to disk',
        () async {
      final tempDir =
          await Directory.systemTemp.createTemp('mas_movilidad_sqlite_');
      final paths = await OfflinePathsResolver.resolve(
        documentsDirectoryProvider: () async => tempDir,
      );

      var store = await SqliteLocalStore.open(
        databasePath: paths.sqliteDatabasePath,
        databaseFactory: databaseFactoryFfi,
      );

      addTearDown(() async {
        await store.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      const payloadWheelchair = RouteAccessibilityPayload(
        routeId: 'RUTA-SQL-01',
        category: RouteCategory.categoryB,
        routeStatusIconCode: PictogramCatalog.iconAmarilloSillaRuedas,
        confidenceScore: 0.91,
        mobilityProfile: MobilityProfile.manualWheelchair,
        routeAttributeIconCodes: [PictogramCatalog.iconRampaContinua],
        segmentAlerts: [
          SegmentAlert(
            coordinate: GeoCoordinate(latitude: 19.4338, longitude: -99.1412),
            barrierIconCode: PictogramCatalog.iconEstrechamientoBanqueta,
            severityIconCode: PictogramCatalog.iconPrecaucionAmarillo,
            distanceMeters: 22,
            clearanceWidthMeters: 1.25,
            maneuverIconCode: PictogramCatalog.iconMantenerIzquierda,
          ),
        ],
      );

      const payloadCrutches = RouteAccessibilityPayload(
        routeId: 'RUTA-SQL-01',
        category: RouteCategory.categoryA,
        routeStatusIconCode: PictogramCatalog.iconEstadoOptimo,
        confidenceScore: 0.96,
        mobilityProfile: MobilityProfile.crutchesOrWalker,
        routeAttributeIconCodes: [PictogramCatalog.iconAnchoMinimoOk],
        segmentAlerts: [],
      );

      await store.saveRoutePayload(payloadWheelchair);
      await store.saveRoutePayload(payloadCrutches);

      const report = BarrierReport(
        reportId: 'REP-SQL-1',
        routeId: 'RUTA-SQL-01',
        coordinate: GeoCoordinate(latitude: 19.4338, longitude: -99.1412),
        barrierIconCode: PictogramCatalog.iconEstrechamientoBanqueta,
        severityIconCode: PictogramCatalog.iconPrecaucionAmarillo,
        profile: MobilityProfile.manualWheelchair,
        estimatedClearanceMeters: 1.25,
        slopePercent: 4.5,
        stepHeightCm: 0.0,
        photoEvidence: PhotoEvidence(
          evidenceId: 'ev-sql-1',
          localFilePath: 'ev-sql-1.webp',
          byteSize: 48,
          widthPx: 640,
          heightPx: 480,
          checksumHex: '0123456789abcdef',
          base64Data: 'UklGRgAAAFdFQlA=',
        ),
        createdAtEpochMs: 1700000001000,
      );

      await store.saveBarrierReport(report);
      final incremented = await store.incrementReportConfirmation('REP-SQL-1');
      expect(incremented?.confirmationsCount, 2);
      await store.updateReportSyncStatus('REP-SQL-1', SyncStatus.syncedCloud);

      const trace = GnssTrace(
        traceId: 'TRACE-SQL-1',
        profile: MobilityProfile.manualWheelchair,
        points: [
          GnssPoint(
            coordinate: GeoCoordinate(latitude: 19.4338, longitude: -99.1412),
            timestampEpochMs: 1000,
            speedMetersPerSecond: 1.1,
            headingDegrees: 90,
          ),
        ],
        anomalies: [
          TelemetryAnomaly(
            type: TelemetryAnomalyType.suddenStop,
            coordinate: GeoCoordinate(latitude: 19.4338, longitude: -99.1412),
            timestampEpochMs: 9000,
            magnitude: 10.0,
            recommendedIconCode: PictogramCatalog.iconObstaculoTemporal,
          ),
        ],
        startedAtEpochMs: 1000,
        endedAtEpochMs: 9000,
      );

      await store.saveGnssTrace(trace);
      await store.setLastSyncEpochMs(1700000099999);

      // Reopen database from disk to verify real SQLite durability.
      await store.close();
      store = await SqliteLocalStore.open(
        databasePath: paths.sqliteDatabasePath,
        databaseFactory: databaseFactoryFfi,
      );

      final reloadedRoute = await store.getRoutePayload(
        'RUTA-SQL-01',
        profile: MobilityProfile.manualWheelchair,
      );
      expect(reloadedRoute?.category, RouteCategory.categoryB);
      expect(reloadedRoute?.segmentAlerts.length, 1);
      expect((await store.listRoutePayloads()).length, 2);

      final reloadedReport = await store.getBarrierReport('REP-SQL-1');
      expect(reloadedReport?.confirmationsCount, 2);
      expect(reloadedReport?.syncStatus, SyncStatus.syncedCloud);
      expect(reloadedReport?.photoEvidence?.checksumHex, '0123456789abcdef');
      expect(reloadedReport?.photoEvidence?.base64Data, 'UklGRgAAAFdFQlA=');

      final unsyncedTraces = await store.listGnssTraces(onlyUnsynced: true);
      expect(unsyncedTraces.length, 1);
      expect(unsyncedTraces.first.anomalies.length, 1);

      await store.markTraceSynced('TRACE-SQL-1');
      expect(await store.listGnssTraces(onlyUnsynced: true), isEmpty);
      expect(await store.getLastSyncEpochMs(), 1700000099999);

      await store.clearAll();
      expect(await store.listRoutePayloads(), isEmpty);
      expect(await store.listBarrierReports(), isEmpty);
      expect(await store.listGnssTraces(), isEmpty);
      expect(await store.getLastSyncEpochMs(), isNull);
    });
  });
}
