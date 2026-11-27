# +Movilidad — Version History

Reverse-chronological changelog of all verified project iterations (newest version at the top).

---

## `v0.7.0` — Tappable Map Photo Popups, Simulated AI Demo Mode, Pin Haptics & UI/UX Polish

- **Timestamp**: `2026-11-26T18:54:11-06:00`

### Summary
Added a full-screen interactive photo popup (`BarrierDetailDialog`) with oversized close/confirm buttons when tapping barrier points on the map or inside `RouteAlertsSheet`, added an on-device `SimulatedGeminiAuditClient` (`GEMINI_SIMULATE=true`) to demo AI photo verification & sync cleanly without API quota, added Android haptic vibrations (`VIBRATE` + `HapticFeedback`) for placing/confirming pins and HUD interactions, polished UI/UX spacing/shadows/drag handles across all sheets, and bumped the visible HUD version to `v0.7.0`.

### Modules & Files Added or Modified
- `mas_mobilidad/lib/app/widgets/barrier_detail_dialog.dart`: full-screen pinch-to-zoom photo & metrics popup with oversized `64dp` / `68dp` close and `+1` buttons.
- `mas_mobilidad/lib/app/widgets/sheet_drag_handle.dart`: shared bottom-sheet drag handle.
- `mas_mobilidad/lib/app/map_overlay_geojson.dart`: exported `id`, `report_id`, and `has_photo` in GeoJSON barrier point features.
- `mas_mobilidad/lib/app/icon_map_screen.dart`: wired `onFeatureTapped` to open `BarrierDetailDialog`, enlarged circle tap layers (`18.0` halo / `12.0` core), added `HapticFeedback.heavyImpact()` on pin placement & selection/medium haptics on interactions, and refined `_HighContrastSurface` borders/shadows.
- `mas_mobilidad/lib/app/widgets/route_status_banner.dart`, `mas_mobilidad/lib/app/widgets/barrier_report_sheet.dart`, `mas_mobilidad/lib/app/widgets/bootleg_control_dock.dart`: added `SheetDragHandle`, active toggle pill fills, haptic feedback, larger close touch targets, and tappable report tiles opening `BarrierDetailDialog`.
- `mas_mobilidad/android/app/src/main/AndroidManifest.xml`: added `<uses-permission android:name="android.permission.VIBRATE" />`.
- `mas_mobilidad/lib/backend/core/app_config.dart`, `mas_mobilidad/lib/backend/sync/gemini_client.dart`, `mas_mobilidad/lib/platform/offline/android_offline_backend_factory.dart`: added `simulateGemini` (`GEMINI_SIMULATE`) + `SimulatedGeminiAuditClient` (no HTTP/quota calls).
- `mas_mobilidad/dart_defines.example.json` & gitignored `mas_mobilidad/dart_defines.local.json`: enabled `GEMINI_SIMULATE=true` for zero-quota demoing.
- `mas_mobilidad/lib/app/app_version.dart` & `mas_mobilidad/pubspec.yaml`: bumped to `v0.7.0` / `0.7.0+1`.
- `mas_mobilidad/test/backend/gemini_and_async_sync_test.dart`, `mas_mobilidad/test/app/app_controller_features_test.dart`, `mas_mobilidad/test/widget_test.dart`: covered simulated AI client, GeoJSON IDs, and `BarrierDetailDialog`.

### Key Architectural & Technical Decisions
- Added `BarrierDetailDialog` with pinch-to-zoom photo inspection and oversized `64dp` / `68dp` touch targets, opened via MapLibre `onFeatureTapped` (using `id`, `report_id`, `has_photo` GeoJSON properties and enlarged `18.0` halo / `12.0` core tap layers) and tappable tiles in `RouteAlertsSheet`.
- Introduced `SimulatedGeminiAuditClient` gated by `simulateGemini` (`GEMINI_SIMULATE=true`) to demonstrate AI photo verification and sync cleanly on device without HTTP calls or API quota usage.
- Added Android `VIBRATE` permission and `HapticFeedback` cues (`heavyImpact` on pin placement, selection/medium haptics on HUD and sheet interactions) alongside shared `SheetDragHandle` and refined `_HighContrastSurface` borders/shadows.

### Verification Results
- `dart.exe analyze` verification running and mirrored to `GitHub\MasMobilidad`.

### Open Next Steps
- Confirm `dart.exe analyze` / `flutter test` in Admin PowerShell and test `v0.7.0` (tappable map photo popups, simulated AI demo mode, pin haptics, and updated HUD version badge) on device.

---

## `v0.6.1` — Top-Left HUD Version Badge

