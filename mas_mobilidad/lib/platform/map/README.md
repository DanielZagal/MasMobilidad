# +Movilidad MapLibre + PMTiles Platform (`lib/platform/map/`)

Provides offline-first `PMTiles` source resolution and 100% icon-driven, colorblind-safe MapLibre v8 JSON style generation on top of `lib/backend/`.

## Module Map

| Submodule | File | Responsibility | Backend / Package Dependency | Unit Test |
| --- | --- | --- | --- | --- |
| **Source Resolver** | `pmtiles_online_resolver.dart` | Offline `.pmtiles` pack precedence + Protomaps `builds.json` discovery & fallback | `PmTilesCatalog`, `dart:io`, `dart:convert` | `test/platform/map/pmtiles_style_test.dart` |
| **Style Builder** | `pmtiles_style_builder.dart` | Colorblind-safe MapLibre v8 JSON for Protomaps v4 vector layers (zero glyphs/symbols) | `AccessibilityPalette`, `dart:convert` | `test/platform/map/pmtiles_style_test.dart` |
| **Barrel Export** | `map_platform.dart` | Exports `pmtiles_online_resolver.dart` and `pmtiles_style_builder.dart` | — | `test/platform/map/pmtiles_style_test.dart` |

## Verification Commands

```powershell
cd mas_mobilidad
flutter analyze lib/platform/map test/platform/map
flutter test test/platform/map/pmtiles_style_test.dart
```
