# +Movilidad — Version History

Reverse-chronological changelog of all verified project iterations (newest version at the top).

---

## `v0.4.0` — Complete Bootleg Icon-Driven Functional Interface & Spanish README

- **Timestamp**: `2026-11-26T16:41:30-06:00`

### Summary
Completed the end-to-end "bootleg" 100% icon-driven user interface exposing every +Movilidad offline and sync capability on top of `MasMobilidadBackend` and MapLibre, added MapLibre GeoJSON barrier overlays, expanded `AppController` and widget/controller test coverage, and authored the Spanish GitHub `README.md` detailing the full project scope and vision.

### Modules & Files Added or Modified

Documentation added:
- `README.md` (in Spanish) in both workspace root (`+Mobilidad/README.md`) and `GitHub/MasMobilidad/README.md` documenting scope (`In-Scope`/`Out-of-Scope`), mobility profiles, colorblind palettes, modular architecture, `< 15 KB` JSON contract, and build instructions.

App UI, Overlays & Controller files added / modified:
- `mas_mobilidad/lib/app/map_overlay_geojson.dart` (`MapOverlayGeoJsonBuilder` generating palette-colored GeoJSON barrier `FeatureCollection` overlays).
- `mas_mobilidad/lib/app/app_controller.dart`: updated with active route state, offline barrier reporting + optional WebP evidence attachment, `+1` community confirmations, GNSS trace recording toggle + indoor anomaly simulation (`recordSimulatedAnomalyTrace`), Nearby P2P toggle + `< 15 KB` broadcast, and async Gemini/Mock sync (`runAsyncSync`).
- `mas_mobilidad/lib/app/widgets/pictogram_badge.dart` (`PictogramIconMapper`, `PictogramBadge` with Category A/B/C shape cues).
- `mas_mobilidad/lib/app/widgets/route_status_banner.dart` (`RouteStatusBanner`, `RouteAlertsSheet` with `+1` confirmation buttons).
- `mas_mobilidad/lib/app/widgets/barrier_report_sheet.dart` (`BarrierReportSheet` with 7 barrier pictograms, 3 severities, clearance/slope/step numeric steppers, and WebP toggle).
- `mas_mobilidad/lib/app/widgets/bootleg_control_dock.dart` (`BootlegControlDock`, `DiagnosticsSheet` with offline/P2P/Gemini counters, indoor anomaly simulator, and P2P broadcast trigger).
- `mas_mobilidad/lib/app/icon_map_screen.dart`: updated to mount the status banner, control dock, and MapLibre GeoJSON barrier circle layer.

Tests added / updated:
- `mas_mobilidad/test/app/app_controller_features_test.dart`
- `mas_mobilidad/test/widget_test.dart` (expanded)

### Key Architectural & Technical Decisions
- Exposed every offline and sync capability through modular 100% icon-driven widgets (`lib/app/widgets/`) and `MapOverlayGeoJsonBuilder` wired into `AppController` and `MasMobilidadBackend`.
- Reinforced colorblind accessibility with Category A/B/C shape cues in `PictogramBadge` alongside palette-colored MapLibre GeoJSON barrier circle layers.
- Included bootleg indoor verification helpers (`recordSimulatedAnomalyTrace` and optional WebP evidence attachment toggle) ahead of live camera and `.pmtiles` region download integration.

### Verification Results
- `dart.exe analyze` across `mas_mobilidad`: `No issues found!`.
- Runtime `flutter test` execution could not run from the non-elevated agent shell due to Windows permissions on `C:\Program Files\flutter\bin\cache\engine.stamp` and should be executed from the user's Admin terminal (`flutter test --no-test-assets -j 1`).

### Open Next Steps
- Finish installing Android NDK `28.2.13676358`, run `flutter test --no-test-assets -j 1` and `flutter run` in `GitHub\MasMobilidad\mas_mobilidad` to verify the complete bootleg interface on the Samsung `SM N975F`.
- Replace the bootleg sample WebP/simulated anomaly helpers with live camera capture (`image_picker` / `camera`) and an offline `.pmtiles` region download manager in `v0.5.0`.

---

## `v0.3.0` — First-Run MapLibre + Online PMTiles Map & 100% Icon-Driven App Shell

- **Timestamp**: `2026-11-26T15:42:00-06:00`

