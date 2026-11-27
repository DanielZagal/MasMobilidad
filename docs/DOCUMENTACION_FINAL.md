# Documentación Oficial y Técnica: +Movilidad

> **Versión del código documentada:** `v0.4.0` (`commit 2ebdde4`, rama `main` / `front-end-changes`)  
> **Nota editorial:** Documento maestro independiente del [`README.md`](../README.md) y [`VERSION_HISTORY.md`](../VERSION_HISTORY.md), preparado para revisión manual o exportación a Google Drive. Los elementos aún no implementados en el código o pendientes de definición externa se señalan explícitamente como `[PENDIENTE]`.

---

## 1. Ficha del proyecto

| Campo | Detalle |
| :--- | :--- |
| **Proyecto** | **+Movilidad** |
| **Descripción breve** | Navegación peatonal accesible, *Offline-First*, comunitaria y 100% iconográfica para personas con discapacidad motriz |
| **Versión documentada** | `v0.4.0` (*Complete Bootleg Icon-Driven Functional Interface*) |
| **Equipo** | Equipo Los Doritos |
| **Integrantes** | Sergio Gerardo Cárdenas Mendoza, María Fernanda Vázquez Martínez, Daniel Gustavo Zagal Yescas |
| **Campus** | Coyoacán |
| **Repositorio** | [https://github.com/DanielZagal/MasMobilidad](https://github.com/DanielZagal/MasMobilidad) |
| **Licencia** | Apache-2.0 |

---

## 2. Resumen ejecutivo

**+Movilidad** es una aplicación Android **Offline-First** de navegación peatonal accesible diseñada para personas con discapacidad motriz, adultos mayores, usuarios con movilidad reducida temporal y peatones sin acceso continuo a datos móviles; además, genera diagnósticos georreferenciados útiles para colectivos ciudadanos y autoridades locales. Su arquitectura combina cartografía vectorial ligera (`MapLibre GL` + `PMTiles`), almacenamiento local `SQLite`, intercambio comunitario *Peer-to-Peer* mediante `Google Nearby Connections` en paquetes JSON menores a **`15 KB`**, una interfaz **100% iconográfica** libre de barreras idiomáticas y auditoría multimodal asíncrona con **`Gemini 2.5 Flash`** (con respaldo determinista local `MockGeminiAuditClient`), operando con fluidez en dispositivos Android de gama baja y media.

---

## 3. Problema, propuesta de solución, público objetivo y ODS

### 3.1 El problema
Las personas con discapacidad motriz enfrentan dos brechas urbanas cotidianas que limitan su autonomía al desplazarse a pie o al conectar con el transporte público:

1. **Invisibilidad de barreras arquitectónicas:** Los navegadores comerciales orientados a vehículos o peatones estándar no registran ni alertan sobre obstáculos críticos en vía pública como escalones sin rampa, banquetas cerradas, estrechamientos severos, pavimento dañado, pendientes pronunciadas o elevadores fuera de servicio.
2. **Brecha de conectividad:** Quienes no cuentan con plan de datos móviles o transitan por zonas sin señal (transporte subterráneo, pasos a desnivel y periferias urbanas) quedan excluidos de aplicaciones que exigen conexión permanente a internet.

### 3.2 Propuesta de solución
**+Movilidad** opera bajo el principio **Offline-First**: el teléfono almacena localmente las rutas categorizadas, los reportes de barreras, la evidencia fotográfica en formato `WebP`, las trazas `GNSS` y los paquetes cartográficos `.pmtiles`. Cuando dos usuarios cercanos se cruzan sin conexión, sus dispositivos intercambian alertas válidas `< 15 KB` por proximidad (`Bluetooth` / `Wi-Fi Direct`). Cuando el dispositivo recupera conectividad (`Wi-Fi` o datos móviles), sincroniza de forma asíncrona con la API de `Gemini 2.5 Flash` para auditar evidencia visual, depurar falsos reportes y recalcular rutas seguras sin sobrecargar el procesador del teléfono.

### 3.3 Público objetivo
* **Usuarios primarios:** Personas usuarias de silla de ruedas (manual o eléctrica), personas usuarias de muletas, bastones de apoyo o andaderas, adultos mayores, personas con movilidad reducida temporal, peatones en periferias urbanas y usuarios sin datos móviles.
* **Beneficiarios secundarios:** Colectivos ciudadanos y autoridades locales que requieren inventarios confiables y georreferenciados sobre el estado real de rampas, banquetas y elevadores.

### 3.4 Alineación con los Objetivos de Desarrollo Sostenible (ODS)

| ODS | Metas | Aporte directo de +Movilidad |
| :--- | :--- | :--- |
| **ODS 10: Reducción de las desigualdades** | `10.2` y `10.3` | Garantiza inclusión física, económica y comunicativa sin exigir saldo celular ni un idioma común (arquitectura *Offline-First* + P2P + interfaz 100% iconográfica). Reduce desvíos forzados, riesgos viales y tiempos de traslado. |
| **ODS 11: Ciudades y comunidades sostenibles** | `11.2`, `11.3` y `11.7` | Resuelve la accesibilidad peatonal de primera y última milla hacia el transporte público, convierte aceras y cruces en espacios transitables y autónomos, y construye un inventario ciudadano georreferenciado y auditado por IA para priorizar el mantenimiento urbano. |

---

## 4. Alcance del proyecto (`In-Scope` / `Out-of-Scope`)

### Dentro del alcance (`In-Scope`)
* Registro offline de trazas `GPS`/`GNSS`, telemetría de anomalías de movimiento y reportes iconográficos de barreras arquitectónicas en `SQLite`.
* Validación, checksum y compresión de evidencia fotográfica en formato `WebP` (con presupuesto máximo de `256 KB` por imagen).
* Renderizado de mapas vectoriales ligeros (`MapLibre` + `PMTiles`) enfocados en red peatonal accesible y tránsito, priorizando archivos `.pmtiles` locales y con resolución en línea de Protomaps en primer arranque.
* Intercambio comunitario *Peer-to-Peer* (P2P) sin internet mediante `Google Nearby Connections API` (`Strategy.P2P_CLUSTER`: `Bluetooth` / `Wi-Fi Direct`) con límite estricto `< 15 KB` (`< 15360` bytes UTF-8).
* Sincronización asíncrona al recuperar conectividad hacia la API REST de `Gemini 2.5 Flash` (y modo local de respaldo `MockGeminiAuditClient` cuando no hay `GEMINI_API_KEY`).
* Interfaz de usuario 100% iconográfica (pictogramas universales, formas geométricas, paletas para daltonismo y valores numéricos/unidades universales).

### Fuera del alcance (`Out-of-Scope`)
* Soporte multi-idioma, traducción de textos, lectores de pantalla o síntesis de voz (`TTS`).
* Navegación especializada para discapacidades visuales, auditivas o cognitivas.
* Monitoreo climático, integración con CONAGUA o alertas de inundaciones y desastres naturales.
* Hardware especializado (sensores externos propietarios o teléfonos satelitales).
* Ejecución local de modelos LLM pesados en el teléfono (la inferencia multimodal corre en la nube vía API de Gemini durante la sincronización).
* Enrutamiento vehicular, gestión de tráfico o cobertura inicial en zonas rurales no urbanizadas.

---

## 5. Documentación funcional y estado actual (`v0.4.0`)

### 5.1 Capacidades centrales y estado de implementación

| Capacidad | Comportamiento en el código actual (`v0.4.0`) | Pendiente / Siguiente iteración (`v0.5.0+`) |
| :--- | :--- | :--- |
| **Registro offline en campo** | `AppController`, `BarrierReportSheet` y `GeolocatorGnssAdapter` guardan reportes, confirmaciones `+1` y trazas GNSS (`GnssTraceRecorder` + `MovementAnomalyDetector`) en `SQLite` (`SqliteLocalStore`). | Reemplazar el buffer `WebP` de prueba (`_buildSampleWebpBuffer()`) por captura real desde cámara física (`[PENDIENTE]` en `v0.5.0`). |
| **Cartografía vectorial (`MapLibre` + `PMTiles`)** | `PmTilesSourceResolver` prioriza `.pmtiles` locales en `PmTilesCatalog` y, si no existen, resuelve el último build de Protomaps (`builds.json` con respaldo `20261126.pmtiles`). `PmTilesStyleBuilder` genera estilos MapLibre v8 sin `glyphs` ni capas `symbol`. | Gestor in-app para descargar, actualizar y borrar paquetes `.pmtiles` regionales (`[PENDIENTE]`). |
| **Superposiciones y navegación en mapa** | `MapOverlayGeoJsonBuilder` genera un `FeatureCollection` de puntos de barreras coloreados por severidad y paleta (`CircleLayer`), y `RouteStatusBanner` / `RouteAlertsSheet` muestran estado, confianza, tamaño y alertas de la ruta enfocada (`RUTA-CENTRO-042`). | Polilíneas categorizadas A/B/C (`LineLayer`), selección de origen/destino entre múltiples rutas, marcadores táctiles con pictograma y guía activa giro a giro (`[PENDIENTE]`). |
| **Propagación comunitaria P2P** | `AndroidNearbyTransport` + `P2pSyncManager` anuncian/descubren pares (`com.masmovilidad.p2p`, `Strategy.P2P_CLUSTER`), validan `< 15 KB`, deduplican por FNV-1a 64-bit y fusionan actualizaciones en `SQLite`. | Indicadores visuales en pantalla cuando ingrese un paquete P2P nuevo o falten permisos Bluetooth/Wi-Fi (`[PENDIENTE]`). |
| **Categorización y sincronización asíncrona** | `AccessibilityCategorizer` clasifica rutas localmente; `BootlegControlDock` dispara `AsyncSyncCoordinator.runSyncCycle()` contra `GeminiFlashRestClient` (`gemini-2.5-flash`) o `MockGeminiAuditClient`. | Servidor intermedio en Google Cloud para centralización histórica/colectivos (`[PENDIENTE]`). |

### 5.2 Perfiles de movilidad (`MobilityProfile`)

El motor `AccessibilityCategorizer` (`lib/backend/routing/accessibility_categorizer.dart`) evalúa cada barrera según el perfil motriz activo (`lib/backend/core/mobility_profile.dart`):

| Perfil de movilidad | Código de intercambio (`perfil_motriz`) | Ancho libre mínimo | Pendiente cómoda máx. | Escalón máx. tolerado | Requiere rampas continuas |
| :--- | :--- | :---: | :---: | :---: | :---: |
| **Silla de ruedas manual** | `SILLA_DE_RUEDAS` *(alias: `SILLA_DE_RUEDAS_MANUAL`)* | `0.90 m` | `6.0 %` | `2.0 cm` | Sí |
| **Silla de ruedas eléctrica** | `SILLA_DE_RUEDAS_ELECTRICA` | `1.00 m` | `8.0 %` | `2.0 cm` | Sí |
| **Muletas / bastón / andadera** | `MULETAS_BASTON_ANDADERA` | `0.80 m` | `7.0 %` | `5.0 cm` | No |
| **Adultos mayores / movilidad reducida temporal** | `ADULTO_MAYOR_MOVILIDAD_REDUCIDA` | `0.75 m` | `8.0 %` | `10.0 cm` | No |

### 5.3 Categorías de accesibilidad de rutas (`RouteCategory`)

| Categoría | Código (`categoria_accesibilidad`) | Peso | Reglas deterministas en `AccessibilityCategorizer` |
| :--- | :--- | :---: | :--- |
| **Categoría A — Óptima** | `CATEGORIA_A_OPTIMA` | `0` | Sin cierres, escalones críticos, estrechamientos ni anomalías GNSS recientes. |
| **Categoría B — Precaución** | `CATEGORIA_B_PRECAUCION` | `1` | Ancho `< minClearanceMeters` (hasta 75%), pendiente `> maxComfortableSlopePercent` (hasta 1.5x), pavimento dañado, obstáculo temporal o anomalías GNSS detectadas. |
| **Categoría C — Bloqueada / Degradada** | `CATEGORIA_C_BLOQUEADA` | `2` | Banqueta cerrada (`ICON_BANQUETA_CERRADA`), elevador fuera de servicio (`ICON_ELEVADOR_FUERA_SERVICIO`), escalón sin rampa para silla de ruedas, ancho `< 75%` del mínimo, escalón `> maxStepHeightCm`, pendiente `> 1.5x` o bloqueo rojo con `>= 2` confirmaciones. |

---

## 6. Accesibilidad visual y paletas para daltonismo

> **Regla de diseño implementada:** `+Movilidad` nunca depende únicamente del color para comunicar estados críticos. En `lib/backend/core/accessibility_palette.dart` y `lib/app/widgets/pictogram_badge.dart`, cada categoría combina **color + ícono + forma geométrica + grosor de borde** (y `line-dasharray` en mapa para acromatopsia).

| Modo (`ColorVisionMode`) | Eje / criterio | Óptima (Cat. A) | Precaución (Cat. B) | Bloqueada (Cat. C) | Fondo / Trazo | Forma y borde (`PictogramBadge`) |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| **`universalDefault`** | Azul – Amarillo + luminancia | `#005BBB` | `#F2B705` | `#9E1B42` | `#F8FAFC` / `#111827` | Círculo (`2.0 px`), Cuadrado redondeado (`2.5 px`), Octágono (`3.5 px`) |
| **`protanopiaDeuteranopia`** | Azul – Amarillo + luminancia | `#005BBB` | `#F2B705` | `#9E1B42` | `#F8FAFC` / `#111827` | Mismos tokens y formas universales |
| **`tritanopia`** | Rojo – Turquesa (`Teal`) | `#007A78` | `#D9483B` | `#7A1C32` | `#FAFAFA` / `#18181B` | Círculo, Cuadrado redondeado, Octágono |
| **`achromatopsia`** | Escala de grises + bordes reforzados (`usesPatternCue = true`) | `#9CA3AF` | `#737373` | `#000000` | `#FFFFFF` / `#111111` | Bordes `+1.5 px` extra (`3.5 / 4.0 / 5.0 px`) y `line-dasharray: [4, 2]` en capa `transit` |

---

## 7. Documentación técnica

### 7.1 Arquitectura modular

El código separa estrictamente el **dominio en Dart puro** (`lib/backend/`, cero dependencias de Flutter UI) de los **adaptadores nativos Android** (`lib/platform/offline/`), la **capa cartográfica** (`lib/platform/map/`) y la **interfaz iconográfica** (`lib/app/`).

```mermaid
flowchart TD
    UI["Interfaz 100% Iconográfica (lib/app/)\nIconMapScreen · RouteStatusBanner · BarrierReportSheet · BootlegControlDock"]
    CTRL["AppController (ChangeNotifier)"]
    MAP["Plataforma Cartográfica (lib/platform/map/)\nPmTilesSourceResolver · PmTilesStyleBuilder"]
    OFF["Adaptadores Android (lib/platform/offline/)\nSqliteLocalStore · GeolocatorGnssAdapter\nFlutterWebpEncoder · AndroidNearbyTransport"]
    CORE["Backend Dart Puro (lib/backend/)\nMasMobilidadBackend · 9 Módulos"]
    DB[("SQLite Local\nmas_movilidad.db")]
    P2P["Google Nearby Connections\nP2P_CLUSTER (< 15 KB)"]
    AI["Gemini 2.5 Flash REST API\n(Fallback: MockGeminiAuditClient)"]

    UI --> CTRL
    CTRL --> MAP
    CTRL --> OFF
    OFF --> CORE
    CORE --> DB
    OFF <--> P2P
    CORE <-- "Sync asíncrona (Wi-Fi / Datos)" --> AI
```

### 7.2 Stack tecnológico real

| Capa / Componente | Tecnología / Paquete (`pubspec.yaml` / Gradle) | Función en el proyecto |
| :--- | :--- | :--- |
| **Plataforma objetivo** | Android API `24+` (Android `7.0+`, `minSdk = maxOf(flutter.minSdkVersion, 24)`) | Requerido por `maplibre_gl` para soporte `pmtiles://` en gama baja y media. |
| **Framework y lenguaje** | Flutter + Dart SDK `^3.13.5` | Aplicación multiplataforma enfocada en Android con compilación nativa ARM. |
| **Base de datos local** | `sqflite: ^2.4.6` + `path_provider: ^2.1.6` + `path: ^1.9.1` (`sqflite_common_ffi: ^2.4.7` en tests) | Almacenamiento local offline en `mas_movilidad.db` con `SqliteSchema` v1. |
| **Cartografía offline/online** | `maplibre_gl: ^0.28.1` + `PMTiles` (Protomaps v4) | Renderizado vectorial de red peatonal y transporte público sin `glyphs` externos. |
| **GNSS / Ubicación** | `geolocator: ^14.1.2` | Flujo de posiciones GPS/GNSS filtrado por precisión y desplazamiento. |
| **Comunicación P2P** | `nearby_connections: ^4.3.0` (`Strategy.P2P_CLUSTER`) | Intercambio directo de paquetes `< 15 KB` por Bluetooth y Wi-Fi Direct. |
| **Compresión multimedia** | `flutter_image_compress: ^2.5.1` | Codificación de fotografías a `WebP` (calidad `75`, máx. `1280 px`, tope `256 KB`). |
| **Formato de intercambio** | JSON UTF-8 compacto (`< 15360` bytes) | Contratos `RouteAccessibilityPayload` validados por `PayloadValidator`. |
| **Inteligencia Artificial** | `Gemini 2.5 Flash` vía HTTP REST (`dart:io` `HttpClient`) | Auditoría multimodal (`WebP` + `GNSS` + reportes) en `generativelanguage.googleapis.com/v1beta`. |
| **Backend / Servidor intermedio** | `[PENDIENTE]` (Google Cloud) | Actualmente el cliente llama directo a Gemini REST API con fallback local `MockGeminiAuditClient`. |

### 7.3 Estructura de módulos del código (`mas_mobilidad/`)

* **`lib/main.dart`**: Punto de entrada (`MasMobilidadApp`), reactivo a `AppController` y `MasMobilidadTheme`.
* **`lib/app/`**:
  * `app_controller.dart`: Ciclo de arranque, lectura de estado local, reportes, confirmaciones `+1`, grabación GNSS, toggle P2P, sincronización y cambio de perfil/paleta.
  * `app_theme.dart`: Generación de `ThemeData` Material 3 de alto contraste desde `AccessibilityPalette`.
  * `icon_map_screen.dart`: Mapa `MapLibreMap`, HUD flotante y sincronización de capa GeoJSON de barreras.
  * `map_overlay_geojson.dart`: Constructor `FeatureCollection` de barreras.
  * `widgets/`: `pictogram_badge.dart`, `route_status_banner.dart`, `barrier_report_sheet.dart`, `bootleg_control_dock.dart`.
* **`lib/backend/` (9 módulos en Dart puro + fachada `mas_mobilidad_backend.dart`)**:
  1. `core/`: `BackendConfig` (`GEMINI_API_KEY`, tope `15360` bytes), excepciones tipadas, `MobilityProfile`, `RouteCategory`, `AccessibilityPalette`.
  2. `pictograms/`: `PictogramCatalog` (registro cerrado de 27 códigos `ICON_*`).
  3. `models/`: `GeoCoordinate` (Haversine y rumbo), `RouteAccessibilityPayload`, `SegmentAlert`, `PayloadValidator`, `PayloadCompactor`, `BarrierReport`, `PhotoEvidence`, `GnssTrace`, `TelemetryAnomaly`.
  4. `storage/`: `LocalDatabaseRepository`, `InMemoryLocalStore`, `JsonFileLocalStore` (escritura atómica), `SqliteSchema`.
  5. `telemetry/`: `GnssTraceRecorder` (filtra lecturas con precisión `> 25 m` y ruido `< 1.5 m` salvo cambios bruscos de velocidad `>= 0.35 m/s`) y `MovementAnomalyDetector` (paradas bruscas `>= 8 s` tras caminar `>= 0.7 m/s`, y giros en U `>= 150°` dentro de `30 s` y `40 m`).
  6. `media/`: `WebpEvidenceProcessor` (verifica cabecera `RIFF....WEBP`, digest FNV-1a 64-bit y tope `256 KB`).
  7. `routing/`: `AccessibilityCategorizer` y `PmTilesCatalog`.
  8. `p2p/`: `NearbyTransport`, `LoopbackNearbyMesh`, `P2pSyncManager` (deduplicación FNV-1a y fusión determinista: acepta si no existe copia local, si escala severidad con confianza `>= 0.70` o si la confianza entrante es estrictamente mayor).
  9. `sync/`: `DartIoHttpTransport`, `GeminiFlashRestClient`, `MockGeminiAuditClient`, `GeminiClientFactory`, `AsyncSyncCoordinator`.
* **`lib/platform/offline/`**: `AndroidOfflineBackendFactory`, `OfflinePathsResolver`, `SqliteLocalStore`, `GeolocatorGnssAdapter`, `FlutterWebpEncoder`, `AndroidNearbyTransport`.
* **`lib/platform/map/`**: `PmTilesSourceResolver`, `PmTilesStyleBuilder`.
* **`test/`**: Pruebas unitarias en `test/backend/`, `test/platform/offline/`, `test/platform/map/`, `test/app/` y `test/widget_test.dart`.

### 7.4 Esquema SQLite (`SqliteSchema.schemaVersion = 1`)

Almacenado en `<app_documents>/mas_mobilidad/mas_mobilidad.db`:
* **`routes`**: `(route_id, mobility_profile)` PK, `category`, `status_icon`, `confidence`, `payload_json`, `updated_at_ms`.
* **`barrier_reports`**: `report_id` PK, `route_id`, `latitude`, `longitude`, `barrier_icon`, `severity_icon`, `mobility_profile`, `clearance_meters`, `slope_percent`, `step_height_cm`, `confirmations_count`, `webp_path`, `webp_checksum`, `photo_evidence_json`, `sync_status` (`PENDING_LOCAL`, `SHARED_P2P`, `SYNCED_CLOUD`, `REJECTED_BY_AUDIT`), `created_at_ms`.
* **`gnss_traces`**: `trace_id` PK, `mobility_profile`, `points_json`, `anomalies_json`, `started_at_ms`, `ended_at_ms`, `synced`.
* **`sync_metadata`**: `meta_key` PK, `meta_value` (almacena `last_sync_epoch_ms`).
* **Índices**: `idx_reports_route_status` y `idx_traces_synced`.

### 7.5 Integración con Gemini 2.5 Flash, contrato JSON y catálogo de pictogramas

* **Endpoint:** `POST https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=<GEMINI_API_KEY>` (con `temperature: 0.1` y `responseMimeType: "application/json"`).
* **Resolución de clave (`BackendConfig.fromEnvironment`):** revisa parámetro explícito -> `--dart-define=GEMINI_API_KEY=...` -> `Platform.environment['GEMINI_API_KEY']`. Si falta o está vacía, `GeminiClientFactory.create` usa `MockGeminiAuditClient` sin errores.
* **Insumos enviados por lote `(routeId, profile)`:** JSON contextual (`ruta_id`, `perfil_motriz`, `umbrales_perfil`, `reportes` sin `base64_data` inline, `trazas_gnss`, `codigos_pictogramas_validos`) + partes multimodales `inline_data` con `mime_type: "image/webp"` para cada foto adjunta.
* **Validación y compactación:** `PayloadCompactor.fitWithinBudget` recorta primero alertas más lejanas y de menor severidad (y atributos si es necesario) y `PayloadValidator` exige `utf8ByteSize < 15360`, `puntaje_confianza` en `[0.0, 1.0]`, coordenadas WGS-84 válidas y códigos registrados.

**Ejemplo del contrato JSON (`< 15 KB`):**

```json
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
```

**Catálogo cerrado completo de 27 códigos (`PictogramCatalog`):**
* **Estado de ruta (`icono_estado_ruta`):** `ICON_VERDE_SILLA_RUEDAS`, `ICON_AMARILLO_SILLA_RUEDAS`, `ICON_ROJO_SILLA_RUEDAS`, `ICON_ESTADO_OPTIMO`, `ICON_ESTADO_PRECAUCION`, `ICON_ESTADO_BLOQUEADO`.
* **Atributos (`pictogramas_atributos_ruta`):** `ICON_RAMPA_CONTINUA`, `ICON_PAVIMENTO_REGULAR`, `ICON_ANCHO_MINIMO_OK`, `ICON_ELEVADOR_ACTIVO`, `ICON_CRUCE_SEGURO`.
* **Barreras (`icono_barrera`):** `ICON_ESTRECHAMIENTO_BANQUETA`, `ICON_ESCALON_SIN_RAMPA`, `ICON_BANQUETA_CERRADA`, `ICON_ELEVADOR_FUERA_SERVICIO`, `ICON_PENDIENTE_PRONUNCIADA`, `ICON_PAVIMENTO_DANADO`, `ICON_OBSTACULO_TEMPORAL`.
* **Severidad (`icono_severidad`):** `ICON_OPTIMO_VERDE`, `ICON_PRECAUCION_AMARILLO`, `ICON_BLOQUEO_ROJO`.
* **Maniobras (`icono_maniobra`):** `ICON_MANTENER_IZQUIERDA`, `ICON_MANTENER_DERECHA`, `ICON_CONTINUAR_FRENTE`, `ICON_DESVIO_ALTERNATIVO`, `ICON_DETENERSE_REGRESAR`, `ICON_USAR_RAMPA`.

### 7.6 Permisos Android, compilación y pruebas

* **Permisos declarados (`AndroidManifest.xml`):** `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `BLUETOOTH` / `BLUETOOTH_ADMIN` (`maxSdkVersion="30"`), `BLUETOOTH_ADVERTISE`, `BLUETOOTH_CONNECT`, `BLUETOOTH_SCAN`, `ACCESS_WIFI_STATE`, `CHANGE_WIFI_STATE`, `NEARBY_WIFI_DEVICES`. (`CAMERA` queda `[PENDIENTE]` al integrar cámara real en `v0.5.0`).
* **Configuración Gradle:** `JavaVersion.VERSION_17`, Gradle `9.3.1`, `android/gradle.properties` con `-Xmx8G` (ajustable según RAM del equipo compilador) y espejo Maven `https://maven.aliyun.com/repository/google` delante de `google()` en `settings.gradle.kts` y `build.gradle.kts`. Identificador de paquete aún en plantilla `com.example.mas_mobilidad` (`[PENDIENTE]` personalizar para publicación).

```bash
cd mas_mobilidad
flutter pub get
flutter analyze
flutter test --no-test-assets -j 1

# Ejecución en teléfono Android conectado por USB (modo local Mock):
flutter run

# Ejecución en teléfono Android conectado a Gemini 2.5 Flash real:
flutter run --dart-define=GEMINI_API_KEY=TU_API_KEY

# Compilar APK de depuración:
flutter build apk --debug
```

---

## 8. Accesibilidad e impacto

* **Accesibilidad motriz personalizada:** No trata igual a todas las personas con movilidad reducida; pondera anchos libres, pendientes y altura de escalones según el perfil motriz activo.
* **Accesibilidad comunicativa universal:** Interfaz 100% iconográfica con formas geométricas diferenciadas, alto contraste y cuatro paletas seguras para daltonismo, sin depender de lectura extensa ni audio.
* **Accesibilidad económica y tecnológica:** Funciona sin datos móviles ni cobertura continua en teléfonos Android estándar de gama baja y media (`API 24+`), delegando la carga pesada de IA de forma asíncrona y usando paquetes `< 15 KB`.
* **Impacto buscado:** Reducir desvíos forzados y riesgos viales en primera y última milla hacia el transporte público, fomentar redes de ayuda peatonal por proximidad y construir un inventario ciudadano auditable para priorizar reparaciones urbanas.

---

## 9. Documentación complementaria

* Consulta la guía paso a paso para usuarios finales en [`MANUAL_DE_USUARIO.md`](MANUAL_DE_USUARIO.md).
