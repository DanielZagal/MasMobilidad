/// Module: pictograms/pictogram_catalog.dart
/// Responsibility: Single source of truth for all standardized universal
///   pictogram codes used in +Movilidad navigation, alerts, and JSON contracts.
/// +Movilidad Spec Alignment:
///   - Section 1 & 6: 100% icon-driven communication; zero verbose text or
///     language-dependent strings in exchange payloads.
/// Verification: Covered by `test/backend/core_and_pictograms_test.dart` and
///   enforced at runtime by `PayloadValidator`.
library;

import '../core/mobility_profile.dart';
import '../core/route_category.dart';

/// Functional group of a standardized +Movilidad pictogram code.
enum PictogramCategory {
  routeStatus,
  routeAttribute,
  barrier,
  severity,
  maneuver,
}

/// Closed registry of universal pictogram codes validated across client, P2P,
/// and Gemini 2.5 Flash sync responses.
abstract final class PictogramCatalog {
  // ---------------------------------------------------------------------------
  // Route Status Icons (`icono_estado_ruta`)
  // ---------------------------------------------------------------------------
  static const String iconVerdeSillaRuedas = 'ICON_VERDE_SILLA_RUEDAS';
  static const String iconAmarilloSillaRuedas = 'ICON_AMARILLO_SILLA_RUEDAS';
  static const String iconRojoSillaRuedas = 'ICON_ROJO_SILLA_RUEDAS';
  static const String iconEstadoOptimo = 'ICON_ESTADO_OPTIMO';
  static const String iconEstadoPrecaucion = 'ICON_ESTADO_PRECAUCION';
  static const String iconEstadoBloqueado = 'ICON_ESTADO_BLOQUEADO';

  // ---------------------------------------------------------------------------
  // Route Attribute Icons (`pictogramas_atributos_ruta`)
  // ---------------------------------------------------------------------------
  static const String iconRampaContinua = 'ICON_RAMPA_CONTINUA';
  static const String iconPavimentoRegular = 'ICON_PAVIMENTO_REGULAR';
  static const String iconAnchoMinimoOk = 'ICON_ANCHO_MINIMO_OK';
  static const String iconElevadorActivo = 'ICON_ELEVADOR_ACTIVO';
  static const String iconCruceSeguro = 'ICON_CRUCE_SEGURO';

  // ---------------------------------------------------------------------------
  // Architectural Barrier Icons (`icono_barrera`)
  // ---------------------------------------------------------------------------
  static const String iconEstrechamientoBanqueta =
      'ICON_ESTRECHAMIENTO_BANQUETA';
  static const String iconEscalonSinRampa = 'ICON_ESCALON_SIN_RAMPA';
  static const String iconBanquetaCerrada = 'ICON_BANQUETA_CERRADA';
  static const String iconElevadorFueraServicio =
      'ICON_ELEVADOR_FUERA_SERVICIO';
  static const String iconPendientePronunciada = 'ICON_PENDIENTE_PRONUNCIADA';
  static const String iconPavimentoDanado = 'ICON_PAVIMENTO_DANADO';
  static const String iconObstaculoTemporal = 'ICON_OBSTACULO_TEMPORAL';

  // ---------------------------------------------------------------------------
  // Severity Icons (`icono_severidad`)
  // ---------------------------------------------------------------------------
  static const String iconOptimoVerde = 'ICON_OPTIMO_VERDE';
  static const String iconPrecaucionAmarillo = 'ICON_PRECAUCION_AMARILLO';
  static const String iconBloqueoRojo = 'ICON_BLOQUEO_ROJO';

  // ---------------------------------------------------------------------------
  // Maneuver Icons (`icono_maniobra`)
  // ---------------------------------------------------------------------------
  static const String iconMantenerIzquierda = 'ICON_MANTENER_IZQUIERDA';
  static const String iconMantenerDerecha = 'ICON_MANTENER_DERECHA';
  static const String iconContinuarFrente = 'ICON_CONTINUAR_FRENTE';
  static const String iconDesvioAlternativo = 'ICON_DESVIO_ALTERNATIVO';
  static const String iconDetenerseRegresar = 'ICON_DETENERSE_REGRESAR';
  static const String iconUsarRampa = 'ICON_USAR_RAMPA';

