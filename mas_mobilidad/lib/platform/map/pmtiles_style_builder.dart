/// Module: platform/map/pmtiles_style_builder.dart
/// Responsibility: Builds high-contrast, colorblind-safe MapLibre v8 JSON
///   stylesheets targeting Protomaps v4 `PMTiles` vector layers without glyphs.
/// +Movilidad Spec Alignment:
///   - Section 4 & 5: 100% icon-driven (zero symbol/text layers or external
///     font fetches) and parameterized by [AccessibilityPalette].
/// Verification: Covered by `test/platform/map/pmtiles_style_test.dart`.
library;

import 'dart:convert';

import 'package:mas_mobilidad/backend/backend.dart';

/// Generates MapLibre GL v8 JSON style documents for `PMTiles` vector sources.
abstract final class PmTilesStyleBuilder {
  /// Builds an accessible MapLibre v8 JSON string for [pmtilesSourceUrl]
  /// styled with the colorblind-safe tokens from [palette].
  static String buildStyleJson({
    required String pmtilesSourceUrl,
    required AccessibilityPalette palette,
  }) {
    final backgroundHex = _toCssHex(palette.backgroundHex);
    final foregroundHex = _toCssHex(palette.foregroundHex);
    final optimalHex = _toCssHex(palette.optimalHex);
    final cautionHex = _toCssHex(palette.cautionHex);

    final landuseHex = _blendCssHex(
      palette.backgroundHex,
      palette.foregroundHex,
      0.06,
    );
    final waterHex = _blendCssHex(
      palette.backgroundHex,
      palette.foregroundHex,
      0.16,
    );
    final buildingHex = _blendCssHex(
      palette.backgroundHex,
      palette.foregroundHex,
      0.11,
    );
    final roadBaseHex = _blendCssHex(
      palette.backgroundHex,
      palette.foregroundHex,
      0.35,
    );

    final transitPaint = <String, Object>{
      'line-color': cautionHex,
      'line-width': 2.5,
      if (palette.usesPatternCue) 'line-dasharray': [4, 2],
    };

    final styleMap = <String, Object>{
      'version': 8,
      'name': 'mas_movilidad_accessible',
      'sources': <String, Object>{
        'protomaps': <String, Object>{
          'type': 'vector',
          'url': pmtilesSourceUrl,
        },
      },
      'layers': <Map<String, Object>>[
        <String, Object>{
          'id': 'earth',
          'type': 'fill',
          'source': 'protomaps',
          'source-layer': 'earth',
          'paint': <String, Object>{'fill-color': backgroundHex},
        },
        <String, Object>{
          'id': 'landuse',
          'type': 'fill',
          'source': 'protomaps',
          'source-layer': 'landuse',
          'paint': <String, Object>{
            'fill-color': landuseHex,
            'fill-opacity': 0.65,
          },
        },
        <String, Object>{
          'id': 'water',
          'type': 'fill',
          'source': 'protomaps',
          'source-layer': 'water',
          'paint': <String, Object>{'fill-color': waterHex},
        },
        <String, Object>{
          'id': 'buildings',
          'type': 'fill',
          'source': 'protomaps',
          'source-layer': 'buildings',
          'paint': <String, Object>{
            'fill-color': buildingHex,
            'fill-outline-color': foregroundHex,
          },
        },
        <String, Object>{
          'id': 'roads',
          'type': 'line',
          'source': 'protomaps',
          'source-layer': 'roads',
          'layout': <String, Object>{
            'line-cap': 'round',
            'line-join': 'round',
          },
          'paint': <String, Object>{
            'line-color': roadBaseHex,
            'line-width': 2.0,
          },
        },
        <String, Object>{
          'id': 'roads-pedestrian',
          'type': 'line',
          'source': 'protomaps',
          'source-layer': 'roads',
          'filter': <Object>[
            'any',
            <Object>[
              'in',
              <Object>['get', 'kind'],
              <Object>[
                'literal',
                <String>['path', 'pedestrian', 'footway'],
              ],
            ],
            <Object>[
              'in',
              <Object>['get', 'kind_detail'],
              <Object>[
                'literal',
                <String>['footway', 'pedestrian'],
              ],
            ],
          ],
          'layout': <String, Object>{
            'line-cap': 'round',
            'line-join': 'round',
          },
          'paint': <String, Object>{
            'line-color': optimalHex,
            'line-width': 3.5,
          },
        },
        <String, Object>{
          'id': 'transit',
          'type': 'line',
          'source': 'protomaps',
          'source-layer': 'transit',
          'layout': <String, Object>{
            'line-cap': 'round',
            'line-join': 'round',
          },
          'paint': transitPaint,
        },
        <String, Object>{
          'id': 'boundaries',
          'type': 'line',
          'source': 'protomaps',
          'source-layer': 'boundaries',
          'paint': <String, Object>{
            'line-color': foregroundHex,
            'line-width': 1.2,
            'line-dasharray': <int>[4, 3],
            'line-opacity': 0.7,
          },
        },
      ],
    };

    return jsonEncode(styleMap);
  }

  static String _toCssHex(int argbHex) {
    final rgb = (argbHex & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
    return '#${rgb.toUpperCase()}';
  }

  static String _blendCssHex(int baseArgb, int targetArgb, double factor) {
    final r1 = (baseArgb >> 16) & 0xFF;
    final g1 = (baseArgb >> 8) & 0xFF;
    final b1 = baseArgb & 0xFF;

    final r2 = (targetArgb >> 16) & 0xFF;
    final g2 = (targetArgb >> 8) & 0xFF;
    final b2 = targetArgb & 0xFF;

    final r = (r1 + ((r2 - r1) * factor)).round().clamp(0, 255);
    final g = (g1 + ((g2 - g1) * factor)).round().clamp(0, 255);
    final b = (b1 + ((b2 - b1) * factor)).round().clamp(0, 255);

    final packed = (r << 16) | (g << 8) | b;
    return _toCssHex(packed);
  }
}
