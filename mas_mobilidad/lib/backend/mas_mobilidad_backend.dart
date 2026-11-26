/// Module: mas_mobilidad_backend.dart
/// Responsibility: Composition root wiring all 9 +Movilidad non-UI backend
///   modules into a single human-readable, testable entry point before UI work.
/// +Movilidad Spec Alignment:
///   - Offline-first storage ([JsonFileLocalStore] or [InMemoryLocalStore]).
///   - GNSS telemetry & anomaly detection ([GnssTraceRecorder]).
///   - `WebP` evidence processing ([WebpEvidenceProcessor]).
///   - Profile-aware route categorization & `PMTiles` catalog.
///   - `Nearby Connections` P2P `< 15 KB` sync ([P2pSyncManager]).
///   - `Gemini 2.5 Flash` async sync with automatic mock fallback.
/// Verification: Covered across `test/backend/*_test.dart`.
library;

import 'core/core.dart';
import 'media/media.dart';
import 'models/models.dart';
import 'p2p/p2p.dart';
import 'routing/routing.dart';
import 'storage/storage.dart';
import 'sync/sync.dart';
import 'telemetry/telemetry.dart';

/// Top-level facade exposing all +Movilidad offline-first backend services.
class MasMobilidadBackend {
  final BackendConfig config;
  final LocalDatabaseRepository repository;
  final PayloadValidator payloadValidator;
  final GnssTraceRecorder traceRecorder;
  final WebpEvidenceProcessor evidenceProcessor;
  final AccessibilityCategorizer categorizer;
  final PmTilesCatalog pmTilesCatalog;
  final NearbyTransport p2pTransport;
  final P2pSyncManager p2pSyncManager;
  final GeminiAuditClient geminiClient;
  final AsyncSyncCoordinator syncCoordinator;

  MasMobilidadBackend._({
    required this.config,
    required this.repository,
    required this.payloadValidator,
    required this.traceRecorder,
    required this.evidenceProcessor,
    required this.categorizer,
    required this.pmTilesCatalog,
    required this.p2pTransport,
    required this.p2pSyncManager,
    required this.geminiClient,
    required this.syncCoordinator,
  });

  /// Creates a persistent backend instance using [repository] if provided,
  /// [JsonFileLocalStore] when [BackendConfig.storageDirectoryPath] is set, or
  /// [InMemoryLocalStore] otherwise. Automatically selects live Gemini 2.5
  /// Flash when `GEMINI_API_KEY` is configured or falls back to
  /// [MockGeminiAuditClient].
  factory MasMobilidadBackend.create({
    BackendConfig? config,
    LocalDatabaseRepository? repository,
    NearbyTransport? p2pTransport,
    WebpEncoder webpEncoder = const PassthroughWebpEncoder(),
    HttpTransport? httpTransport,
    void Function(String message)? onLog,
  }) {
    final resolvedConfig = config ?? BackendConfig.fromEnvironment();
    final resolvedRepository = repository ??
        (resolvedConfig.storageDirectoryPath != null
            ? JsonFileLocalStore.inDirectory(
                resolvedConfig.storageDirectoryPath!,
              )
            : InMemoryLocalStore());

    return _assemble(
      config: resolvedConfig,
      repository: resolvedRepository,
      p2pTransport: p2pTransport,
      webpEncoder: webpEncoder,
      httpTransport: httpTransport,
      onLog: onLog,
    );
  }

  /// Creates an ephemeral in-memory backend instance ideal for tests and local
  /// simulations without touching disk.
  factory MasMobilidadBackend.inMemory({
    BackendConfig? config,
    NearbyTransport? p2pTransport,
    WebpEncoder webpEncoder = const PassthroughWebpEncoder(),
    HttpTransport? httpTransport,
    void Function(String message)? onLog,
  }) {
    final resolvedConfig = config ?? const BackendConfig();
    return _assemble(
      config: resolvedConfig,
      repository: InMemoryLocalStore(),
      p2pTransport: p2pTransport,
      webpEncoder: webpEncoder,
      httpTransport: httpTransport,
      onLog: onLog,
    );
  }

  static MasMobilidadBackend _assemble({
    required BackendConfig config,
    required LocalDatabaseRepository repository,
    required NearbyTransport? p2pTransport,
    required WebpEncoder webpEncoder,
    required HttpTransport? httpTransport,
    required void Function(String message)? onLog,
  }) {
    final validator = PayloadValidator(maxBytes: config.maxPayloadBytes);
    final traceRecorder = GnssTraceRecorder(repository: repository);
    final evidenceProcessor = WebpEvidenceProcessor(
      encoder: webpEncoder,
      maxEvidenceBytes: config.maxEvidenceImageBytes,
    );
    final categorizer = AccessibilityCategorizer(
      maxPayloadBytes: config.maxPayloadBytes,
    );
    final pmTilesCatalog = PmTilesCatalog();
    final transport =
        p2pTransport ?? LoopbackNearbyMesh().createPeer('local-device');
    final p2pSyncManager = P2pSyncManager(
      repository: repository,
      transport: transport,
      validator: validator,
      serviceId: config.p2pServiceId,
      onLog: onLog,
    );
    final geminiClient = GeminiClientFactory.create(
      config,
      httpTransport: httpTransport,
      validator: validator,
      onLog: onLog,
    );
    final syncCoordinator = AsyncSyncCoordinator(
      repository: repository,
      geminiClient: geminiClient,
      p2pSyncManager: p2pSyncManager,
      validator: validator,
      onLog: onLog,
    );

    return MasMobilidadBackend._(
      config: config,
      repository: repository,
      payloadValidator: validator,
      traceRecorder: traceRecorder,
      evidenceProcessor: evidenceProcessor,
      categorizer: categorizer,
      pmTilesCatalog: pmTilesCatalog,
      p2pTransport: transport,
      p2pSyncManager: p2pSyncManager,
      geminiClient: geminiClient,
      syncCoordinator: syncCoordinator,
    );
  }

  /// Stops active P2P sessions and disposes underlying transport resources.
  Future<void> dispose() async {
    await p2pSyncManager.stop();
    await p2pTransport.dispose();
  }
}
