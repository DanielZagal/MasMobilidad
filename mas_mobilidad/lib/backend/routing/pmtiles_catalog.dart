/// Module: routing/pmtiles_catalog.dart
/// Responsibility: Offline registry and bounding-box lookup for local `PMTiles`
///   pedestrian vector map packages.
/// +Movilidad Spec Alignment:
///   - Section 2, 3 & 7: Supports offline vector map package discovery and
///     local availability checks for `MapLibre Native + PMTiles`.
/// Verification: Covered by `test/backend/routing_categorizer_test.dart`.
library;

import 'dart:io';

import '../models/geo_coordinate.dart';

/// Axis-aligned geographic bounding box in WGS-84 coordinates.
class GeoBoundingBox {
  final double minLatitude;
  final double minLongitude;
  final double maxLatitude;
  final double maxLongitude;

  const GeoBoundingBox({
    required this.minLatitude,
    required this.minLongitude,
    required this.maxLatitude,
    required this.maxLongitude,
  });

  /// Returns `true` if [coordinate] falls inside or on the edges of this box.
  bool contains(GeoCoordinate coordinate) {
    return coordinate.latitude >= minLatitude &&
        coordinate.latitude <= maxLatitude &&
        coordinate.longitude >= minLongitude &&
        coordinate.longitude <= maxLongitude;
  }
}

/// Metadata describing an offline downloadable/installed `PMTiles` map pack.
class PmTilesRegionPack {
  final String regionId;
  final GeoBoundingBox bounds;
  final String localFilePath;
  final int sizeBytes;
  final String versionTag;

  const PmTilesRegionPack({
    required this.regionId,
    required this.bounds,
    required this.localFilePath,
    required this.sizeBytes,
    required this.versionTag,
  });

  /// Checks whether the `.pmtiles` archive currently exists on local storage.
  bool get isInstalledLocally => File(localFilePath).existsSync();
}

/// Manages registered offline `PMTiles` region archives.
class PmTilesCatalog {
  final Map<String, PmTilesRegionPack> _packs = {};

  /// Registers or updates a [PmTilesRegionPack] entry.
  void registerPack(PmTilesRegionPack pack) {
    _packs[pack.regionId] = pack;
  }

  /// Removes a pack by [regionId].
  bool removePack(String regionId) => _packs.remove(regionId) != null;

  /// Returns all registered packs whose bounding box covers [coordinate].
  List<PmTilesRegionPack> findPacksForCoordinate(GeoCoordinate coordinate) {
    return List.unmodifiable(
      _packs.values.where((pack) => pack.bounds.contains(coordinate)),
    );
  }

  /// Returns only packs confirmed present on the device's local filesystem.
  List<PmTilesRegionPack> listAvailableOfflinePacks() {
    return List.unmodifiable(
      _packs.values.where((pack) => pack.isInstalledLocally),
    );
  }

  /// Returns all registered region packs regardless of local download state.
  List<PmTilesRegionPack> listAllPacks() => List.unmodifiable(_packs.values);
}
