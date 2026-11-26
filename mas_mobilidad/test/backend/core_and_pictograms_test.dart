import 'package:flutter_test/flutter_test.dart';
import 'package:mas_mobilidad/backend/backend.dart';

void main() {
  group('Core & Pictograms', () {
    test('BackendConfig defaults match +Movilidad specification', () {
      const config = BackendConfig();
      expect(config.geminiModel, 'gemini-2.5-flash');
      expect(config.maxPayloadBytes, 15360);
      expect(config.hasGeminiApiKey, isFalse);

      const liveConfig = BackendConfig(geminiApiKey: 'test-key-123');
      expect(liveConfig.hasGeminiApiKey, isTrue);
    });

    test('MobilityProfile wire codes and aliases round-trip cleanly', () {
      expect(
        MobilityProfile.fromWireCode('SILLA_DE_RUEDAS'),
        MobilityProfile.manualWheelchair,
      );
      expect(
        MobilityProfile.fromWireCode('SILLA_DE_RUEDAS_MANUAL'),
        MobilityProfile.manualWheelchair,
      );
      expect(
        MobilityProfile.fromWireCode('SILLA_DE_RUEDAS_ELECTRICA'),
        MobilityProfile.electricWheelchair,
      );
      expect(
        MobilityProfile.fromWireCode('MULETAS_BASTON_ANDADERA'),
        MobilityProfile.crutchesOrWalker,
      );
      expect(
        MobilityProfile.fromWireCode('ADULTO_MAYOR_MOVILIDAD_REDUCIDA'),
        MobilityProfile.olderAdultOrTemporary,
      );
      expect(
        () => MobilityProfile.fromWireCode('VEHICULO_PARTICULAR'),
        throwsA(isA<InvalidContractException>()),
      );
    });

    test('RouteCategory wire codes map accurately', () {
      expect(
        RouteCategory.fromWireCode('CATEGORIA_A_OPTIMA'),
        RouteCategory.categoryA,
      );
      expect(
        RouteCategory.fromWireCode('CATEGORIA_B_PRECAUCION'),
        RouteCategory.categoryB,
      );
      expect(
        RouteCategory.fromWireCode('CATEGORIA_C_BLOQUEADA'),
        RouteCategory.categoryC,
      );
      expect(
        () => RouteCategory.fromWireCode('UNKNOWN'),
        throwsA(isA<InvalidContractException>()),
      );
    });

    test('AccessibilityPalette provides Section 5 colorblind-safe tokens', () {
      final universal =
          AccessibilityPalette.forMode(ColorVisionMode.universalDefault);
      expect(universal.optimalHex, 0xFF005BBB);
      expect(universal.cautionHex, 0xFFF2B705);
      expect(universal.blockedHex, 0xFF9E1B42);
      expect(universal.usesPatternCue, isFalse);

      final tritan = AccessibilityPalette.forMode(ColorVisionMode.tritanopia);
      expect(tritan.optimalHex, 0xFF007A78);
      expect(tritan.cautionHex, 0xFFD9483B);
      expect(tritan.blockedHex, 0xFF7A1C32);

      final mono = AccessibilityPalette.forMode(ColorVisionMode.achromatopsia);
      expect(mono.blockedHex, 0xFF000000);
      expect(mono.usesPatternCue, isTrue);
      expect(
        mono.shapeForCategory(RouteCategory.categoryB),
        'WARNING_TRIANGLE_STRIPED',
      );
    });

    test('PictogramCatalog validates closed icon registry and mappings', () {
      expect(
        PictogramCatalog.isValidCode(PictogramCatalog.iconVerdeSillaRuedas),
        isTrue,
      );
      expect(PictogramCatalog.isValidCode('RANDOM_TEXT_STRING'), isFalse);

      expect(
        PictogramCatalog.routeStatusIconFor(
          RouteCategory.categoryA,
          MobilityProfile.manualWheelchair,
        ),
        PictogramCatalog.iconVerdeSillaRuedas,
      );
      expect(
        PictogramCatalog.routeStatusIconFor(
          RouteCategory.categoryC,
          MobilityProfile.crutchesOrWalker,
        ),
        PictogramCatalog.iconEstadoBloqueado,
      );
      expect(
        PictogramCatalog.severityIconFor(RouteCategory.categoryB),
        PictogramCatalog.iconPrecaucionAmarillo,
      );
    });
  });
}
