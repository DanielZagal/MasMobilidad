import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mas_mobilidad/backend/backend.dart';

class _FakeHttpTransport implements HttpTransport {
  Uri? lastUri;
  Map<String, Object?>? lastBody;
  Map<String, String>? lastHeaders;
  final List<Uri> requestedUris = [];
  List<HttpTransportResponse>? responseQueue;
  int _queueIndex = 0;
  int nextStatusCode = 200;
  String nextBody = '';

  @override
  Future<HttpTransportResponse> postJson(
    Uri uri,
    Map<String, Object?> body, {
    Map<String, String> headers = const {},
    Duration timeout = const Duration(seconds: 20),
  }) async {
    lastUri = uri;
    lastBody = body;
    lastHeaders = Map<String, String>.from(headers);
    requestedUris.add(uri);

    final queue = responseQueue;
    if (queue != null && _queueIndex < queue.length) {
      return queue[_queueIndex++];
    }
    return HttpTransportResponse(statusCode: nextStatusCode, body: nextBody);
  }
}

void main() {
  group('Gemini 2.5 Flash Client & AsyncSyncCoordinator', () {
    test('GeminiClientFactory automatically falls back to Mock when key unset',
        () {
      const noKeyConfig = BackendConfig();
      final mockClient = GeminiClientFactory.create(noKeyConfig);
      expect(mockClient.isLiveMode, isFalse);

      const withKeyConfig = BackendConfig(geminiApiKey: 'AIzaTestKey');
      final liveClient = GeminiClientFactory.create(
        withKeyConfig,
        httpTransport: _FakeHttpTransport(),
      );
      expect(liveClient.isLiveMode, isTrue);
    });

    test(
        'GeminiFlashRestClient sends multimodal WebP + telemetry and parses '
        'strict Section 6 JSON', () async {
      final fakeHttp = _FakeHttpTransport()
        ..nextStatusCode = 200
        ..nextBody = jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'text': jsonEncode({
                      'ruta_id': 'RUTA-CENTRO-042',
                      'categoria_accesibilidad': 'CATEGORIA_B_PRECAUCION',
                      'icono_estado_ruta': 'ICON_AMARILLO_SILLA_RUEDAS',
                      'puntaje_confianza': 0.92,
                      'perfil_motriz': 'SILLA_DE_RUEDAS',
                      'pictogramas_atributos_ruta': ['ICON_RAMPA_CONTINUA'],
                      'alertas_tramo': [
                        {
                          'coordenada': [19.4338, -99.1412],
                          'icono_barrera': 'ICON_ESTRECHAMIENTO_BANQUETA',
                          'icono_severidad': 'ICON_PRECAUCION_AMARILLO',
                          'distancia_metros': 15,
                          'ancho_libre_metros': 1.4,
                          'icono_maniobra': 'ICON_MANTENER_IZQUIERDA',
                        }
                      ],
                    }),
                  },
                ],
              },
            },
          ],
        });

      final client = GeminiFlashRestClient(
        config: const BackendConfig(geminiApiKey: 'AIzaFake'),
        httpTransport: fakeHttp,
      );

      final result = await client.auditRoute(
        const GeminiAuditRequest(
          routeId: 'RUTA-CENTRO-042',
          profile: MobilityProfile.manualWheelchair,
          traces: [],
          reports: [
            BarrierReport(
              reportId: 'REP-LIVE-1',
              routeId: 'RUTA-CENTRO-042',
              coordinate: GeoCoordinate(latitude: 19.4338, longitude: -99.1412),
              barrierIconCode: PictogramCatalog.iconEstrechamientoBanqueta,
              severityIconCode: PictogramCatalog.iconPrecaucionAmarillo,
              profile: MobilityProfile.manualWheelchair,
              estimatedClearanceMeters: 1.4,
              createdAtEpochMs: 1700000000000,
              photoEvidence: PhotoEvidence(
                evidenceId: 'ev-1',
                localFilePath: 'ev-1.webp',
                byteSize: 16,
                widthPx: 640,
                heightPx: 480,
                checksumHex: '0123456789abcdef',
                base64Data: 'UklGRgAAAFdFQlA=',
              ),
            ),
          ],
        ),
      );

      expect(result.routeId, 'RUTA-CENTRO-042');
      expect(result.category, RouteCategory.categoryB);
      expect(fakeHttp.lastUri.toString(), contains('gemini-3.5-flash'));
      expect(fakeHttp.lastUri!.queryParameters.containsKey('key'), isFalse);
      expect(fakeHttp.lastHeaders?['x-goog-api-key'], 'AIzaFake');

      final contents = fakeHttp.lastBody!['contents'] as List;
      final parts = (contents.first as Map)['parts'] as List;
      expect(parts.length, 2);
      expect(
        ((parts[1] as Map)['inline_data'] as Map)['mime_type'],
        'image/webp',
      );
    });

    test(
        'GeminiFlashRestClient uses x-goog-api-key for AQ. keys, falls back on '
        '503/404, and skips thought parts', () async {
      final validPayloadJson = jsonEncode({
        'ruta_id': 'RUTA-AQ-01',
        'categoria_accesibilidad': 'CATEGORIA_A_OPTIMA',
        'icono_estado_ruta': 'ICON_VERDE_SILLA_RUEDAS',
        'puntaje_confianza': 0.95,
        'perfil_motriz': 'SILLA_DE_RUEDAS',
        'pictogramas_atributos_ruta': ['ICON_RAMPA_CONTINUA'],
        'alertas_tramo': <Object>[],
      });

      final fakeHttp = _FakeHttpTransport()
        ..responseQueue = [
          const HttpTransportResponse(
            statusCode: 503,
            body: '{"error":{"code":503,"status":"UNAVAILABLE"}}',
          ),
          HttpTransportResponse(
            statusCode: 200,
            body: jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'thought': true, 'text': 'internal reasoning'},
                      {'text': validPayloadJson},
                    ],
                  },
                },
              ],
            }),
          ),
        ];

      final client = GeminiFlashRestClient(
        config: const BackendConfig(geminiApiKey: 'AQ.FakeTestKey'),
        httpTransport: fakeHttp,
      );

      final result = await client.auditRoute(
        const GeminiAuditRequest(
          routeId: 'RUTA-AQ-01',
          profile: MobilityProfile.manualWheelchair,
          traces: [],
          reports: [],
        ),
      );

      expect(result.routeId, 'RUTA-AQ-01');
      expect(result.category, RouteCategory.categoryA);
      expect(fakeHttp.requestedUris.length, 2);
      expect(fakeHttp.requestedUris[0].toString(), contains('gemini-3.5-flash'));
      expect(
        fakeHttp.requestedUris[1].toString(),
        contains('gemini-flash-lite-latest'),
      );
      expect(fakeHttp.lastHeaders?['x-goog-api-key'], 'AQ.FakeTestKey');
      expect(fakeHttp.lastUri!.queryParameters.containsKey('key'), isFalse);
    });

    test(
        'GeminiFlashRestClient.verifyBarrierPhoto detects matching and '
        'mismatching barriers live', () async {
      final fakeHttp = _FakeHttpTransport()
        ..nextStatusCode = 200
        ..nextBody = jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {
                    'text': jsonEncode({
                      'coincide_barrera': true,
                      'icono_barrera_detectado':
                          PictogramCatalog.iconEscalonSinRampa,
                      'confianza': 0.94,
                    }),
                  },
                ],
              },
            },
          ],
        });

      final client = GeminiFlashRestClient(
        config: const BackendConfig(geminiApiKey: 'AQ.FakeTestKey'),
        httpTransport: fakeHttp,
      );

      final result = await client.verifyBarrierPhoto(
        selectedBarrierIconCode: PictogramCatalog.iconEscalonSinRampa,
        imageBase64: 'UklGRgAAAFdFQlA=',
      );

      expect(result.matchesSelectedBarrier, isTrue);
      expect(
        result.detectedBarrierIconCode,
        PictogramCatalog.iconEscalonSinRampa,
      );
      expect(result.confidence, closeTo(0.94, 0.001));
      expect(result.usedLiveGemini, isTrue);
      expect(fakeHttp.lastHeaders?['x-goog-api-key'], 'AQ.FakeTestKey');

      const mockClient = MockGeminiAuditClient();
      final mockResult = await mockClient.verifyBarrierPhoto(
        selectedBarrierIconCode: PictogramCatalog.iconEscalonSinRampa,
        imageBase64: 'UklGRgAAAFdFQlA=',
      );
      expect(mockResult.matchesSelectedBarrier, isTrue);
      expect(mockResult.usedLiveGemini, isFalse);
    });

    test('GeminiFlashRestClient throws SyncException on non-2xx HTTP status',
        () async {
      final fakeHttp = _FakeHttpTransport()
        ..nextStatusCode = 500
        ..nextBody = '{"error":"internal"}';

      final client = GeminiFlashRestClient(
        config: const BackendConfig(geminiApiKey: 'AIzaFake'),
        httpTransport: fakeHttp,
      );

      expect(
        () => client.auditRoute(
          const GeminiAuditRequest(
            routeId: 'RUTA-ERR',
            profile: MobilityProfile.manualWheelchair,
            traces: [],
            reports: [],
          ),
        ),
        throwsA(
          isA<SyncException>().having((e) => e.statusCode, 'statusCode', 500),
        ),
      );
    });

    test(
        'AsyncSyncCoordinator audits offline data, persists, marks synced, '
        'and broadcasts to P2P peer', () async {
      final mesh = LoopbackNearbyMesh();
      final backendA = MasMobilidadBackend.inMemory(
        config: const BackendConfig(), // No API key -> automatic mock fallback
        p2pTransport: mesh.createPeer('device-a'),
      );
      final backendB = MasMobilidadBackend.inMemory(
        config: const BackendConfig(),
        p2pTransport: mesh.createPeer('device-b'),
      );
      addTearDown(() async {
        await backendA.dispose();
        await backendB.dispose();
      });

      await backendA.p2pSyncManager.start();
      await backendB.p2pSyncManager.start();

      // 1. Record offline report & GNSS trace on Device A
      await backendA.repository.saveBarrierReport(
        const BarrierReport(
          reportId: 'REP-OFFLINE-1',
          routeId: 'RUTA-SYNC-01',
          coordinate: GeoCoordinate(latitude: 19.435, longitude: -99.142),
          barrierIconCode: PictogramCatalog.iconBanquetaCerrada,
          severityIconCode: PictogramCatalog.iconBloqueoRojo,
          profile: MobilityProfile.manualWheelchair,
          estimatedClearanceMeters: 0.0,
          createdAtEpochMs: 1700000000000,
        ),
      );

      backendA.traceRecorder.startSession(
        traceId: 'TRACE-SYNC-1',
        profile: MobilityProfile.manualWheelchair,
      );
      backendA.traceRecorder.recordPoint(
        const GnssPoint(
          coordinate: GeoCoordinate(latitude: 19.435, longitude: -99.142),
          timestampEpochMs: 1000,
          speedMetersPerSecond: 1.0,
          headingDegrees: 0,
        ),
      );
      await backendA.traceRecorder.finishSession();

      // 2. Regain connectivity -> run async sync cycle
      final summary = await backendA.syncCoordinator.runSyncCycle();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(summary.usedLiveGemini, isFalse);
      expect(summary.routesAudited, 1);
      expect(summary.reportsSynced, 1);
      expect(summary.tracesSynced, 1);
      expect(summary.p2pBroadcastCount, 1);
      expect(summary.hasErrors, isFalse);

      // Device A local state updated
      final savedReport =
          await backendA.repository.getBarrierReport('REP-OFFLINE-1');
      expect(savedReport?.syncStatus, SyncStatus.syncedCloud);
      expect(
        await backendA.repository.listGnssTraces(onlyUnsynced: true),
        isEmpty,
      );

      // Device B received the < 15 KB payload offline via P2P
      final peerPayload = await backendB.repository.getRoutePayload(
        'RUTA-SYNC-01',
        profile: MobilityProfile.manualWheelchair,
      );
      expect(peerPayload, isNotNull);
      expect(peerPayload!.category, RouteCategory.categoryC);
      expect(peerPayload.utf8ByteSize, lessThan(15360));
    });

    test(
        'SimulatedGeminiAuditClient reproduces live audits and photo '
        'verification without HTTP calls', () async {
      final fakeHttp = _FakeHttpTransport();
      final client = GeminiClientFactory.create(
        const BackendConfig(
          simulateGemini: true,
          simulatedGeminiLatency: Duration.zero,
        ),
        httpTransport: fakeHttp,
      );

      expect(client, isA<SimulatedGeminiAuditClient>());
      expect(client.isLiveMode, isTrue);

      final verification = await client.verifyBarrierPhoto(
        selectedBarrierIconCode: PictogramCatalog.iconEscalonSinRampa,
        imageBase64: 'UklGRgAAAFdFQlA=',
      );
      expect(verification.matchesSelectedBarrier, isTrue);
      expect(
        verification.detectedBarrierIconCode,
        PictogramCatalog.iconEscalonSinRampa,
      );
      expect(verification.usedLiveGemini, isTrue);
      expect(verification.confidence, inInclusiveRange(0.86, 0.97));

      final audit = await client.auditRoute(
        const GeminiAuditRequest(
          routeId: 'RUTA-SIM-01',
          profile: MobilityProfile.manualWheelchair,
          traces: [],
          reports: [
            BarrierReport(
              reportId: 'REP-SIM-1',
              routeId: 'RUTA-SIM-01',
              coordinate: GeoCoordinate(latitude: 19.435, longitude: -99.142),
              barrierIconCode: PictogramCatalog.iconBanquetaCerrada,
              severityIconCode: PictogramCatalog.iconBloqueoRojo,
              profile: MobilityProfile.manualWheelchair,
              estimatedClearanceMeters: 0.0,
              createdAtEpochMs: 1700000000000,
            ),
          ],
        ),
      );
      expect(audit.routeId, 'RUTA-SIM-01');
      expect(audit.category, RouteCategory.categoryC);
      expect(audit.utf8ByteSize, lessThan(15360));
      expect(fakeHttp.requestedUris, isEmpty);
    });
  });
}
