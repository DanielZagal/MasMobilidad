# +Movilidad Backend (`lib/backend/`)

Pure-Dart, UI-independent, offline-first backend modules for **+Movilidad**.

## Module Verification Map

| # | Module | Directory | Responsibility | Unit Tests |
| --- | --- | --- | --- | --- |
| 1 | **Core** | `core/` | Config (`GEMINI_API_KEY`, `< 15 KB` cap), typed exceptions, 4 `MobilityProfile` thresholds, `RouteCategory` A/B/C, Section 5 colorblind palettes | `test/backend/core_and_pictograms_test.dart` |
| 2 | **Pictograms** | `pictograms/` | Closed registry of universal `ICON_*` codes (`PictogramCatalog`) with zero verbose text | `test/backend/core_and_pictograms_test.dart` |
| 3 | **Models** | `models/` | `GeoCoordinate`, Section 6 `RouteAccessibilityPayload` (`ruta_id`, `alertas_tramo`, etc.), `PayloadValidator` (`< 15360` UTF-8 bytes), `PayloadCompactor`, `GnssTrace`, `BarrierReport` | `test/backend/models_and_payload_validator_test.dart` |
| 4 | **Storage** | `storage/` | Abstract `LocalDatabaseRepository`, `InMemoryLocalStore`, atomic `JsonFileLocalStore`, canonical `SqliteSchema` DDL | `test/backend/storage_test.dart` |
| 5 | **Telemetry** | `telemetry/` | `GnssTraceRecorder` (accuracy & jitter filter) + `MovementAnomalyDetector` (sudden stops & unexpected U-turns) | `test/backend/telemetry_and_media_test.dart` |
| 6 | **Media** | `media/` | `WebpEvidenceProcessor` (`RIFF`/`WEBP` header check, FNV-1a checksum, byte cap, pluggable `WebpEncoder`) | `test/backend/telemetry_and_media_test.dart` |
| 7 | **Routing** | `routing/` | `AccessibilityCategorizer` (profile-weighted Category A/B/C) + `PmTilesCatalog` (offline bounding-box & local file checks) | `test/backend/routing_categorizer_test.dart` |
| 8 | **P2P** | `p2p/` | `NearbyTransport` interface, `LoopbackNearbyMesh` simulator, `P2pSyncManager` (`< 15 KB` validation, deduplication, deterministic merge) | `test/backend/p2p_sync_test.dart` |
| 9 | **Sync** | `sync/` | `HttpTransport`, `GeminiFlashRestClient` (`gemini-2.5-flash` multimodal `WebP` + JSON), `MockGeminiAuditClient` fallback, `AsyncSyncCoordinator` | `test/backend/gemini_and_async_sync_test.dart` |
| * | **Facade** | `mas_mobilidad_backend.dart` | `MasMobilidadBackend.create(...)` & `.inMemory(...)` wiring all 9 modules | All backend tests |

## Key Invariants

- **Zero Flutter UI imports** inside `lib/backend/` — pure Dart SDK only (`dart:async`, `dart:convert`, `dart:io`, `dart:math`, `dart:typed_data`).
- **Strict `< 15 KB` wire limit**: Every exchange payload is checked in UTF-8 bytes (`utf8ByteSize < 15360`).
- **Automatic Gemini fallback**: If `GEMINI_API_KEY` is unset (via `--dart-define` or environment variable), `GeminiClientFactory.create` seamlessly selects `MockGeminiAuditClient`.

## Local Verification Commands

```powershell
cd mas_mobilidad
flutter analyze
flutter test
```
