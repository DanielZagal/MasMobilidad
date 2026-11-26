import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mas_mobilidad/backend/backend.dart';

class _FakeHttpTransport implements HttpTransport {
  Uri? lastUri;
  Map<String, Object?>? lastBody;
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
      expect(fakeHttp.lastUri.toString(), contains('gemini-2.5-flash'));

      final contents = fakeHttp.lastBody!['contents'] as List;
      final parts = (contents.first as Map)['parts'] as List;
      expect(parts.length, 2);
      expect(
        ((parts[1] as Map)['inline_data'] as Map)['mime_type'],
        'image/webp',
      );
    });

    test('GeminiFlashRestClient throws SyncException on non-2xx HTTP status',
        () async {
      final fakeHttp = _FakeHttpTransport()
        ..nextStatusCode = 503
        ..nextBody = '{"error":"unavailable"}';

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
          isA<SyncException>().having((e) => e.statusCode, 'statusCode', 503),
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
  });
}
