/// Module: test/platform/map/pmtiles_style_test.dart
/// Responsibility: Verifies offline-first `PMTiles` source resolution, remote
///   `builds.json` parsing and fallback, and MapLibre v8 style generation across
///   colorblind-safe palettes.
/// +Movilidad Spec Alignment:
///   - Section 2, 3, 4 & 5: Offline pack precedence, Protomaps fallback,
///     zero-glyph icon-only MapLibre JSON, and CVD palette hex tokens.
/// Verification: Run `flutter test test/platform/map/pmtiles_style_test.dart`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mas_mobilidad/backend/backend.dart';
import 'package:mas_mobilidad/platform/map/map_platform.dart';

void main() {
  group('PmTilesSourceResolver', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('pmtiles_resolver_test_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('prioritizes local offline .pmtiles pack over HTTP lookup', () async {
      final localArchive = File('${tempDir.path}/cdmx_centro.pmtiles')
        ..writeAsBytesSync(<int>[1, 2, 3, 4]);

      final catalog = PmTilesCatalog()
        ..registerPack(
          PmTilesRegionPack(
            regionId: 'cdmx_centro',
            bounds: const GeoBoundingBox(
              minLatitude: 19.3,
              minLongitude: -99.2,
              maxLatitude: 19.5,
              maxLongitude: -99.0,
            ),
            localFilePath: localArchive.path,
            sizeBytes: 4,
            versionTag: '20261126',
          ),
        );

      var httpCalled = false;
      final resolver = PmTilesSourceResolver(
        httpGet: (_) async {
          httpCalled = true;
          return '[{"key":"20261126.pmtiles"}]';
        },
      );

      final resolved = await resolver.resolve(catalog: catalog);

      expect(httpCalled, isFalse);
      expect(resolved.mode, PmTilesSourceMode.localOfflineFile);
      expect(resolved.buildKey, 'cdmx_centro');
      expect(resolved.sourceUrl, 'pmtiles://${Uri.file(localArchive.path)}');
    });

    test('parses builds.json and selects the latest build key', () async {
      final catalog = PmTilesCatalog();
      Uri? requestedUri;

      final resolver = PmTilesSourceResolver(
        httpGet: (uri) async {
          requestedUri = uri;
          return '[{"key":"20261125.pmtiles"},{"key":"20261126.pmtiles"}]';
        },
      );

      final resolved = await resolver.resolve(catalog: catalog);

      expect(
        requestedUri.toString(),
        PmTilesSourceResolver.buildsMetadataUrl,
      );
      expect(resolved.mode, PmTilesSourceMode.remoteOnlineStream);
      expect(resolved.buildKey, '20261126.pmtiles');
      expect(
        resolved.sourceUrl,
        'pmtiles://https://build.protomaps.com/20261126.pmtiles',
      );
    });

    test('falls back to default build on HTTP or network failure', () async {
      final catalog = PmTilesCatalog();
      final resolver = PmTilesSourceResolver(
        httpGet: (_) async => throw const SocketException('Offline'),
      );

      final resolved = await resolver.resolve(catalog: catalog);

      expect(resolved.mode, PmTilesSourceMode.remoteOnlineStream);
      expect(resolved.buildKey, PmTilesSourceResolver.defaultFallbackBuildKey);
      expect(resolved.sourceUrl, PmTilesSourceResolver.defaultFallbackUrl);
    });
  });

  group('PmTilesStyleBuilder', () {
    const testSourceUrl =
        'pmtiles://https://build.protomaps.com/20261126.pmtiles';

    final paletteCases = <({
      ColorVisionMode mode,
      String expectedOptimalHex,
      String expectedCautionHex,
      bool expectTransitDashArray,
    })>[
      (
        mode: ColorVisionMode.universalDefault,
        expectedOptimalHex: '#005BBB',
        expectedCautionHex: '#F2B705',
        expectTransitDashArray: false,
      ),
      (
        mode: ColorVisionMode.tritanopia,
        expectedOptimalHex: '#007A78',
        expectedCautionHex: '#D9483B',
        expectTransitDashArray: false,
      ),
      (
        mode: ColorVisionMode.achromatopsia,
        expectedOptimalHex: '#9CA3AF',
        expectedCautionHex: '#737373',
        expectTransitDashArray: true,
      ),
    ];

    for (final testCase in paletteCases) {
      test('builds icon-only MapLibre v8 JSON for ${testCase.mode}', () {
        final palette = AccessibilityPalette.forMode(testCase.mode);
        final rawJson = PmTilesStyleBuilder.buildStyleJson(
          pmtilesSourceUrl: testSourceUrl,
          palette: palette,
        );

        final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
        expect(decoded['version'], 8);
        expect(decoded['name'], 'mas_movilidad_accessible');
        expect(decoded.containsKey('glyphs'), isFalse);

        final sources = decoded['sources'] as Map<String, dynamic>;
        final protomaps = sources['protomaps'] as Map<String, dynamic>;
        expect(protomaps['type'], 'vector');
        expect(protomaps['url'], testSourceUrl);

        final layers = (decoded['layers'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        expect(layers.any((layer) => layer['type'] == 'symbol'), isFalse);

        final sourceLayers = layers
            .map((layer) => layer['source-layer'] as String)
            .toSet();
        expect(
          sourceLayers,
          containsAll(<String>[
            'earth',
            'landuse',
            'water',
            'buildings',
            'roads',
            'transit',
            'boundaries',
          ]),
        );

        final pedestrianLayer = layers.firstWhere(
          (layer) => layer['id'] == 'roads-pedestrian',
        );
        final pedestrianPaint =
            pedestrianLayer['paint'] as Map<String, dynamic>;
        expect(pedestrianPaint['line-color'], testCase.expectedOptimalHex);

        final transitLayer = layers.firstWhere(
          (layer) => layer['id'] == 'transit',
        );
        final transitPaint = transitLayer['paint'] as Map<String, dynamic>;
        expect(transitPaint['line-color'], testCase.expectedCautionHex);
        expect(
          transitPaint.containsKey('line-dasharray'),
          testCase.expectTransitDashArray,
        );
      });
    }
  });
}
