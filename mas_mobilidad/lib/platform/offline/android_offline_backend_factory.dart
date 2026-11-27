/// Module: platform/offline/android_offline_backend_factory.dart
/// Responsibility: Composition factory wiring the pure-Dart [MasMobilidadBackend]
///   with all Android offline platform adapters ([SqliteLocalStore],
///   [OfflinePaths], [GeolocatorGnssAdapter], [FlutterWebpEncoder], and
///   [AndroidNearbyTransport]).
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Single entry point to assemble the offline-first Android
///     client services before building UI layers.
/// Verification: Covered by `test/platform/offline/android_nearby_transport_test.dart`.
library;

import 'package:mas_mobilidad/backend/backend.dart';
import 'package:sqflite/sqflite.dart';

import 'media/flutter_webp_encoder.dart';
import 'p2p/android_nearby_transport.dart';
import 'storage/offline_paths.dart';
import 'storage/sqlite_local_store.dart';
import 'telemetry/geolocator_gnss_adapter.dart';

/// Assembled offline backend + Android hardware/storage adapters.
class AndroidOfflineBackendBundle {
  final MasMobilidadBackend backend;
  final SqliteLocalStore sqliteStore;
  final GeolocatorGnssAdapter gnssAdapter;
  final OfflinePaths paths;

  const AndroidOfflineBackendBundle({
    required this.backend,
    required this.sqliteStore,
    required this.gnssAdapter,
    required this.paths,
  });

  /// Releases GNSS subscriptions, P2P radios, and the SQLite connection.
  Future<void> dispose() async {
    await gnssAdapter.dispose();
    await backend.dispose();
    await sqliteStore.close();
  }
}

/// Initializes the offline-first Android service stack cleanly before UI mount.
abstract final class AndroidOfflineBackendFactory {
  static Future<AndroidOfflineBackendBundle> initialize({
    BackendConfig? config,
    String localDeviceName = 'masmovilidad-android',
    OfflinePaths? paths,
    DatabaseFactory? databaseFactory,
    GeolocatorGateway geolocatorGateway = const PluginGeolocatorGateway(),
    NearbyConnectionsGateway? nearbyGateway,
    WebpCompressDelegate? webpCompressDelegate,
    HttpTransport? httpTransport,
    void Function(String message)? onLog,
  }) async {
    final resolvedPaths = paths ?? await OfflinePathsResolver.resolve();
    final baseConfig = config ?? BackendConfig.fromEnvironment();
    final resolvedConfig = BackendConfig(
      geminiApiKey: baseConfig.geminiApiKey,
      geminiModel: baseConfig.geminiModel,
      geminiBaseUrl: baseConfig.geminiBaseUrl,
      maxPayloadBytes: baseConfig.maxPayloadBytes,
      maxEvidenceImageBytes: baseConfig.maxEvidenceImageBytes,
      p2pServiceId: baseConfig.p2pServiceId,
      storageDirectoryPath: resolvedPaths.rootDirectoryPath,
      requestTimeout: baseConfig.requestTimeout,
      simulateGemini: baseConfig.simulateGemini,
      simulatedGeminiLatency: baseConfig.simulatedGeminiLatency,
    );

    final sqliteStore = await SqliteLocalStore.open(
      databasePath: resolvedPaths.sqliteDatabasePath,
      databaseFactory: databaseFactory,
    );

    final webpEncoder = webpCompressDelegate != null
        ? FlutterWebpEncoder(compressDelegate: webpCompressDelegate)
        : const FlutterWebpEncoder();

    final nearbyTransport = AndroidNearbyTransport(
      localEndpointId: localDeviceName,
      gateway: nearbyGateway,
      maxPayloadBytes: resolvedConfig.maxPayloadBytes,
      onLog: onLog,
    );

    final backend = MasMobilidadBackend.create(
      config: resolvedConfig,
      repository: sqliteStore,
      p2pTransport: nearbyTransport,
      webpEncoder: webpEncoder,
      httpTransport: httpTransport,
      onLog: onLog,
    );

    final gnssAdapter = GeolocatorGnssAdapter(
      recorder: backend.traceRecorder,
      gateway: geolocatorGateway,
      onLog: onLog,
    );

    return AndroidOfflineBackendBundle(
      backend: backend,
      sqliteStore: sqliteStore,
      gnssAdapter: gnssAdapter,
      paths: resolvedPaths,
    );
  }
}
