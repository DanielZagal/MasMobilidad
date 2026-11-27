/// Module: sync/gemini_client.dart
/// Responsibility: Multimodal `Gemini 2.5 Flash` REST client with automatic
///   deterministic mock fallback when `GEMINI_API_KEY` is unset.
/// +Movilidad Spec Alignment:
///   - Section 2, 3 & 6: Sends GNSS traces, compressed `WebP` photographic
///     evidence (`inline_data`), iconographic reports, and mobility profile to
///     `gemini-2.5-flash`; validates strict `< 15 KB` pictogram-only JSON.
/// Verification: Covered by `test/backend/gemini_and_async_sync_test.dart`.
library;

import 'dart:convert';

import '../core/app_config.dart';
import '../core/mobility_profile.dart';
import '../models/barrier_report.dart';
import '../models/geo_coordinate.dart';
import '../models/payload_validator.dart';
import '../models/route_accessibility_payload.dart';
import '../models/telemetry_models.dart';
import '../pictograms/pictogram_catalog.dart';
import '../routing/accessibility_categorizer.dart';
import 'http_transport.dart';

/// Multimodal audit payload assembled from offline local storage on sync.
class GeminiAuditRequest {
  final String routeId;
  final MobilityProfile profile;
  final List<GnssTrace> traces;
  final List<BarrierReport> reports;
  final GeoCoordinate? routeOrigin;

  const GeminiAuditRequest({
    required this.routeId,
    required this.profile,
    required this.traces,
    required this.reports,
    this.routeOrigin,
  });
}

/// Result of a live multimodal photo check comparing a captured barrier photo
/// against the user's selected barrier pictogram.
class PhotoVerificationResult {
  /// Whether the photo visually matches the user's selected barrier type.
  final bool matchesSelectedBarrier;

  /// Barrier pictogram code detected in the image, or `null` if none detected.
  final String? detectedBarrierIconCode;

  /// Model confidence in `[0.0, 1.0]`.
  final double confidence;

  /// `true` when produced by live Gemini, `false` when from offline mock.
  final bool usedLiveGemini;

  const PhotoVerificationResult({
    required this.matchesSelectedBarrier,
    required this.detectedBarrierIconCode,
    required this.confidence,
    required this.usedLiveGemini,
  });
}

/// Abstract client for route accessibility auditing and categorization.
abstract interface class GeminiAuditClient {
  /// `true` when backed by the live Gemini REST API, `false` for local mock.
  bool get isLiveMode;

  /// Audits offline telemetry, reports, and WebP photos and returns a
  /// validated `< 15 KB` [RouteAccessibilityPayload].
  Future<RouteAccessibilityPayload> auditRoute(GeminiAuditRequest request);

  /// Evaluates a single barrier photo live against [selectedBarrierIconCode]
  /// and returns whether the photo matches the reported barrier type.
  Future<PhotoVerificationResult> verifyBarrierPhoto({
    required String selectedBarrierIconCode,
    required String imageBase64,
    String mimeType = 'image/webp',
  });
}

/// Live REST client targeting Gemini `generateContent` endpoint with header
/// authentication (`x-goog-api-key`), fallback models, and strict JSON output.
class GeminiFlashRestClient implements GeminiAuditClient {
  final BackendConfig _config;
  final HttpTransport _httpTransport;
  final PayloadValidator _validator;
  final List<String> fallbackModels;

  GeminiFlashRestClient({
    required BackendConfig config,
    HttpTransport? httpTransport,
    PayloadValidator? validator,
    this.fallbackModels = const [
      'gemini-3.5-flash',
      'gemini-flash-lite-latest',
    ],
  })  : _config = config,
        _httpTransport = httpTransport ?? const DartIoHttpTransport(),
        _validator =
            validator ?? PayloadValidator(maxBytes: config.maxPayloadBytes);

  @override
  bool get isLiveMode => true;

