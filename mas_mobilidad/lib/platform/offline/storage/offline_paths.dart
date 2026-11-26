/// Module: platform/offline/storage/offline_paths.dart
/// Responsibility: Resolves sandboxed offline storage directories and file
///   paths on Android using `path_provider` and `path`.
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Dedicated local paths for SQLite database, WebP barrier
///     evidence images, and offline `PMTiles` vector map archives.
/// Verification: Covered by `test/platform/offline/sqlite_local_store_test.dart`.
library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Immutable set of local filesystem paths used by the offline Android layer.
class OfflinePaths {
  /// Root application-owned directory for +Movilidad offline assets.
  final String rootDirectoryPath;

  /// Full file path to the local SQLite database (`mas_movilidad.db`).
  final String sqliteDatabasePath;

  /// Directory storing compressed `WebP` photographic barrier evidence.
  final String webpEvidenceDirectoryPath;

  /// Directory storing downloaded offline `.pmtiles` map packages.
  final String pmTilesDirectoryPath;

  const OfflinePaths({
    required this.rootDirectoryPath,
    required this.sqliteDatabasePath,
    required this.webpEvidenceDirectoryPath,
    required this.pmTilesDirectoryPath,
  });
}

/// Resolves and provisions [OfflinePaths] inside the device's app-documents
/// sandbox.
abstract final class OfflinePathsResolver {
  static Future<OfflinePaths> resolve({
    Future<Directory> Function()? documentsDirectoryProvider,
  }) async {
    final baseDir = await (documentsDirectoryProvider ??
        getApplicationDocumentsDirectory)();

    final rootPath = p.join(baseDir.path, 'mas_movilidad');
    final evidencePath = p.join(rootPath, 'evidence_webp');
    final pmTilesPath = p.join(rootPath, 'pmtiles');
    final dbPath = p.join(rootPath, 'mas_movilidad.db');

    await Directory(rootPath).create(recursive: true);
    await Directory(evidencePath).create(recursive: true);
    await Directory(pmTilesPath).create(recursive: true);

    return OfflinePaths(
      rootDirectoryPath: rootPath,
      sqliteDatabasePath: dbPath,
      webpEvidenceDirectoryPath: evidencePath,
      pmTilesDirectoryPath: pmTilesPath,
    );
  }
}