### Summary
Added `maplibre_gl` native vector map rendering fetching Protomaps `.pmtiles` online on first run (with local `.pmtiles` offline precedence), wired `main.dart` to `AndroidOfflineBackendFactory` through a thin `AppController`, built a 100% icon-driven high-contrast map UI (`IconMapScreen`) with zero verbose text, and added a Google Maven mirror fallback in Gradle to resolve `dl.google.com` network timeouts.

### Modules & Files Added or Modified

Dependencies & Android config modified:
- `mas_mobilidad/pubspec.yaml`: added `maplibre_gl: ^0.28.1`.
- `mas_mobilidad/android/app/src/main/AndroidManifest.xml`: added `INTERNET` and `ACCESS_NETWORK_STATE`.
- `mas_mobilidad/android/app/build.gradle.kts`: set `minSdk = maxOf(flutter.minSdkVersion, 24)`.
- `mas_mobilidad/android/settings.gradle.kts` and `mas_mobilidad/android/build.gradle.kts`: added `https://maven.aliyun.com/repository/google` ahead of `google()` (and in `gradle.beforeProject`) to bypass `dl.google.com:443` timeouts.

Map platform & App shell files added / modified:
- `mas_mobilidad/lib/platform/map/pmtiles_online_resolver.dart` (`PmTilesSourceResolver`, `ResolvedPmTilesSource`, `PmTilesSourceMode`).
- `mas_mobilidad/lib/platform/map/pmtiles_style_builder.dart` (`PmTilesStyleBuilder` generating MapLibre v8 JSON using `AccessibilityPalette` tokens with zero external glyph fetches).
- `mas_mobilidad/lib/platform/map/map_platform.dart`, `mas_mobilidad/lib/platform/map/README.md`.
- `mas_mobilidad/lib/app/app_theme.dart` (`MasMobilidadTheme`).
- `mas_mobilidad/lib/app/app_controller.dart` (`AppController`).
- `mas_mobilidad/lib/app/icon_map_screen.dart` (`IconMapScreen`, zero `Text` widgets).
- `mas_mobilidad/lib/main.dart` (`MasMobilidadApp` bootstrap).

Tests added / updated:
- `mas_mobilidad/test/platform/map/pmtiles_style_test.dart` (6 tests covering local offline precedence, `builds.json` parsing, fallback, and colorblind palettes).
- `mas_mobilidad/test/widget_test.dart` (replaced counter test with `MasMobilidadApp` & `IconMapScreen` icon-only HUD, profile cycling, and palette cycling widget test).

### Key Architectural & Technical Decisions
- Gave local offline `.pmtiles` files precedence in `PmTilesSourceResolver` while resolving online Protomaps `.pmtiles` builds on first run.
- Generated MapLibre v8 style JSON directly from `AccessibilityPalette` colorblind tokens in `PmTilesStyleBuilder` with zero external glyph fetches.
- Implemented a 100% icon-driven high-contrast UI (`IconMapScreen` with zero `Text` widgets) connected to `AndroidOfflineBackendFactory` through a thin `AppController`.
- Configured `https://maven.aliyun.com/repository/google` ahead of `google()` in `settings.gradle.kts` and `build.gradle.kts` (`gradle.beforeProject`) to bypass `dl.google.com:443` timeouts.

### Verification Results
- `flutter analyze`: `No issues found! (ran in 2.6s)`.
- `flutter test --no-test-assets --no-pub -j 1 -r expanded`: `+41: All tests passed!` (25 backend + 9 offline platform + 6 map platform + 1 widget test).
- `flutter build apk --debug`: initial run timed out on `dl.google.com:443` before mirror fix; subsequent verification from the non-elevated agent shell was blocked by Windows permissions under `C:\Program Files\flutter` (`engine.stamp` / `flutter_tools/gradle/.gradle`), so on-device `flutter run` / `flutter build apk --debug` should be run by the user in their terminal.

### Open Next Steps
- Run `flutter run` on a connected Android device over USB debugging to inspect the live MapLibre + PMTiles map and GPS blue dot.
- Add map overlays (Category A/B/C route polylines and barrier pictogram markers), barrier capture flow (photo + icon picker), and offline `.pmtiles` region download trigger.

---

## `v0.2.0` — Android Offline Platform Adapters (`lib/platform/offline/`)

- **Timestamp**: `2026-11-26T15:05:20-06:00`

### Summary
Implemented the offline Android/Flutter hardware and persistence adapters bridging native plugins into the pure-Dart `lib/backend/` interfaces, configured offline Android manifest permissions, verified SQLite persistence with real SQLite via `sqflite_common_ffi`, and kept `lib/backend/` 100% pure Dart.

