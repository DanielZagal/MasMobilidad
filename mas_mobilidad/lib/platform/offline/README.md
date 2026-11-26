# +Movilidad Offline Android Platform Adapters (`lib/platform/offline/`)

Bridges native Android/Flutter packages into the pure-Dart backend interfaces in `lib/backend/`.

## Adapter Map

| Submodule | File | Implements / Bridges | Package Used | Unit Test |
| --- | --- | --- | --- | --- |
| **Storage Paths** | `storage/offline_paths.dart` | Sandbox paths for SQLite, WebP, PMTiles | `path_provider`, `path` | `test/platform/offline/sqlite_local_store_test.dart` |
| **SQLite Store** | `storage/sqlite_local_store.dart` | `LocalDatabaseRepository` via `SqliteSchema` | `sqflite` (`sqflite_common_ffi` in tests) | `test/platform/offline/sqlite_local_store_test.dart` |
| **GNSS Telemetry** | `telemetry/geolocator_gnss_adapter.dart` | Streams device GPS fixes into `GnssTraceRecorder` | `geolocator` | `test/platform/offline/geolocator_gnss_adapter_test.dart` |
| **WebP Media** | `media/flutter_webp_encoder.dart` | `WebpEncoder` for `WebpEvidenceProcessor` | `flutter_image_compress` | `test/platform/offline/flutter_webp_encoder_test.dart` |
| **Nearby P2P** | `p2p/android_nearby_transport.dart` | `NearbyTransport` (`Strategy.P2P_CLUSTER`, `< 15 KB`) | `nearby_connections` | `test/platform/offline/android_nearby_transport_test.dart` |
| **Factory** | `android_offline_backend_factory.dart` | Assembles `MasMobilidadBackend` with all offline adapters | All above | `test/platform/offline/android_nearby_transport_test.dart` |

## Android Manifest Permissions Configured

Configured in `android/app/src/main/AndroidManifest.xml`:
- Offline GNSS: `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`
- Nearby Connections (Android <= 11): `BLUETOOTH`, `BLUETOOTH_ADMIN` (`maxSdkVersion="30"`)
- Nearby Connections (Android 12+ / 13+): `BLUETOOTH_ADVERTISE`, `BLUETOOTH_CONNECT`, `BLUETOOTH_SCAN`, `ACCESS_WIFI_STATE`, `CHANGE_WIFI_STATE`, `NEARBY_WIFI_DEVICES`

## Verification Commands

```powershell
cd mas_mobilidad
flutter analyze
flutter test
```
