/// Module: platform/map/map_platform.dart
/// Responsibility: Barrel export for +Movilidad MapLibre + PMTiles platform
///   source resolution and colorblind-safe style generation.
/// +Movilidad Spec Alignment:
///   - Section 2, 3, 4 & 5: Exposes `PmTilesSourceResolver` and
///     `PmTilesStyleBuilder` for offline/online icon-only vector map rendering.
/// Verification: Covered by `test/platform/map/pmtiles_style_test.dart`.
library;

export 'pmtiles_online_resolver.dart';
export 'pmtiles_style_builder.dart';