### Modules & Files Added or Modified

Dependencies added (`mas_mobilidad/pubspec.yaml`):
- `sqflite: ^2.4.6`, `path_provider: ^2.1.6`, `path: ^1.9.1`, `geolocator: ^14.1.2`, `nearby_connections: ^4.3.0`, `flutter_image_compress: ^2.5.1`
- `dev_dependencies`: `sqflite_common_ffi: ^2.4.7`

Backend & Android config modified:
- `mas_mobilidad/lib/backend/storage/sqlite_schema.dart`: added `photo_evidence_json TEXT` to `barrier_reports` for lossless `PhotoEvidence` round-trips.
- `mas_mobilidad/lib/backend/mas_mobilidad_backend.dart`: added optional `LocalDatabaseRepository? repository` override to `MasMobilidadBackend.create` while keeping `lib/backend/` pure Dart.
- `mas_mobilidad/android/app/src/main/AndroidManifest.xml`: added offline GNSS (`ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`) and Nearby Connections P2P permissions (`BLUETOOTH`/`BLUETOOTH_ADMIN` `maxSdkVersion="30"`, `BLUETOOTH_ADVERTISE`, `BLUETOOTH_CONNECT`, `BLUETOOTH_SCAN`, `ACCESS_WIFI_STATE`, `CHANGE_WIFI_STATE`, `NEARBY_WIFI_DEVICES`).

Offline platform adapters added (under `mas_mobilidad/lib/platform/offline/`):
- `storage/offline_paths.dart` (`OfflinePaths`, `OfflinePathsResolver`)
- `storage/sqlite_local_store.dart` (`SqliteLocalStore`)
- `telemetry/geolocator_gnss_adapter.dart` (`GeolocatorGnssAdapter`, `GeolocatorGateway`, `PluginGeolocatorGateway`, `GnssReadinessStatus`)
- `media/flutter_webp_encoder.dart` (`FlutterWebpEncoder`, `WebpCompressDelegate`)
- `p2p/android_nearby_transport.dart` (`AndroidNearbyTransport`, `NearbyConnectionsGateway`, `PluginNearbyConnectionsGateway`)
- `android_offline_backend_factory.dart` (`AndroidOfflineBackendFactory`, `AndroidOfflineBackendBundle`), `offline_platform.dart`, `lib/platform/offline/README.md`

Tests added (under `mas_mobilidad/test/platform/offline/`):
- `sqlite_local_store_test.dart` (real SQLite persistence via `sqflite_common_ffi` + `OfflinePathsResolver`)
- `geolocator_gnss_adapter_test.dart`
- `flutter_webp_encoder_test.dart`
- `android_nearby_transport_test.dart` (including `AndroidOfflineBackendFactory` end-to-end with SQLite FFI)

### Key Architectural & Technical Decisions
- Kept `lib/backend/` 100% pure Dart by isolating all Flutter/Android plugin dependencies inside `lib/platform/offline/` and exposing an optional `LocalDatabaseRepository? repository` injection parameter on `MasMobilidadBackend.create`.
- Extended `barrier_reports` DDL with `photo_evidence_json TEXT` so `SqliteLocalStore` performs lossless `PhotoEvidence` serialization round-trips.
- Wrapped native plugins (`GeolocatorGateway`, `NearbyConnectionsGateway`, `WebpCompressDelegate`, `OfflinePathsResolver`) behind testable gateway/delegate seams so adapter contracts are verified without physical device hardware, while testing `SqliteLocalStore` against real SQLite via `sqflite_common_ffi`.

### Verification Results
- `flutter analyze` -> `No issues found! (ran in 2.2s)`
- `flutter test` -> `+35: All tests passed!` (25 backend unit tests + 9 offline platform adapter unit tests + 1 existing `widget_test.dart`).

### Open Next Steps
- Wire `main.dart` bootstrap and app state controller (`AndroidOfflineBackendFactory.initialize(...)`, active `MobilityProfile`, `ColorVisionMode`).
- Integrate offline `MapLibre Native` + `PMTiles` vector map rendering and build the 100% icon-driven UI screens.

---

## `v0.1.0` — Modular Offline-First Client Backend (Pure Dart)

- **Timestamp**: `2026-11-26T14:52:00-06:00`

