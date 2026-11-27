/// Module: core/app_config.dart
/// Responsibility: Central configuration and typed exception hierarchy for the
///   +Movilidad offline-first Dart backend.
/// +Movilidad Spec Alignment:
///   - Enforces the `< 15 KB` (15,360 UTF-8 bytes) exchange payload limit.
///   - Targets `gemini-2.5-flash` over the Gemini REST API during async sync.
///   - Supports `WebP` evidence size caps and `Nearby Connections` service IDs.
/// Verification: Covered by `test/backend/core_and_pictograms_test.dart`.
library;

import 'dart:io';

/// Immutable configuration object shared across +Movilidad backend modules.
class BackendConfig {
  /// Optional API key for live Gemini 2.5 Flash requests.
  ///
  /// When null or blank, [GeminiClientFactory] automatically falls back to
  /// [MockGeminiAuditClient] so offline development and tests work out of the box.
  final String? geminiApiKey;

  /// Target Gemini model identifier used during asynchronous cloud sync.
  final String geminiModel;

  /// Base URL for the Gemini REST API.
  final String geminiBaseUrl;

  /// Strict maximum UTF-8 byte budget for route accessibility JSON payloads.
  ///
  /// The +Movilidad architecture mandates `< 15 KB` (`< 15360` bytes) so payloads
  /// transfer reliably over Bluetooth / Wi-Fi Direct (`Nearby Connections`).
  final int maxPayloadBytes;

  /// Maximum allowed size in bytes for compressed WebP photographic evidence.
  final int maxEvidenceImageBytes;

  /// Service identifier advertised and discovered over Nearby Connections P2P.
  final String p2pServiceId;

  /// Optional directory path for persistent JSON storage and WebP evidence.
  final String? storageDirectoryPath;

  /// HTTP timeout applied to remote Gemini audit requests.
  final Duration requestTimeout;

  /// When `true`, [GeminiClientFactory] returns a [SimulatedGeminiAuditClient]
  /// that reproduces the live AI flow on-device without consuming API quota.
  ///
  /// Enabled at build time with `--dart-define=GEMINI_SIMULATE=true`.
  final bool simulateGemini;

  /// Artificial network-like latency applied by [SimulatedGeminiAuditClient].
  final Duration simulatedGeminiLatency;

  /// Creates a [BackendConfig] with explicit values and safe defaults.
  const BackendConfig({
    this.geminiApiKey,
    this.geminiModel = 'gemini-3.5-flash',
    this.geminiBaseUrl = 'https://generativelanguage.googleapis.com/v1beta',
    this.maxPayloadBytes = 15360,
    this.maxEvidenceImageBytes = 512 * 1024,
    this.p2pServiceId = 'com.masmovilidad.p2p',
    this.storageDirectoryPath,
    this.requestTimeout = const Duration(seconds: 45),
    this.simulateGemini = false,
    this.simulatedGeminiLatency = const Duration(milliseconds: 1400),
  });

  /// Resolves [geminiApiKey], [geminiModel], and [geminiBaseUrl] from an
  /// explicit override, compile-time `--dart-define`, or `Platform.environment`.
  factory BackendConfig.fromEnvironment({
    String? geminiApiKey,
    String? geminiModel,
    String? geminiBaseUrl,
    int maxPayloadBytes = 15360,
    int maxEvidenceImageBytes = 512 * 1024,
    String p2pServiceId = 'com.masmovilidad.p2p',
    String? storageDirectoryPath,
    Duration requestTimeout = const Duration(seconds: 45),
    bool? simulateGemini,
    Duration simulatedGeminiLatency = const Duration(milliseconds: 1400),
  }) {
    const dartDefineSimulate = bool.fromEnvironment('GEMINI_SIMULATE');
    final envSimulate =
        Platform.environment['GEMINI_SIMULATE']?.trim().toLowerCase() == 'true';
    final resolvedSimulate =
        simulateGemini ?? (dartDefineSimulate || envSimulate);

    const dartDefineKey = String.fromEnvironment('GEMINI_API_KEY');
    const dartDefineModel = String.fromEnvironment('GEMINI_MODEL');
    const dartDefineBaseUrl = String.fromEnvironment('GEMINI_BASE_URL');

    final envKey = Platform.environment['GEMINI_API_KEY'];
    final envModel = Platform.environment['GEMINI_MODEL'];
    final envBaseUrl = Platform.environment['GEMINI_BASE_URL'];

    final resolvedKey = _firstNonBlank([
      geminiApiKey,
      dartDefineKey,
      envKey,
    ]);
    final resolvedModel = _firstNonBlank([
          geminiModel,
          dartDefineModel,
          envModel,
        ]) ??
        'gemini-3.5-flash';
    final resolvedBaseUrl = _firstNonBlank([
          geminiBaseUrl,
          dartDefineBaseUrl,
          envBaseUrl,
        ]) ??
        'https://generativelanguage.googleapis.com/v1beta';

    return BackendConfig(
      geminiApiKey: resolvedKey,
      geminiModel: resolvedModel,
      geminiBaseUrl: resolvedBaseUrl,
      maxPayloadBytes: maxPayloadBytes,
      maxEvidenceImageBytes: maxEvidenceImageBytes,
      p2pServiceId: p2pServiceId,
      storageDirectoryPath: storageDirectoryPath,
      requestTimeout: requestTimeout,
      simulateGemini: resolvedSimulate,
      simulatedGeminiLatency: simulatedGeminiLatency,
    );
  }

  /// Returns `true` when a non-empty Gemini API key is configured.
  bool get hasGeminiApiKey =>
      geminiApiKey != null && geminiApiKey!.trim().isNotEmpty;

  static String? _firstNonBlank(List<String?> candidates) {
    for (final candidate in candidates) {
      if (candidate != null && candidate.trim().isNotEmpty) {
        return candidate.trim();
      }
    }
    return null;
  }
}

/// Base class for all typed exceptions raised by the +Movilidad backend.
class BackendException implements Exception {
  /// Concise technical error description for logs and diagnostics.
  final String message;

  /// Optional underlying cause.
  final Object? cause;

  const BackendException(this.message, {this.cause});

  @override
  String toString() =>
      cause == null ? '$runtimeType: $message' : '$runtimeType: $message ($cause)';
}

/// Thrown when a serialized payload or WebP evidence exceeds its byte budget.
class PayloadTooLargeException extends BackendException {
  /// Actual observed size in bytes.
  final int actualBytes;

  /// Maximum permitted size in bytes.
  final int maxBytes;

  const PayloadTooLargeException(
    super.message, {
    required this.actualBytes,
    required this.maxBytes,
  });
}

/// Thrown when JSON data or domain codes violate the Section 6 contract.
class InvalidContractException extends BackendException {
  /// Individual validation failure codes/descriptions.
  final List<String> validationErrors;

  const InvalidContractException(
    super.message, {
    this.validationErrors = const [],
  });
}

/// Thrown when local persistence (JSON store or schema operations) fails.
class StorageException extends BackendException {
  const StorageException(super.message, {super.cause});
}

/// Thrown when asynchronous cloud synchronization or Gemini auditing fails.
class SyncException extends BackendException {
  /// Optional HTTP status code returned by the remote endpoint.
  final int? statusCode;

  const SyncException(super.message, {this.statusCode, super.cause});
}

/// Thrown when P2P Nearby Connections broadcast or packet decoding fails.
class P2pTransferException extends BackendException {
  const P2pTransferException(super.message, {super.cause});
}