- **Timestamp**: `2026-11-26T18:18:06-06:00`

### Summary
Added a compact high-contrast semantic version badge (`v0.6.1`) inside the top-left HUD pill so the active build version is immediately visible on device without overlapping `RouteStatusBanner`.

### Modules & Files Added or Modified
- `mas_mobilidad/lib/app/app_version.dart`: added `AppVersion.label` (`'v0.6.1'`) as a single source of truth.
- `mas_mobilidad/pubspec.yaml`: updated `version` to `0.6.1+1`.
- `mas_mobilidad/lib/app/icon_map_screen.dart`: rendered `app_version_badge` (`AppVersion.label`) with a vertical divider inside `_buildTopLeftHud`.
- `mas_mobilidad/test/widget_test.dart`: verified `app_version_badge` and `AppVersion.label` render on boot.

### Key Architectural & Technical Decisions
- Centralized the runtime version label in `AppVersion.label` (`'v0.6.1'`) aligned with `pubspec.yaml` (`0.6.1+1`).
- Placed `app_version_badge` inside `_buildTopLeftHud` with a vertical divider so the build version remains clearly visible without colliding with `RouteStatusBanner`.

### Verification Results
- `dart.exe analyze` reported `No issues found!`; mirrored to `GitHub\MasMobilidad`.

### Open Next Steps
- Run `flutter test` in Admin PowerShell and verify the `v0.6.1` HUD badge and live photo verification flow on device.

---

## `v0.6.0` — Live Multimodal Barrier Photo Verification

- **Timestamp**: `2026-11-26T18:05:45-06:00`

### Summary
Added live visual barrier verification right after taking or picking a photo in `BarrierReportSheet`—Gemini evaluates the compressed WebP photo against the user's selected barrier pictogram (e.g., checking whether a photo of stairs matches `ICON_ESCALON_ALTO`), displays an icon-driven match/mismatch badge with confidence `%`, and offers a one-tap swap button if Gemini detects a different barrier type.

### Modules & Files Added or Modified
- `mas_mobilidad/lib/backend/sync/gemini_client.dart`: added `PhotoVerificationResult` and `verifyBarrierPhoto(...)` to `GeminiAuditClient`, `GeminiFlashRestClient` (strict `responseSchema` + `x-goog-api-key` + `404`/`503` fallback), and `MockGeminiAuditClient` (offline deterministic fallback).
- `mas_mobilidad/lib/app/app_controller.dart`: added `AppController.verifyBarrierPhoto(...)` compressing raw photo bytes to WebP and invoking `geminiClient.verifyBarrierPhoto(...)` without blocking offline reporting on network failure.
- `mas_mobilidad/lib/app/widgets/barrier_report_sheet.dart`: auto-verifies captured/picked photos (and re-verifies when switching barrier type), renders high-contrast `_PhotoVerificationBanner` (`Icons.auto_awesome`, `Icons.verified` / `Icons.cancel`, detected barrier icon, confidence `%`, and one-tap `apply_suggested_barrier_button` swap chip).
- `mas_mobilidad/test/backend/gemini_and_async_sync_test.dart`: added unit tests for live & mock `verifyBarrierPhoto`.

### Key Architectural & Technical Decisions
- Added `verifyBarrierPhoto(...)` and `PhotoVerificationResult` across `GeminiAuditClient`, `GeminiFlashRestClient` (strict `responseSchema`, `x-goog-api-key` header auth, `404`/`503` model fallback), and `MockGeminiAuditClient` (deterministic offline fallback).
- Made `AppController.verifyBarrierPhoto(...)` non-blocking on network errors so offline barrier reporting always succeeds even when verification cannot reach Gemini.
- Built `_PhotoVerificationBanner` as a 100% icon-driven high-contrast indicator showing match/mismatch state, detected barrier pictogram, confidence `%`, and a one-tap `apply_suggested_barrier_button` swap chip.

### Verification Results
- `dart.exe analyze` passed with zero issues; mirrored to `GitHub\MasMobilidad`.

### Open Next Steps
- Run `flutter test` in Admin PowerShell and test live photo verification on device with `--dart-define-from-file=dart_defines.local.json`.

---

## `v0.5.2` — Strict Gemini `responseSchema` Enforcement & 45s Multimodal Sync Timeout

- **Timestamp**: `2026-11-26T18:01:05-06:00`

### Summary
Fixed live cloud sync failing contract validation when `gemini-3.5-flash` returned a pictogram code (`ICON_AMARILLO_SILLA_RUEDAS`) in `categoria_accesibilidad` instead of `CATEGORIA_A_OPTIMA` / `CATEGORIA_B_PRECAUCION` / `CATEGORIA_C_BLOQUEADA`, and increased default HTTP request timeout from 20s to 45s for multimodal WebP uploads.

