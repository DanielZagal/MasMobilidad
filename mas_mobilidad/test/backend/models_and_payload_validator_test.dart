import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mas_mobilidad/backend/backend.dart';

void main() {
  group('Models & < 15 KB PayloadValidator', () {
    test('Section 6 example JSON payload round-trips with exact keys', () {
      const sampleJson = '''
{
  "ruta_id": "RUTA-CENTRO-042",
  "categoria_accesibilidad": "CATEGORIA_A_OPTIMA",
  "icono_estado_ruta": "ICON_VERDE_SILLA_RUEDAS",
  "puntaje_confianza": 0.94,
  "perfil_motriz": "SILLA_DE_RUEDAS",
  "pictogramas_atributos_ruta": [
    "ICON_RAMPA_CONTINUA",
    "ICON_PAVIMENTO_REGULAR",
    "ICON_ANCHO_MINIMO_OK"
  ],
  "alertas_tramo": [
    {
      "coordenada": [19.4338, -99.1412],
      "icono_barrera": "ICON_ESTRECHAMIENTO_BANQUETA",
      "icono_severidad": "ICON_PRECAUCION_AMARILLO",
      "distancia_metros": 15,
      "ancho_libre_metros": 1.4,
      "icono_maniobra": "ICON_MANTENER_IZQUIERDA"
    }
  ]
}
''';

      final payload = RouteAccessibilityPayload.fromJsonString(sampleJson);
      expect(payload.routeId, 'RUTA-CENTRO-042');
      expect(payload.category, RouteCategory.categoryA);
      expect(payload.routeStatusIconCode, PictogramCatalog.iconVerdeSillaRuedas);
      expect(payload.confidenceScore, 0.94);
      expect(payload.mobilityProfile, MobilityProfile.manualWheelchair);
      expect(payload.routeAttributeIconCodes.length, 3);
      expect(payload.segmentAlerts.length, 1);
      expect(payload.segmentAlerts.first.distanceMeters, 15);
      expect(payload.segmentAlerts.first.clearanceWidthMeters, 1.4);

      const validator = PayloadValidator();
      final result = validator.validate(payload);
      expect(result.isValid, isTrue);
      expect(result.byteSize, lessThan(15360));

      final reEncoded = jsonDecode(payload.toCompactJsonString()) as Map;
      expect(reEncoded['ruta_id'], 'RUTA-CENTRO-042');
      expect(
        (reEncoded['alertas_tramo'] as List).first['coordenada'],
        [19.4338, -99.1412],
      );
    });

    test('PayloadValidator rejects unregistered pictograms and bad coordinates',
        () {
      const badPayload = RouteAccessibilityPayload(
        routeId: 'RUTA-TEST-01',
        category: RouteCategory.categoryB,
        routeStatusIconCode: 'UNREGISTERED_ICON',
        confidenceScore: 0.85,
        mobilityProfile: MobilityProfile.crutchesOrWalker,
        routeAttributeIconCodes: [PictogramCatalog.iconRampaContinua],
        segmentAlerts: [
          SegmentAlert(
            coordinate: GeoCoordinate(latitude: 120.0, longitude: -99.1),
            barrierIconCode: PictogramCatalog.iconEstrechamientoBanqueta,
            severityIconCode: PictogramCatalog.iconPrecaucionAmarillo,
            distanceMeters: 10,
            clearanceWidthMeters: 1.0,
            maneuverIconCode: PictogramCatalog.iconMantenerIzquierda,
          ),
        ],
      );

      const validator = PayloadValidator();
      final result = validator.validate(badPayload);
      expect(result.isValid, isFalse);
      expect(
        result.errors,
        containsAll([
          'UNKNOWN_ROUTE_STATUS_ICON:UNREGISTERED_ICON',
          'INVALID_ALERT_COORDINATE:0',
        ]),
      );
      expect(
        () => validator.validateOrThrow(badPayload),
        throwsA(isA<InvalidContractException>()),
      );
    });

    test('PayloadValidator enforces < 15 KB limit and PayloadCompactor fits',
        () {
      final manyAlerts = List.generate(
        140,
        (i) => SegmentAlert(
          coordinate: GeoCoordinate(
            latitude: 19.43 + i * 0.0001,
            longitude: -99.14,
          ),
          barrierIconCode: PictogramCatalog.iconEstrechamientoBanqueta,
          severityIconCode: i == 139
              ? PictogramCatalog.iconBloqueoRojo
              : PictogramCatalog.iconPrecaucionAmarillo,
          distanceMeters: (i + 1) * 5.0,
          clearanceWidthMeters: 1.1,
          maneuverIconCode: PictogramCatalog.iconMantenerIzquierda,
        ),
      );

      final oversized = RouteAccessibilityPayload(
        routeId: 'RUTA-LARGE-001',
        category: RouteCategory.categoryC,
        routeStatusIconCode: PictogramCatalog.iconRojoSillaRuedas,
        confidenceScore: 0.90,
        mobilityProfile: MobilityProfile.manualWheelchair,
        routeAttributeIconCodes: const [],
        segmentAlerts: manyAlerts,
      );

      expect(oversized.utf8ByteSize, greaterThanOrEqualTo(15360));

      const validator = PayloadValidator();
      expect(
        () => validator.validateOrThrow(oversized),
        throwsA(isA<PayloadTooLargeException>()),
      );

      final compacted = PayloadCompactor.fitWithinBudget(oversized);
      expect(compacted.utf8ByteSize, lessThan(15360));
      expect(validator.validate(compacted).isValid, isTrue);
      // Critical red alert must be preserved ahead of lower-severity alerts.
      expect(
        compacted.segmentAlerts.first.severityIconCode,
        PictogramCatalog.iconBloqueoRojo,
      );
    });

    test('GeoCoordinate computes reasonable Haversine distance and bearing',
        () {
      const start = GeoCoordinate(latitude: 19.4326, longitude: -99.1332);
      const north = GeoCoordinate(latitude: 19.4335, longitude: -99.1332);

      final dist = start.distanceToMeters(north);
      expect(dist, inInclusiveRange(95.0, 105.0));

      final bearing = start.bearingToDegrees(north);
      expect(bearing, closeTo(0.0, 1.0));
    });
  });
}
