# +Movilidad

Aplicación Android **Offline-First** de navegación peatonal accesible y **100% iconográfica** para personas con discapacidad motriz, adultos mayores y usuarios con movilidad reducida temporal, optimizada para funcionar con fluidez en dispositivos Android de gama baja y media.

Toda la navegación, los reportes ciudadanos y las alertas de proximidad se comunican exclusivamente mediante **pictogramas universales estandarizados**, flechas direccionales y señales visuales de alto contraste, sin textos largos dependientes de idioma ni síntesis de voz (`TTS`).

> Repositorio: [https://github.com/DanielZagal/MasMobilidad](https://github.com/DanielZagal/MasMobilidad)

---

## 1. Visión y qué queremos lograr

En muchas ciudades, la infraestructura peatonal cambia constantemente por obras, banquetas dañadas, rampas obstruidas o elevadores fuera de servicio, y la conectividad móvil no siempre está garantizada. **+Movilidad** busca ofrecer autonomía y seguridad en los desplazamientos peatonales diarios mediante una arquitectura diseñada para operar sin depender de conexión continua a internet.

### Objetivos del proyecto

- **Operar Offline-First sin datos móviles ni cobertura continua:** persistencia local completa, mapas vectoriales descargables y enrutamiento resiliente en dispositivos Android de gama baja y media.
- **Comunicar de forma 100% iconográfica:** reemplazar instrucciones textuales extensas y síntesis de voz (`TTS`) por pictogramas universales de alto contraste, flechas direccionales y códigos geométricos accesibles.
- **Capturar evidencia y telemetría en campo:** registrar trazas GNSS, anomalías de desplazamiento (detenciones bruscas o retornos inesperados), reportes de barreras arquitectónicas y evidencia fotográfica comprimida en `WebP` dentro de una base de datos local `SQLite`.
- **Propagar alertas comunitarias P2P sin internet:** intercambiar actualizaciones ligeras entre dispositivos cercanos mediante `Google Nearby Connections API` (`Bluetooth` / `Wi-Fi Direct`) usando paquetes JSON ultracompactos menores a **`15 KB`** (`< 15360` bytes UTF-8).
- **Auditar y categorizar rutas de manera asíncrona con IA:** al recuperar conectividad (`Wi-Fi` o datos móviles), enviar los reportes, trazas y fotografías `WebP` para análisis visual y categorización mediante `Gemini 2.5 Flash`, con **fallback local determinista** (`MockGeminiAuditClient`) cuando la variable `GEMINI_API_KEY` no está configurada.

---

## 2. Alcance del proyecto

### Dentro del alcance (In-Scope)

- Registro offline de trazas GPS/GNSS, telemetría de movimiento y reportes de barreras arquitectónicas en base de datos local (`SQLite` / `Room`).
- Captura, validación y compresión de evidencia fotográfica en formato `WebP`.
- Renderizado de mapas vectoriales ligeros (`MapLibre Native` + `PMTiles`) enfocados en redes peatonales accesibles y transporte público (con precedencia para archivos `.pmtiles` locales offline y resolución online de Protomaps en el primer arranque).
- Intercambio comunitario peer-to-peer (P2P) sin internet ni datos móviles entre dispositivos cercanos mediante `Google Nearby Connections API` (`Bluetooth` / `Wi-Fi Direct`).
- Sincronización asíncrona al recuperar conectividad (`Wi-Fi` o datos móviles) hacia el flujo de auditoría que consulta la API de Gemini (`Gemini 2.5 Flash`).
- Interfaz de usuario **100% iconográfica**, categorización de tramos y alertas mediante paquetes JSON de intercambio `< 15 KB`.

### Fuera del alcance (Out-of-Scope)

- Soporte multi-idioma, traducción de textos, lectores de pantalla o síntesis de voz (`TTS`).
- Navegación especializada para discapacidades visuales, auditivas o cognitivas.
- Monitoreo climático, integración con CONAGUA o alertas de inundaciones y desastres naturales.
- Hardware especializado (sensores externos propietarios o teléfonos satelitales).
- Ejecución local de modelos LLM pesados en el teléfono (la inferencia multimodal se realiza vía Gemini API durante la sincronización asíncrona).
- Enrutamiento vehicular, gestión de tráfico o cobertura inicial en zonas rurales no urbanizadas.

---

## 3. Perfiles de movilidad y reglas de categorización

El motor de categorización (`AccessibilityCategorizer`) evalúa pendiente, escalones, ancho libre y barreras recientes en función del perfil motriz activo:

### Perfiles de movilidad

| Perfil de movilidad | Código de intercambio (`perfil_motriz`) | Ancho libre mínimo | Pendiente cómoda máx. | Escalón máx. tolerado | Requiere rampas continuas |
| :--- | :--- | :---: | :---: | :---: | :---: |
| **Silla de ruedas manual** | `SILLA_DE_RUEDAS` | `0.90 m` | `6.0 %` | `2.0 cm` | Sí |
| **Silla de ruedas eléctrica** | `SILLA_DE_RUEDAS_ELECTRICA` | `1.00 m` | `8.0 %` | `2.0 cm` | Sí |
| **Muletas / bastón / andadera** | `MULETAS_BASTON_ANDADERA` | `0.80 m` | `7.0 %` | `5.0 cm` | No |
| **Adultos mayores / movilidad reducida temporal** | `ADULTO_MAYOR_MOVILIDAD_REDUCIDA` | `0.75 m` | `8.0 %` | `10.0 cm` | No |

### Categorías de accesibilidad de ruta

- **Categoría A — Óptima (`CATEGORIA_A_OPTIMA`):** ruta óptima y accesible para el perfil seleccionado (rampas funcionales y continuas, pavimento regular, ancho libre adecuado y sin obstrucciones recientes).
- **Categoría B — Precaución (`CATEGORIA_B_PRECAUCION`):** ruta transitable con precaución (irregularidades menores, pendientes moderadas o estrechamientos temporales); muestra visualmente el punto exacto de la alerta y el pictograma de maniobra recomendada.
- **Categoría C — Bloqueada / Degradada (`CATEGORIA_C_BLOQUEADA`):** ruta no recomendada o bloqueada para el perfil de movilidad (escalones sin rampa, cierre total de banqueta o elevador fuera de servicio); degrada el tramo obstruido y prioriza una alternativa accesible.

---

## 4. Accesibilidad visual y paletas seguras para daltonismo

> **Regla crítica de diseño:** +Movilidad **nunca depende únicamente del color** para comunicar estados críticos (óptimo, precaución o bloqueado). Cada estado cromático se combina siempre con íconos diferenciados, formas geométricas (`CHECK_CIRCLE_SOLID`, `WARNING_TRIANGLE_OUTLINE`, `BLOCK_CROSS_OCTAGON`), contrastes de luminancia y patrones rayados o bordes reforzados en modo monocromático.

| Modo de visión cromática | Eje / criterio principal | Qué se evita | Óptima (Cat. A) | Precaución (Cat. B) | Bloqueada (Cat. C) | Fondo / Elementos alto contraste |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Paleta Universal por defecto** (`universalDefault`) | Azul – Amarillo + luminancia | Rojo y verde sin diferenciación | Azul `#005BBB` | Amarillo / Ámbar `#F2B705` | Magenta oscuro `#9E1B42` | `#F8FAFC` / `#111827` |
| **Protanopía / Deuteranopía** (Espectro Rojo-Verde) | Eje Azul – Amarillo + luminancia | Rojo y verde juntos sin cambio de luminancia | Azul `#005BBB` (`#0F4C81`) | Amarillo / Ámbar `#F2B705` (`#FFC107`) | Magenta oscuro `#9E1B42` (o Naranja quemado `#C84B00`) | `#F8FAFC` / `#111827` (u oscuro `#0F172A` / `#F8FAFC`) |
| **Tritanopía** (Espectro Azul-Amarillo) | Eje Rojo – Turquesa (`Teal`) | Azul y amarillo como contrastes primarios | Turquesa saturado `#007A78` | Coral / Naranja rojizo `#D9483B` | Carmesí / Borgoña `#7A1C32` | `#FAFAFA` / `#18181B` |
| **Acromatopsia** (Escala de grises) | Luminancia, bordes y patrones | Depender del tono de color | Gris medio-claro `#9CA3AF` (o `#E5E7EB` sobre `#111111`) con borde sólido | Gris medio `#737373` con patrón rayado o triángulo | Negro `#000000` (con marco `#F3F4F6`) o Blanco `#FFFFFF` con borde oscuro | `#FFFFFF` / `#111111` |

---

## 5. Arquitectura modular y estructura del repositorio

El proyecto separa estrictamente la lógica de dominio Offline-First en **Dart puro** (`lib/backend/`) de los adaptadores nativos de Android (`lib/platform/offline/`), la capa cartográfica (`lib/platform/map/`) y la interfaz iconográfica (`lib/app/`).

### Estructura principal

```text
+Mobilidad/
├── README.md
├── VERSION_HISTORY.md                  # Registro cronológico inverso de versiones (v0.1.0 – v0.3.0)
└── mas_mobilidad/
    ├── pubspec.yaml                    # Dependencias Flutter/Dart (SDK ^3.13.5)
    ├── android/                        # Configuración Android (minSdk >= 24, permisos GNSS y Nearby)
    ├── lib/
    │   ├── main.dart                   # Punto de entrada (MasMobilidadApp)
    │   ├── app/                        # Interfaz 100% iconográfica (cero widgets Text)
    │   │   ├── app_controller.dart     # Coordinación de estado, perfiles, paletas y estilo del mapa
    │   │   ├── app_theme.dart          # Tema Material 3 de alto contraste desde AccessibilityPalette
    │   │   ├── icon_map_screen.dart    # Pantalla principal MapLibre + HUD iconográfico
    │   │   ├── map_overlay_geojson.dart# Capas GeoJSON para barreras y alertas de ruta
    │   │   └── widgets/
    │   │       └── pictogram_badge.dart# Mapeo de códigos ICON_* a íconos y formas geométricas
    │   ├── backend/                    # 9 módulos en Dart puro (sin imports de Flutter UI)
    │   │   ├── mas_mobilidad_backend.dart  # Fachada principal (MasMobilidadBackend)
    │   │   ├── core/                   # Configuración (GEMINI_API_KEY, 15 KB), perfiles, categorías, paletas
    │   │   ├── pictograms/             # Catálogo cerrado de pictogramas universales ICON_*
    │   │   ├── models/                 # GeoCoordinate, contrato JSON, PayloadValidator (< 15 KB), reportes
    │   │   ├── storage/                # LocalDatabaseRepository, InMemory, JsonFile y SqliteSchema DDL
    │   │   ├── telemetry/              # GnssTraceRecorder y MovementAnomalyDetector (paradas/retornos)
    │   │   ├── media/                  # WebpEvidenceProcessor (validación RIFF/WEBP, FNV-1a, presupuesto)
    │   │   ├── routing/                # AccessibilityCategorizer y PmTilesCatalog
    │   │   ├── p2p/                    # NearbyTransport, LoopbackNearbyMesh y P2pSyncManager
    │   │   └── sync/                   # HttpTransport, GeminiFlashRestClient, MockGeminiAuditClient, AsyncSyncCoordinator
    │   └── platform/
    │       ├── offline/                # Adaptadores Android offline que implementan contratos de backend/
    │       │   ├── android_offline_backend_factory.dart
    │       │   ├── storage/            # offline_paths.dart, sqlite_local_store.dart (sqflite)
    │       │   ├── telemetry/          # geolocator_gnss_adapter.dart (geolocator)
    │       │   ├── media/              # flutter_webp_encoder.dart (flutter_image_compress)
    │       │   └── p2p/                # android_nearby_transport.dart (nearby_connections, P2P_CLUSTER)
    │       └── map/                    # MapLibre Native + PMTiles (online/offline)
    │           ├── pmtiles_online_resolver.dart  # Precedencia local offline + descubrimiento Protomaps
    │           └── pmtiles_style_builder.dart    # Estilo MapLibre v8 JSON con tokens de AccessibilityPalette
    └── test/                           # Pruebas unitarias y de widgets (backend, offline, map, widget_test)
```

Para consultar el detalle de hitos, decisiones técnicas y resultados de verificación por versión (`v0.1.0`, `v0.2.0`, `v0.3.0`), revisa [`VERSION_HISTORY.md`](VERSION_HISTORY.md).

### Integración con Gemini 2.5 Flash y contrato JSON (`< 15 KB`)

Durante la sincronización asíncrona (cuando el dispositivo recupera conexión), el cliente envía al flujo de auditoría con `Gemini 2.5 Flash`:

1. **Trazas GNSS y telemetría:** coordenadas, velocidad, detenciones bruscas o retornos inesperados.
2. **Evidencia fotográfica:** imágenes comprimidas en formato `WebP`.
3. **Reportes y validaciones iconográficas:** pictogramas registrados y confirmaciones comunitarias.
4. **Perfil de movilidad:** ponderación de pendientes, escalones y ancho libre mínimo.

Como salida estructurada, se valida y persiste un paquete JSON estricto menor a `15 KB` (`15360` bytes UTF-8), listo para almacenarse en `SQLite` y propagarse por P2P sin internet:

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

---

## 6. Cómo compilar, probar y ejecutar localmente

### Requisitos previos

- **Flutter** y **Dart SDK** (`^3.13.5`, según `mas_mobilidad/pubspec.yaml`).
- **Android SDK / NDK** con nivel de API mínimo **24** (`Android 7.0+`, configurado en `mas_mobilidad/android/app/build.gradle.kts` para soporte de `pmtiles://` en `MapLibre Native`).
- Dispositivo Android físico con depuración USB habilitada o emulador Android configurado.

### Instalación de dependencias, análisis y pruebas

```bash
cd mas_mobilidad
flutter pub get
flutter analyze
flutter test
```

> Nota: Las pruebas de plataforma offline verifican la persistencia real en `SQLite` mediante `sqflite_common_ffi`, y los adaptadores de hardware utilizan interfaces desacopladas (`GeolocatorGateway`, `NearbyConnectionsGateway`, `WebpCompressDelegate`).

### Ejecución local y variable opcional `GEMINI_API_KEY`

- **Modo offline / desarrollo sin API key (fallback determinista):** si `GEMINI_API_KEY` no está definida, `GeminiClientFactory` selecciona automáticamente `MockGeminiAuditClient` para que la aplicación y las pruebas funcionen sin credenciales externas.

  ```bash
  cd mas_mobilidad
  flutter run
  ```

- **Modo con auditoría real en `Gemini 2.5 Flash`:** `BackendConfig.fromEnvironment` resuelve `GEMINI_API_KEY` desde `--dart-define` o desde variables de entorno del sistema.

  ```bash
  cd mas_mobilidad
  flutter run --dart-define=GEMINI_API_KEY=TU_API_KEY
  ```

- **Compilar APK de depuración:**

  ```bash
  cd mas_mobilidad
  flutter build apk --debug
  ```

  *(Nota sobre Gradle: `android/settings.gradle.kts` y `android/build.gradle.kts` incluyen el repositorio espejo `https://maven.aliyun.com/repository/google` antes de `google()` para mitigar posibles timeouts hacia `dl.google.com`).*