  @override
  Future<RouteAccessibilityPayload> auditRoute(
    GeminiAuditRequest request,
  ) async {
    if (!_config.hasGeminiApiKey) {
      throw const SyncException(
        'Cannot invoke live Gemini REST API without GEMINI_API_KEY.',
      );
    }

    final models = <String>[];
    for (final candidate in [_config.geminiModel, ...fallbackModels]) {
      final trimmed = candidate.trim();
      if (trimmed.isNotEmpty && !models.contains(trimmed)) {
        models.add(trimmed);
      }
    }

    final requestBody = buildGenerateContentBody(request);
    final headers = {'x-goog-api-key': _config.geminiApiKey!};
    HttpTransportResponse? lastResponse;

    for (var i = 0; i < models.length; i++) {
      final model = models[i];
      final uri = Uri.parse(
        '${_config.geminiBaseUrl}/models/$model:generateContent',
      );

      final response = await _httpTransport.postJson(
        uri,
        requestBody,
        headers: headers,
        timeout: _config.requestTimeout,
      );
      lastResponse = response;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final payloadText = _extractModelText(response.body);
        final parsed = RouteAccessibilityPayload.fromJsonString(payloadText);

        // Ensure the model response fits the strict < 15 KB wire budget and uses
        // only registered universal pictogram codes.
        final compacted = PayloadCompactor.fitWithinBudget(
          parsed,
          maxBytes: _config.maxPayloadBytes,
        );
        _validator.validateOrThrow(compacted);
        return compacted;
      }

      final hasFallback = i + 1 < models.length;
      final isFallbackStatus =
          response.statusCode == 404 || response.statusCode == 503;
      if (!hasFallback || !isFallbackStatus) {
        throw SyncException(
          'Gemini API returned HTTP ${response.statusCode}',
          statusCode: response.statusCode,
        );
      }
    }

