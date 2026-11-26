/// Module: platform/map/pmtiles_online_resolver.dart
/// Responsibility: Resolves the active `PMTiles` vector tile source URI with
///   offline-first local archive precedence and Protomaps daily-build fallback.
/// +Movilidad Spec Alignment:
///   - Section 2, 3 & 7: Prioritizes locally installed `.pmtiles` packs before
///     falling back to remote `pmtiles://` HTTP range streaming for MapLibre.
/// Verification: Covered by `test/platform/map/pmtiles_style_test.dart`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:mas_mobilidad/backend/backend.dart';

/// Active transport mode for a resolved `PMTiles` vector tile source.
enum PmTilesSourceMode {
  /// Served directly from a locally downloaded `.pmtiles` file on disk.
  localOfflineFile,

  /// Streamed over HTTPS via HTTP range requests from Protomaps CDN.
  remoteOnlineStream,
}

/// Immutable result of resolving a `PMTiles` source for MapLibre GL.
class ResolvedPmTilesSource {
  /// Full `pmtiles://` URI passed to the MapLibre vector source definition.
  final String sourceUrl;

  /// Whether the source resolves to a local file or remote CDN stream.
  final PmTilesSourceMode mode;

  /// Region pack identifier (offline) or Protomaps build key (online).
  final String buildKey;

  const ResolvedPmTilesSource({
    required this.sourceUrl,
    required this.mode,
    required this.buildKey,
  });
}

/// Resolves the best available `PMTiles` archive URL for MapLibre rendering.
class PmTilesSourceResolver {
  /// Protomaps public metadata index listing available daily `.pmtiles` builds.
  static const String buildsMetadataUrl =
      'https://build-metadata.protomaps.dev/builds.json';

  /// Base CDN URL serving Protomaps `.pmtiles` archives.
  static const String buildsCdnBaseUrl = 'https://build.protomaps.com/';

  /// Known-good fallback build filename used when metadata fetch fails.
  static const String defaultFallbackBuildKey = '20261126.pmtiles';

  /// Known-good fallback `pmtiles://` source URL used when offline and unlinked.
  static const String defaultFallbackUrl =
      'pmtiles://https://build.protomaps.com/20261126.pmtiles';

  final Future<String> Function(Uri uri)? _httpGet;
  final Duration _requestTimeout;

  /// Creates a resolver with an optional HTTP GET callback for testing.
  const PmTilesSourceResolver({
    this._httpGet,
    this._requestTimeout = const Duration(seconds: 6),
  });

  /// Resolves local offline packs first, then latest Protomaps build metadata,
  /// and falls back to [defaultFallbackUrl] if remote discovery fails.
  Future<ResolvedPmTilesSource> resolve({
    required PmTilesCatalog catalog,
  }) async {
    final offlinePacks = catalog.listAvailableOfflinePacks();
    if (offlinePacks.isNotEmpty) {
      final pack = offlinePacks.first;
      return ResolvedPmTilesSource(
        sourceUrl: 'pmtiles://${Uri.file(pack.localFilePath)}',
        mode: PmTilesSourceMode.localOfflineFile,
        buildKey: pack.regionId,
      );
    }

    try {
      final fetcher = _httpGet ?? _defaultHttpGet;
      final body = await fetcher(
        Uri.parse(buildsMetadataUrl),
      ).timeout(_requestTimeout);
      final buildKey = _extractLatestBuildKey(body);
      return ResolvedPmTilesSource(
        sourceUrl: 'pmtiles://$buildsCdnBaseUrl$buildKey',
        mode: PmTilesSourceMode.remoteOnlineStream,
        buildKey: buildKey,
      );
    } on Object catch (_) {
      return const ResolvedPmTilesSource(
        sourceUrl: defaultFallbackUrl,
        mode: PmTilesSourceMode.remoteOnlineStream,
        buildKey: defaultFallbackBuildKey,
      );
    }
  }

  String _extractLatestBuildKey(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! List || decoded.isEmpty) {
      throw const FormatException('Expected non-empty builds.json array');
    }

    final lastEntry = decoded.last;
    if (lastEntry is! Map) {
      throw const FormatException('Expected build entry object');
    }

    final key = lastEntry['key'];
    if (key is! String || key.isEmpty || !key.endsWith('.pmtiles')) {
      throw const FormatException('Invalid or missing .pmtiles build key');
    }

    return key;
  }

  Future<String> _defaultHttpGet(Uri uri) async {
    final client = HttpClient()..connectionTimeout = _requestTimeout;
    try {
      final request = await client.getUrl(uri).timeout(_requestTimeout);
      final response = await request.close().timeout(_requestTimeout);
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'Unexpected HTTP ${response.statusCode} fetching builds metadata',
          uri: uri,
        );
      }
      return await utf8.decoder.bind(response).join().timeout(_requestTimeout);
    } finally {
      client.close(force: true);
    }
  }
}