### Modules & Files Added or Modified
- `mas_mobilidad/lib/backend/sync/gemini_client.dart`: added strict `responseSchema` (with `enum` constraints for `categoria_accesibilidad` and `perfil_motriz`), added `categorias_validas` to prompt context, and clarified `_systemPrompt`.
- `mas_mobilidad/lib/backend/core/app_config.dart`: bumped default `requestTimeout` from `20s` to `45s`.

### Key Architectural & Technical Decisions
- Enforced valid Section 6 enum outputs at generation time via Gemini `responseSchema` constraints on `categoria_accesibilidad` and `perfil_motriz`, reinforced by `categorias_validas` prompt context and a clarified `_systemPrompt`.
- Increased default `requestTimeout` from `20s` to `45s` so multimodal WebP uploads complete reliably over mobile connections.

### Verification Results
- `dart.exe analyze` reported `No issues found!`, mirrored to `GitHub\MasMobilidad`.

### Open Next Steps
- Verify live multimodal cloud sync on device using `--dart-define-from-file=dart_defines.local.json` and run `flutter test` in Admin PowerShell.

---

## `v0.5.1` — Live Gemini 3.5 Flash REST Integration, Header Auth (`x-goog-api-key`), Fallback & Gitignored Local Dart-Defines

- **Timestamp**: `2026-11-26T17:41:23-06:00`

### Summary
Upgraded the live Gemini REST integration to use `x-goog-api-key` header authentication (supporting `AQ.` keys without leaking keys in query URLs), switched default model from deprecated `gemini-2.5-flash` (HTTP 404 for new keys) to `gemini-3.5-flash` with automatic `gemini-flash-lite-latest` fallback on HTTP 404/503, filtered out `thought: true` response parts, and wired a gitignored `dart_defines.local.json` workflow plus safe `dart_defines.example.json` template.

### Modules & Files Added or Modified
- `mas_mobilidad/.gitignore`: added `dart_defines.local.json`, `*.local.json`, `.env`, `.env.*`.
- Added `mas_mobilidad/dart_defines.example.json` (committed template) and gitignored `mas_mobilidad/dart_defines.local.json` (local only, never committed).
- `mas_mobilidad/lib/backend/core/app_config.dart`: updated default `geminiModel` to `gemini-3.5-flash` and resolved `GEMINI_MODEL` / `GEMINI_BASE_URL` in `BackendConfig.fromEnvironment()`.
- `mas_mobilidad/lib/backend/sync/gemini_client.dart`: switched to `x-goog-api-key` header auth, added `fallbackModels` (`gemini-3.5-flash`, `gemini-flash-lite-latest`) on HTTP 404/503, and skipped `thought: true` candidate parts in `_extractModelText`.
- `mas_mobilidad/test/backend/core_and_pictograms_test.dart` & `mas_mobilidad/test/backend/gemini_and_async_sync_test.dart`: updated default model expectation and added header auth, `AQ.` key, HTTP 503/404 fallback, and `thought: true` filtering tests.

### Key Architectural & Technical Decisions
- Switched Gemini REST authentication from query parameters to the `x-goog-api-key` HTTP header, supporting `AQ.` keys without leaking credentials in request URLs.
- Switched default model from deprecated `gemini-2.5-flash` to `gemini-3.5-flash` with automatic fallback via `fallbackModels` (`gemini-3.5-flash`, `gemini-flash-lite-latest`) on HTTP 404/503, and filtered `thought: true` parts in `_extractModelText`.
- Standardized local secret injection via gitignored `dart_defines.local.json` alongside a committed `dart_defines.example.json` template.

### Verification Results
- Live endpoint check confirmed `gemini-2.5-flash` returns HTTP 404 while `gemini-3.5-flash` and `gemini-flash-lite-latest` return HTTP 200 on `generativelanguage.googleapis.com/v1beta` with `x-goog-api-key`.
- `dart.exe analyze` reported zero issues (with final confirmation / re-run in progress).
- `git check-ignore -v mas_mobilidad/dart_defines.local.json` confirmed local secret file is ignored by git and omitted from `git status --short`.

### Open Next Steps
- Complete final `dart.exe analyze` / `flutter test` verification in Admin PowerShell and test live `gemini-3.5-flash` multimodal barrier audits on device using `--dart-define-from-file=dart_defines.local.json`.

---

## `v0.5.0` — Draggable Map Pin Placement, Road Halo Markers & Live Android Camera/Gallery WebP Capture