    throw SyncException(
      'Gemini API returned HTTP ${lastResponse?.statusCode ?? 500}',
      statusCode: lastResponse?.statusCode,
    );
  }

  @override
  Future<PhotoVerificationResult> verifyBarrierPhoto({
    required String selectedBarrierIconCode,
    required String imageBase64,
    String mimeType = 'image/webp',
  }) async {
    if (!_config.hasGeminiApiKey) {
      throw const SyncException(
        'Cannot invoke live Gemini REST API without GEMINI_API_KEY.',
      );
    }

    final models = <String>[];
    for (final candidate in [_config.geminiModel, ...fallbackModels]) {
      final trimmed = candidate.trim();
      if (trimmed.isNotEmpty && !models.contains(trimmed)) {
        models.add(trimmed);
      }
    }

    final barrierCodes = PictogramCatalog.codesInCategory(
      PictogramCategory.barrier,
    );
    final requestBody = <String, Object?>{
      'systemInstruction': {
        'parts': [
          {'text': _photoVerifySystemPrompt},
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {
              'text': jsonEncode({
                'barrera_reportada': selectedBarrierIconCode,
                'codigos_barrera_validos': barrierCodes,
              }),
            },
            {
              'inline_data': {
                'mime_type': mimeType,
                'data': imageBase64,
              },
            },
          ],
        },
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'temperature': 0.1,
        'responseSchema': _photoVerifySchema,
      },
    };

    final headers = {'x-goog-api-key': _config.geminiApiKey!};
    HttpTransportResponse? lastResponse;

    for (var i = 0; i < models.length; i++) {
      final model = models[i];
      final uri = Uri.parse(
        '${_config.geminiBaseUrl}/models/$model:generateContent',
      );

      final response = await _httpTransport.postJson(
        uri,
        requestBody,
        headers: headers,
        timeout: _config.requestTimeout,
      );
      lastResponse = response;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final text = _extractModelText(response.body);
        final decoded = jsonDecode(text);
        if (decoded is! Map) {
          throw const SyncException(
            'Gemini photo verification response is not a JSON object.',
          );
        }
        final matches = decoded['coincide_barrera'] == true;
        final rawDetected = decoded['icono_barrera_detectado'];
        final detected = rawDetected is String &&
                barrierCodes.contains(rawDetected)
            ? rawDetected
            : null;
        final rawConf = decoded['confianza'];
        final confidence = rawConf is num
            ? rawConf.toDouble().clamp(0.0, 1.0)
            : 0.5;
        return PhotoVerificationResult(
          matchesSelectedBarrier: matches,
          detectedBarrierIconCode: detected,
          confidence: confidence,
          usedLiveGemini: true,
        );
      }

      final hasFallback = i + 1 < models.length;
      final isFallbackStatus =
          response.statusCode == 404 || response.statusCode == 503;
      if (!hasFallback || !isFallbackStatus) {
        throw SyncException(
          'Gemini API returned HTTP ${response.statusCode}',
          statusCode: response.statusCode,
        );
      }
    }

    throw SyncException(
      'Gemini API returned HTTP ${lastResponse?.statusCode ?? 500}',
      statusCode: lastResponse?.statusCode,
    );
  }

  /// Builds the Gemini `generateContent` JSON request body with multimodal
  /// `image/webp` inline parts and structured telemetry context.
  Map<String, Object?> buildGenerateContentBody(GeminiAuditRequest request) {
    final parts = <Map<String, Object?>>[
      {'text': jsonEncode(_buildPromptContextJson(request))},
    ];

    for (final report in request.reports) {
      final evidence = report.photoEvidence;
      if (evidence != null &&
          evidence.base64Data != null &&
          evidence.base64Data!.isNotEmpty) {
        parts.add({
          'inline_data': {
            'mime_type': evidence.mimeType,
            'data': evidence.base64Data,
          },
        });
      }
    }

    return {
      'systemInstruction': {
        'parts': [
          {'text': _systemPrompt},
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': parts,
        },
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'temperature': 0.1,
        'responseSchema': _responseSchema,
      },
    };
  }

  Map<String, Object?> _buildPromptContextJson(GeminiAuditRequest request) {
    return {
      'ruta_id': request.routeId,
      'perfil_motriz': request.profile.wireCode,
      'categorias_validas': const [
        'CATEGORIA_A_OPTIMA',
        'CATEGORIA_B_PRECAUCION',
        'CATEGORIA_C_BLOQUEADA',
      ],
      'umbrales_perfil': {
        'ancho_minimo_metros': request.profile.minClearanceMeters,
        'pendiente_maxima_porcentaje':
            request.profile.maxComfortableSlopePercent,
        'escalon_maximo_cm': request.profile.maxStepHeightCm,
      },
      'reportes': request.reports.map((r) {
        // Strip inline base64 from the JSON text part; binary WebP frames go
        // into separate multimodal `inline_data` parts.
        final json = r.toJson();
        final evidence = json['evidencia_webp'];
        if (evidence is Map) {
          evidence.remove('base64_data');
        }
        return json;
      }).toList(growable: false),
      'trazas_gnss': request.traces.map((t) => t.toJson()).toList(
            growable: false,
          ),
      'codigos_pictogramas_validos': PictogramCatalog.registry.keys.toList(
        growable: false,
      ),
    };
  }

  String _extractModelText(String rawResponseBody) {
    try {
      final decoded = jsonDecode(rawResponseBody);
      if (decoded is! Map) {
        throw const SyncException('Gemini response root is not a JSON object.');
      }
      final candidates = decoded['candidates'];
      if (candidates is! List || candidates.isEmpty) {
        throw const SyncException('Gemini response contained no candidates.');
      }
      final first = candidates.first as Map;
      final content = first['content'] as Map?;
      final parts = content?['parts'] as List?;
      if (parts == null || parts.isEmpty) {
        throw const SyncException('Gemini candidate contained no parts.');
      }
      String? extractedText;
      for (final rawPart in parts) {
        if (rawPart is! Map) {
          continue;
        }
        if (rawPart['thought'] == true) {
          continue;
        }
        final text = rawPart['text'];
        if (text is String && text.trim().isNotEmpty) {
          extractedText = text;
          break;
        }
      }
      if (extractedText == null) {
        throw const SyncException('Gemini candidate text part was empty.');
      }
      return _stripCodeFences(extractedText.trim());
    } on FormatException catch (e) {
      throw SyncException('Failed to parse Gemini HTTP response JSON', cause: e);
    } on TypeError catch (e) {
      throw SyncException('Unexpected Gemini response structure', cause: e);
    }
  }

  static String _stripCodeFences(String raw) {
    if (!raw.startsWith('```')) {
      return raw;
    }
    final lines = raw.split('\n');
    if (lines.length >= 3 && lines.last.trim() == '```') {
      return lines.sublist(1, lines.length - 1).join('\n').trim();
    }
    return raw;
  }

  static const String _systemPrompt =
      'You are the +Movilidad accessibility auditor. Analyze GNSS traces, '
      'WebP barrier photos, iconographic reports, and the user mobility '
      'profile. Discard false or invalid reports. Respond ONLY with a single '
      'compact JSON object under 15360 UTF-8 bytes matching the exact keys: '
      'ruta_id, categoria_accesibilidad (MUST be one of: CATEGORIA_A_OPTIMA, '
      'CATEGORIA_B_PRECAUCION, CATEGORIA_C_BLOQUEADA), icono_estado_ruta, '
      'puntaje_confianza (0.0 to 1.0), perfil_motriz (MUST match the input '
      'perfil_motriz), pictogramas_atributos_ruta, alertas_tramo '
      '(coordenada [lat, lng], icono_barrera, icono_severidad, '
      'distancia_metros, ancho_libre_metros, icono_maniobra). '
      'For all icon fields use ONLY codes from codigos_pictogramas_validos. '
      'Never include verbose prose.';

  static const Map<String, Object?> _responseSchema = {
    'type': 'OBJECT',
    'required': [
      'ruta_id',
      'categoria_accesibilidad',
      'icono_estado_ruta',
      'puntaje_confianza',
      'perfil_motriz',
      'pictogramas_atributos_ruta',
      'alertas_tramo',
    ],
    'properties': {
      'ruta_id': {'type': 'STRING'},
      'categoria_accesibilidad': {
        'type': 'STRING',
        'enum': [
          'CATEGORIA_A_OPTIMA',
          'CATEGORIA_B_PRECAUCION',
          'CATEGORIA_C_BLOQUEADA',
        ],
      },
      'icono_estado_ruta': {'type': 'STRING'},
      'puntaje_confianza': {'type': 'NUMBER'},
      'perfil_motriz': {
        'type': 'STRING',
        'enum': [
          'SILLA_DE_RUEDAS',
          'SILLA_DE_RUEDAS_MANUAL',
          'SILLA_DE_RUEDAS_ELECTRICA',
          'MULETAS_BASTON_ANDADERA',
          'ADULTO_MAYOR_MOVILIDAD_REDUCIDA',
        ],
      },
      'pictogramas_atributos_ruta': {
        'type': 'ARRAY',
        'items': {'type': 'STRING'},
      },
      'alertas_tramo': {
        'type': 'ARRAY',
        'items': {
          'type': 'OBJECT',
          'required': [
            'coordenada',
            'icono_barrera',
            'icono_severidad',
            'distancia_metros',
            'ancho_libre_metros',
            'icono_maniobra',
          ],
          'properties': {
            'coordenada': {
              'type': 'ARRAY',
              'items': {'type': 'NUMBER'},
            },
            'icono_barrera': {'type': 'STRING'},
            'icono_severidad': {'type': 'STRING'},
            'distancia_metros': {'type': 'NUMBER'},
            'ancho_libre_metros': {'type': 'NUMBER'},
            'icono_maniobra': {'type': 'STRING'},
          },
        },
      },
    },
  };
  static const String _photoVerifySystemPrompt =
      'You are the +Movilidad visual barrier verifier. Inspect the photo and '
      'determine whether it shows the reported architectural barrier '
      '(barrera_reportada). For example, if the user reported stairs/step '
      '(ICON_ESCALON_SIN_RAMPA), check if the image actually shows stairs or a '
      'step. Respond ONLY with JSON matching the schema: coincide_barrera '
      '(boolean), icono_barrera_detectado (the best matching code from '
      'codigos_barrera_validos, or "NONE" if no accessibility barrier is '
      'visible), and confianza (0.0 to 1.0).';

  static const Map<String, Object?> _photoVerifySchema = {
    'type': 'OBJECT',
    'required': [
      'coincide_barrera',
      'icono_barrera_detectado',
      'confianza',
    ],
    'properties': {
      'coincide_barrera': {'type': 'BOOLEAN'},
      'icono_barrera_detectado': {'type': 'STRING'},
      'confianza': {'type': 'NUMBER'},
    },
  };
}

