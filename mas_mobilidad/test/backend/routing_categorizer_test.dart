import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mas_mobilidad/backend/backend.dart';

void main() {
  group('Routing Categorizer & PMTiles Catalog', () {
    const categorizer = AccessibilityCategorizer();

    test('Categorizes same step report differently by mobility profile', () {
      const stepReport = BarrierReport(
        reportId: 'REP-STEP',
        routeId: 'RUTA-JUAREZ-01',
        coordinate: GeoCoordinate(latitude: 19.434, longitude: -99.145),
        barrierIconCode: PictogramCatalog.iconEscalonSinRampa,
        severityIconCode: PictogramCatalog.iconPrecaucionAmarillo,
        profile: MobilityProfile.manualWheelchair,
        estimatedClearanceMeters: 1.5,
        stepHeightCm: 4.0,
        createdAtEpochMs: 1700000000000,
      );

      // Manual wheelchair cannot traverse a step without a ramp -> Category C.
      final wheelchairPayload = categorizer.categorizeRoute(
        routeId: 'RUTA-JUAREZ-01',
        profile: MobilityProfile.manualWheelchair,
        reports: [stepReport],
      );
      expect(wheelchairPayload.category, RouteCategory.categoryC);
      expect(
        wheelchairPayload.routeStatusIconCode,
        PictogramCatalog.iconRojoSillaRuedas,
      );
      expect(wheelchairPayload.utf8ByteSize, lessThan(15360));

      // Crutches/walker tolerates up to 5.0 cm step -> Category B caution.
      final crutchesPayload = categorizer.categorizeRoute(
        routeId: 'RUTA-JUAREZ-01',
        profile: MobilityProfile.crutchesOrWalker,
        reports: [stepReport],
      );
      expect(crutchesPayload.category, RouteCategory.categoryB);
      expect(
        crutchesPayload.routeStatusIconCode,
        PictogramCatalog.iconEstadoPrecaucion,
      );
    });

    test('Clear route with no barriers yields Category A with attributes', () {
      final clearPayload = categorizer.categorizeRoute(
        routeId: 'RUTA-OPTIMA-99',
        profile: MobilityProfile.manualWheelchair,
        reports: const [],
      );
      expect(clearPayload.category, RouteCategory.categoryA);
      expect(
        clearPayload.routeAttributeIconCodes,
        containsAll([
          PictogramCatalog.iconRampaContinua,
          PictogramCatalog.iconPavimentoRegular,
          PictogramCatalog.iconAnchoMinimoOk,
        ]),
      );
    });

    test('PmTilesCatalog resolves geographic bounding boxes and offline files',
        () async {
      final tempDir =
          await Directory.systemTemp.createTemp('mas_mobilidad_pmtiles_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final localPackFile = File('${tempDir.path}/cdmx_centro.pmtiles');
      await localPackFile.writeAsBytes([1, 2, 3, 4]);

      final catalog = PmTilesCatalog()
        ..registerPack(
          PmTilesRegionPack(
            regionId: 'cdmx-centro',
            bounds: const GeoBoundingBox(
              minLatitude: 19.40,
              minLongitude: -99.18,
              maxLatitude: 19.46,
              maxLongitude: -99.10,
            ),
            localFilePath: localPackFile.path,
            sizeBytes: 4,
            versionTag: '2026.11',
          ),
        )
        ..registerPack(
          const PmTilesRegionPack(
            regionId: 'gdl-centro',
            bounds: GeoBoundingBox(
              minLatitude: 20.65,
              minLongitude: -103.38,
              maxLatitude: 20.70,
              maxLongitude: -103.32,
            ),
            localFilePath: '/nonexistent/gdl.pmtiles',
            sizeBytes: 1024,
            versionTag: '2026.11',
          ),
        );

      final matches = catalog.findPacksForCoordinate(
        const GeoCoordinate(latitude: 19.4338, longitude: -99.1412),
      );
      expect(matches.map((p) => p.regionId), ['cdmx-centro']);
      expect(
        catalog.listAvailableOfflinePacks().map((p) => p.regionId),
        ['cdmx-centro'],
      );
    });
  });
}