### Summary
Built the complete UI-independent, offline-first Dart backend inside `mas_mobilidad/lib/backend/` divided into 9 human-verifiable modules plus a composition facade, thoroughly documented and verified with 26 passing tests and 0 analyzer issues.

### Modules & Files Added

Under `mas_mobilidad/lib/backend/`:
1. **`core/`**
   - `app_config.dart` (`BackendConfig` with `GEMINI_API_KEY` env/define lookup, `15360` byte cap, typed exceptions)
   - `mobility_profile.dart` (4 profiles + thresholds)
   - `route_category.dart` (A/B/C)
   - `accessibility_palette.dart` (Section 5 Protanopia/Deuteranopia, Tritanopia, Achromatopsia, Universal Default palettes + shape cues)
   - `core.dart`
2. **`pictograms/`**
   - `pictogram_catalog.dart` (closed universal `ICON_*` registry, zero prose text)
   - `pictograms.dart`
3. **`models/`**
   - `geo_coordinate.dart` (compact `[lat, lng]`, Haversine distance & bearing)
   - `route_accessibility_payload.dart` (exact Section 6 JSON contract keys)
   - `payload_validator.dart` (`PayloadValidator` `< 15 KB` UTF-8 enforcement, `PayloadCompactor`)
   - `telemetry_models.dart`
   - `barrier_report.dart`
   - `models.dart`
4. **`storage/`**
   - `local_store.dart` (`LocalDatabaseRepository` interface)
   - `in_memory_local_store.dart`
   - `json_file_local_store.dart` (atomic write-and-rename)
   - `sqlite_schema.dart` (canonical SQLite/Room DDL `schemaVersion = 1`)
   - `storage.dart`
5. **`telemetry/`**
   - `movement_anomaly_detector.dart` (sudden stops >= 8s & unexpected U-turns >= 150°)
   - `gnss_trace_recorder.dart` (accuracy & jitter filtering)
   - `telemetry.dart`
6. **`media/`**
   - `webp_evidence_processor.dart` (`RIFF`/`WEBP` header check, 64-bit FNV-1a checksum, byte budget, pluggable `WebpEncoder`)
   - `media.dart`
7. **`routing/`**
   - `accessibility_categorizer.dart` (profile-weighted Category A/B/C)
   - `pmtiles_catalog.dart` (offline bounding-box & local file registry)
   - `routing.dart`
8. **`p2p/`**
   - `p2p_transport.dart` (`NearbyTransport` interface + `LoopbackNearbyMesh`)
   - `p2p_sync_manager.dart` (`< 15 KB` P2P validation, deduplication, severity-escalation merge)
   - `p2p.dart`
9. **`sync/`**
   - `http_transport.dart` (`DartIoHttpTransport`)
   - `gemini_client.dart` (`GeminiFlashRestClient` targeting `gemini-2.5-flash` with multimodal `image/webp` `inline_data`, `MockGeminiAuditClient` automatic fallback when `GEMINI_API_KEY` is unset, `GeminiClientFactory`)
   - `async_sync_coordinator.dart` (`AsyncSyncCoordinator`)
   - `sync.dart`
- **Facade & Docs**: `mas_mobilidad_backend.dart`, `backend.dart`, `lib/backend/README.md`

Under `mas_mobilidad/test/backend/`:
- `core_and_pictograms_test.dart`
- `models_and_payload_validator_test.dart`
- `storage_test.dart`
- `telemetry_and_media_test.dart`
- `routing_categorizer_test.dart`
- `p2p_sync_test.dart`
- `gemini_and_async_sync_test.dart`

### Key Architectural & Technical Decisions
- Zero Flutter UI imports in `lib/backend/` (pure Dart SDK only, zero extra pub dependencies).
- Pluggable `LocalDatabaseRepository` (in-memory + atomic JSON disk store + SQLite DDL schema ready for `sqflite`/Room).
- Real `gemini-2.5-flash` REST client with automatic `MockGeminiAuditClient` fallback when `GEMINI_API_KEY` is unset.

### Verification Results
- `flutter analyze` -> `No issues found! (ran in 3.8s)`
- `flutter test` -> `+26: All tests passed!` (25 backend unit tests across 7 files + 1 existing `widget_test.dart`).

### Open Next Steps
- Wire platform-specific Android adapters when ready (`sqflite`/Room, native `Nearby Connections`, `MapLibre Native + PMTiles`, camera/WebP encoder).
- Build the 100% icon-driven Flutter UI layer on top of `MasMobilidadBackend`.