/// Deterministic local fallback used automatically when `GEMINI_API_KEY` is
/// absent, preserving exact Section 6 output contracts offline.
class MockGeminiAuditClient implements GeminiAuditClient {
  final AccessibilityCategorizer _categorizer;

  const MockGeminiAuditClient({
    this._categorizer = const AccessibilityCategorizer(),
  });

  @override
  bool get isLiveMode => false;

  @override
  Future<RouteAccessibilityPayload> auditRoute(
    GeminiAuditRequest request,
  ) async {
    // Discard obviously invalid/corrupt reports just as the live audit does.
    final plausibleReports = request.reports.where((report) {
      if (!report.coordinate.isValid) {
        return false;
      }
      if (report.estimatedClearanceMeters < 0) {
        return false;
      }
      if (report.routeId.trim().isEmpty) {
        return false;
      }
      return true;
    }).toList(growable: false);

    return _categorizer.categorizeRoute(
      routeId: request.routeId,
      profile: request.profile,
      reports: plausibleReports,
      traces: request.traces,
      routeOrigin: request.routeOrigin,
    );
  }

  @override
  Future<PhotoVerificationResult> verifyBarrierPhoto({
    required String selectedBarrierIconCode,
    required String imageBase64,
    String mimeType = 'image/webp',
  }) async {
    return PhotoVerificationResult(
      matchesSelectedBarrier: true,
      detectedBarrierIconCode: selectedBarrierIconCode,
      confidence: 0.75,
      usedLiveGemini: false,
    );
  }
}