  /// Lookup map from each registered pictogram code to its [PictogramCategory].
  static const Map<String, PictogramCategory> registry = {
    // Route Status
    iconVerdeSillaRuedas: PictogramCategory.routeStatus,
    iconAmarilloSillaRuedas: PictogramCategory.routeStatus,
    iconRojoSillaRuedas: PictogramCategory.routeStatus,
    iconEstadoOptimo: PictogramCategory.routeStatus,
    iconEstadoPrecaucion: PictogramCategory.routeStatus,
    iconEstadoBloqueado: PictogramCategory.routeStatus,

    // Route Attributes
    iconRampaContinua: PictogramCategory.routeAttribute,
    iconPavimentoRegular: PictogramCategory.routeAttribute,
    iconAnchoMinimoOk: PictogramCategory.routeAttribute,
    iconElevadorActivo: PictogramCategory.routeAttribute,
    iconCruceSeguro: PictogramCategory.routeAttribute,

    // Barriers
    iconEstrechamientoBanqueta: PictogramCategory.barrier,
    iconEscalonSinRampa: PictogramCategory.barrier,
    iconBanquetaCerrada: PictogramCategory.barrier,
    iconElevadorFueraServicio: PictogramCategory.barrier,
    iconPendientePronunciada: PictogramCategory.barrier,
    iconPavimentoDanado: PictogramCategory.barrier,
    iconObstaculoTemporal: PictogramCategory.barrier,

    // Severity
    iconOptimoVerde: PictogramCategory.severity,
    iconPrecaucionAmarillo: PictogramCategory.severity,
    iconBloqueoRojo: PictogramCategory.severity,

    // Maneuvers
    iconMantenerIzquierda: PictogramCategory.maneuver,
    iconMantenerDerecha: PictogramCategory.maneuver,
    iconContinuarFrente: PictogramCategory.maneuver,
    iconDesvioAlternativo: PictogramCategory.maneuver,
    iconDetenerseRegresar: PictogramCategory.maneuver,
    iconUsarRampa: PictogramCategory.maneuver,
  };

  /// Returns `true` if [code] is registered in the closed pictogram catalog.
  static bool isValidCode(String code) => registry.containsKey(code);

  /// Returns the [PictogramCategory] of [code], or `null` if unregistered.
  static PictogramCategory? categoryOf(String code) => registry[code];

  /// Returns all registered pictogram codes belonging to [category].
  static List<String> codesInCategory(PictogramCategory category) => registry
      .entries
      .where((entry) => entry.value == category)
      .map((entry) => entry.key)
      .toList(growable: false);

  /// Maps a [RouteCategory] and [MobilityProfile] to the primary route status
  /// pictogram (`icono_estado_ruta`).
  static String routeStatusIconFor(
    RouteCategory category,
    MobilityProfile profile,
  ) {
    final isWheelchair = profile == MobilityProfile.manualWheelchair ||
        profile == MobilityProfile.electricWheelchair;

    if (isWheelchair) {
      return switch (category) {
        RouteCategory.categoryA => iconVerdeSillaRuedas,
        RouteCategory.categoryB => iconAmarilloSillaRuedas,
        RouteCategory.categoryC => iconRojoSillaRuedas,
      };
    }

    return switch (category) {
      RouteCategory.categoryA => iconEstadoOptimo,
      RouteCategory.categoryB => iconEstadoPrecaucion,
      RouteCategory.categoryC => iconEstadoBloqueado,
    };
  }

  /// Maps a [RouteCategory] to its standardized severity pictogram code.
  static String severityIconFor(RouteCategory category) {
    return switch (category) {
      RouteCategory.categoryA => iconOptimoVerde,
      RouteCategory.categoryB => iconPrecaucionAmarillo,
      RouteCategory.categoryC => iconBloqueoRojo,
    };
  }
}