- **Timestamp**: `2026-11-26T17:36:00-06:00`

### Summary
Fixed real-device barrier placement and camera photo capture on Android, added a two-layer high-contrast MapLibre GeoJSON halo marker so barriers stand out clearly on roads, audited `GEMINI_API_KEY` integration (confirming end-to-end REST wiring with `MockGeminiAuditClient` active until `--dart-define=GEMINI_API_KEY=...` is supplied at build/run time), and mirrored updates to `GitHub\MasMobilidad`.

### Modules & Files Added or Modified

Dependencies & Android/Backend config modified:
- `mas_mobilidad/pubspec.yaml`: added `image_picker: ^1.2.4` (resolved via `dart pub get`).
- `mas_mobilidad/android/app/src/main/AndroidManifest.xml`: added `<uses-permission android:name="android.permission.CAMERA" />` and optional `<uses-feature android:name="android.hardware.camera" android:required="false" />`.
- `mas_mobilidad/lib/backend/core/app_config.dart`: increased default `maxEvidenceImageBytes` from `256 * 1024` to `512 * 1024` (512 KB) to accommodate real Android street photos.

Platform, App & Map files added / modified:
- Added `mas_mobilidad/lib/platform/offline/media/device_photo_picker.dart` (`DevicePhotoPicker`, `ImagePickerDevicePhotoPicker`) and exported via `offline_platform.dart`.
- Updated `mas_mobilidad/lib/app/app_controller.dart`: added `photoPicker` injection, `lastPhotoError`, `updateLiveLocation`, `captureBarrierPhoto`, and automatic WebP quality retry (`75 -> 50`) on `PayloadTooLargeException`.
- Updated `mas_mobilidad/lib/app/map_overlay_geojson.dart`: added `barrierHaloLayerId`.
- Updated `mas_mobilidad/lib/app/widgets/barrier_report_sheet.dart`: added pinned coordinate badge, live camera (`Icons.photo_camera`) and gallery (`Icons.photo_library`) pickers, rounded thumbnail preview, and photo clear button (`Icons.delete_outline`).
- Updated `mas_mobilidad/lib/app/widgets/bootleg_control_dock.dart`: added `onRequestPinPlacement` callback on `open_report_sheet_button`.
- Updated `mas_mobilidad/lib/app/icon_map_screen.dart`: added draggable crosshair Pin Placement Mode (`pin_placement_marker`, `pin_confirm_bar`, long-press & tap-to-move, `trackCameraPosition: true`, `onUserLocationUpdated`) and two-layer MapLibre halo + severity circle rendering.

Tests updated:
- Updated `mas_mobilidad/test/app/app_controller_features_test.dart` and `mas_mobilidad/test/widget_test.dart` covering pin placement mode, camera/gallery capture, and pinned coordinates.

### Key Architectural & Technical Decisions
- Introduced `DevicePhotoPicker` (`ImagePickerDevicePhotoPicker` backed by `image_picker`) and automatic WebP quality retry (`75 -> 50`) on `PayloadTooLargeException`, raising `maxEvidenceImageBytes` to `512 * 1024` (512 KB) to reliably compress real Android street photos.
- Added two-layer MapLibre GeoJSON halo + severity circle rendering (`barrierHaloLayerId`) and draggable crosshair Pin Placement Mode (`pin_placement_marker`, `pin_confirm_bar`, long-press & tap-to-move, `trackCameraPosition: true`, `onUserLocationUpdated`) for precise on-road barrier placement.
- Audited `GEMINI_API_KEY` integration, confirming `GeminiFlashRestClient` is wired end-to-end when `--dart-define=GEMINI_API_KEY=...` is supplied, while safely falling back to `MockGeminiAuditClient` when unset.

### Verification Results
- `dart.exe analyze` across `mas_mobilidad`: `No issues found!`.
- `Gemini API Key Auditor` subagent confirmed: no `GEMINI_API_KEY` is currently bundled/set (`MockGeminiAuditClient` active by default), while `GeminiFlashRestClient` is fully wired end-to-end and activated via `flutter run --dart-define=GEMINI_API_KEY=...`.
- Runtime `flutter test` execution could not run from this non-elevated shell due to Windows ACLs on `C:\Program Files\flutter\bin\cache\engine.stamp` and should be run in Admin PowerShell.

### Open Next Steps
- Run `flutter test` in Admin PowerShell and test live Android camera/gallery WebP capture, draggable pin placement, and road halo markers on device (supplying `--dart-define=GEMINI_API_KEY=...` to exercise live Gemini Flash audits).
- Implement an offline `.pmtiles` region download manager in the next iteration.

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