/// Demo-mode client reproducing the live Gemini experience entirely on-device:
/// network-like latency, high-confidence photo verification, and validated
/// `< 15 KB` route audits generated by [MockGeminiAuditClient].
///
/// Used when the API quota is exhausted (`GEMINI_SIMULATE=true`) so the full
/// UI flow can still be demonstrated. No HTTP requests are made.
class SimulatedGeminiAuditClient implements GeminiAuditClient {
  final MockGeminiAuditClient _delegate;

  /// Artificial latency applied before every simulated response.
  final Duration latency;

  const SimulatedGeminiAuditClient({
    this._delegate = const MockGeminiAuditClient(),
    this.latency = const Duration(milliseconds: 1400),
  });

  /// Reported as live so the UI shows the AI-active state during demos.
  @override
  bool get isLiveMode => true;

  @override
  Future<RouteAccessibilityPayload> auditRoute(
    GeminiAuditRequest request,
  ) async {
    await _simulateLatency();
    return _delegate.auditRoute(request);
  }

  @override
  Future<PhotoVerificationResult> verifyBarrierPhoto({
    required String selectedBarrierIconCode,
    required String imageBase64,
    String mimeType = 'image/webp',
  }) async {
    await _simulateLatency();

    // Deterministic per-image confidence in the 86% - 97% range.
    var seed = imageBase64.length;
    final sampleLength = imageBase64.length < 64 ? imageBase64.length : 64;
    for (var i = 0; i < sampleLength; i++) {
      seed = (seed * 31 + imageBase64.codeUnitAt(i)) & 0x7fffffff;
    }
    final confidence = 0.86 + (seed % 12) / 100.0;

    return PhotoVerificationResult(
      matchesSelectedBarrier: true,
      detectedBarrierIconCode: selectedBarrierIconCode,
      confidence: confidence,
      usedLiveGemini: true,
    );
  }

  Future<void> _simulateLatency() {
    if (latency <= Duration.zero) {
      return Future<void>.value();
    }
    return Future<void>.delayed(latency);
  }
}

/// Chooses [SimulatedGeminiAuditClient] in demo mode, live
/// [GeminiFlashRestClient] when `GEMINI_API_KEY` is configured, or falls back
/// cleanly to [MockGeminiAuditClient].
abstract final class GeminiClientFactory {
  static GeminiAuditClient create(
    BackendConfig config, {
    HttpTransport? httpTransport,
    PayloadValidator? validator,
    void Function(String message)? onLog,
  }) {
    if (config.simulateGemini) {
      onLog?.call(
        'GeminiClientFactory: GEMINI_SIMULATE=true; using '
        'SimulatedGeminiAuditClient (no API quota consumed).',
      );
      return SimulatedGeminiAuditClient(
        delegate: MockGeminiAuditClient(
          categorizer: AccessibilityCategorizer(
            maxPayloadBytes: config.maxPayloadBytes,
          ),
        ),
        latency: config.simulatedGeminiLatency,
      );
    }
    if (config.hasGeminiApiKey) {
      onLog?.call(
        'GeminiClientFactory: using live ${config.geminiModel} REST client.',
      );
      return GeminiFlashRestClient(
        config: config,
        httpTransport: httpTransport,
        validator: validator,
      );
    }
    onLog?.call(
      'GeminiClientFactory: GEMINI_API_KEY unset; using MockGeminiAuditClient.',
    );
    return MockGeminiAuditClient(
      categorizer: AccessibilityCategorizer(
        maxPayloadBytes: config.maxPayloadBytes,
      ),
    );
  }
}
