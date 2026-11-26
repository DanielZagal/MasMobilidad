/// Module: storage/json_file_local_store.dart
/// Responsibility: Pure-Dart persistent JSON file implementation of
///   [LocalDatabaseRepository] with atomic write-and-rename durability.
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Enables genuine offline persistence across app restarts
///     using only `dart:io` (no native SQLite FFI dependency required yet).
/// Verification: Covered by `test/backend/storage_test.dart`.
library;

import 'dart:convert';
import 'dart:io';

import '../core/app_config.dart';
import '../core/mobility_profile.dart';
import '../models/barrier_report.dart';
import '../models/route_accessibility_payload.dart';
import '../models/telemetry_models.dart';
import 'local_store.dart';

/// Persistent [LocalDatabaseRepository] backed by an atomic JSON snapshot file.
class JsonFileLocalStore implements LocalDatabaseRepository {
  /// Target snapshot file on disk.
  final File databaseFile;

  final Map<String, RouteAccessibilityPayload> _routes = {};
  final Map<String, BarrierReport> _reports = {};
  final Map<String, GnssTrace> _traces = {};
  int? _lastSyncEpochMs;
  bool _loaded = false;

  JsonFileLocalStore(this.databaseFile);

  /// Convenience constructor placing `mas_movilidad_store.json` inside
  /// [directoryPath].
  factory JsonFileLocalStore.inDirectory(String directoryPath) {
    final separator = Platform.pathSeparator;
    final normalized = directoryPath.endsWith(separator)
        ? directoryPath.substring(0, directoryPath.length - 1)
        : directoryPath;
    return JsonFileLocalStore(
      File('$normalized${separator}mas_movilidad_store.json'),
    );
  }

  static String _routeKey(String routeId, MobilityProfile profile) =>
      '$routeId::${profile.wireCode}';

  /// Loads state from [databaseFile] if present, or initializes an empty store.
  Future<void> reload() async {
    try {
      if (!await databaseFile.exists()) {
        _routes.clear();
        _reports.clear();
        _traces.clear();
        _lastSyncEpochMs = null;
        _loaded = true;
        return;
      }

      final raw = await databaseFile.readAsString();
      if (raw.trim().isEmpty) {
        _routes.clear();
        _reports.clear();
        _traces.clear();
        _lastSyncEpochMs = null;
        _loaded = true;
        return;
      }

      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('Store root JSON must be an object.');
      }

      _routes.clear();
      _reports.clear();
      _traces.clear();

      final routesRaw = decoded['routes'];
      if (routesRaw is List) {
        for (final item in routesRaw) {
          final payload = RouteAccessibilityPayload.fromJson(
            Map<String, dynamic>.from(item as Map),
          );
          _routes[_routeKey(payload.routeId, payload.mobilityProfile)] =
              payload;
        }
      }

      final reportsRaw = decoded['reports'];
      if (reportsRaw is List) {
        for (final item in reportsRaw) {
          final report = BarrierReport.fromJson(
            Map<String, dynamic>.from(item as Map),
          );
          _reports[report.reportId] = report;
        }
      }

      final tracesRaw = decoded['traces'];
      if (tracesRaw is List) {
        for (final item in tracesRaw) {
          final trace = GnssTrace.fromJson(
            Map<String, dynamic>.from(item as Map),
          );
          _traces[trace.traceId] = trace;
        }
      }

      final syncTs = decoded['last_sync_epoch_ms'];
      _lastSyncEpochMs = syncTs is int ? syncTs : null;
      _loaded = true;
    } catch (e) {
      throw StorageException(
        'Failed to load JSON local store at "${databaseFile.path}"',
        cause: e,
      );
    }
  }

  Future<void> _ensureLoaded() async {
    if (!_loaded) {
      await reload();
    }
  }

  /// Writes the entire snapshot to a temporary file and atomically replaces
  /// [databaseFile] so crashes mid-write never corrupt offline records.
  Future<void> _flush() async {
    try {
      await databaseFile.parent.create(recursive: true);
      final tempFile = File('${databaseFile.path}.tmp');
      final snapshot = jsonEncode({
        'schema_version': 1,
        'last_sync_epoch_ms': _lastSyncEpochMs,
        'routes': _routes.values.map((r) => r.toJson()).toList(growable: false),
        'reports':
            _reports.values.map((r) => r.toJson()).toList(growable: false),
        'traces': _traces.values.map((t) => t.toJson()).toList(growable: false),
      });

      await tempFile.writeAsString(snapshot, flush: true);

      try {
        await tempFile.rename(databaseFile.path);
      } on FileSystemException {
        // On Windows, File.rename can fail if destination exists and is locked
        // momentarily; delete-then-rename provides a safe fallback.
        if (await databaseFile.exists()) {
          await databaseFile.delete();
        }
        await tempFile.rename(databaseFile.path);
      }
    } catch (e) {
      throw StorageException(
        'Failed to persist JSON local store at "${databaseFile.path}"',
        cause: e,
      );
    }
  }

  @override
  Future<void> saveRoutePayload(RouteAccessibilityPayload payload) async {
    await _ensureLoaded();
    _routes[_routeKey(payload.routeId, payload.mobilityProfile)] = payload;
    await _flush();
  }

  @override
  Future<RouteAccessibilityPayload?> getRoutePayload(
    String routeId, {
    MobilityProfile? profile,
  }) async {
    await _ensureLoaded();
    if (profile != null) {
      return _routes[_routeKey(routeId, profile)];
    }
    for (final payload in _routes.values) {
      if (payload.routeId == routeId) {
        return payload;
      }
    }
    return null;
  }

  @override
  Future<List<RouteAccessibilityPayload>> listRoutePayloads({
    MobilityProfile? profile,
  }) async {
    await _ensureLoaded();
    return List.unmodifiable(
      _routes.values.where(
        (payload) => profile == null || payload.mobilityProfile == profile,
      ),
    );
  }

  @override
  Future<void> saveBarrierReport(BarrierReport report) async {
    await _ensureLoaded();
    _reports[report.reportId] = report;
    await _flush();
  }

  @override
  Future<BarrierReport?> getBarrierReport(String reportId) async {
    await _ensureLoaded();
    return _reports[reportId];
  }

  @override
  Future<List<BarrierReport>> listBarrierReports({
    String? routeId,
    SyncStatus? status,
  }) async {
    await _ensureLoaded();
    return List.unmodifiable(
      _reports.values.where((report) {
        if (routeId != null && report.routeId != routeId) {
          return false;
        }
        if (status != null && report.syncStatus != status) {
          return false;
        }
        return true;
      }),
    );
  }

  @override
  Future<BarrierReport?> incrementReportConfirmation(String reportId) async {
    await _ensureLoaded();
    final existing = _reports[reportId];
    if (existing == null) {
      return null;
    }
    final updated = existing.copyWith(
      confirmationsCount: existing.confirmationsCount + 1,
    );
    _reports[reportId] = updated;
    await _flush();
    return updated;
  }

  @override
  Future<void> updateReportSyncStatus(
    String reportId,
    SyncStatus status,
  ) async {
    await _ensureLoaded();
    final existing = _reports[reportId];
    if (existing == null) {
      return;
    }
    _reports[reportId] = existing.copyWith(syncStatus: status);
    await _flush();
  }

  @override
  Future<void> saveGnssTrace(GnssTrace trace) async {
    await _ensureLoaded();
    _traces[trace.traceId] = trace;
    await _flush();
  }

  @override
  Future<List<GnssTrace>> listGnssTraces({bool? onlyUnsynced}) async {
    await _ensureLoaded();
    return List.unmodifiable(
      _traces.values.where((trace) {
        if (onlyUnsynced == true) {
          return !trace.synced;
        }
        if (onlyUnsynced == false) {
          return trace.synced;
        }
        return true;
      }),
    );
  }

  @override
  Future<void> markTraceSynced(String traceId) async {
    await _ensureLoaded();
    final existing = _traces[traceId];
    if (existing == null) {
      return;
    }
    _traces[traceId] = existing.copyWith(synced: true);
    await _flush();
  }

  @override
  Future<int?> getLastSyncEpochMs() async {
    await _ensureLoaded();
    return _lastSyncEpochMs;
  }

  @override
  Future<void> setLastSyncEpochMs(int epochMs) async {
    await _ensureLoaded();
    _lastSyncEpochMs = epochMs;
    await _flush();
  }

  @override
  Future<void> clearAll() async {
    _routes.clear();
    _reports.clear();
    _traces.clear();
    _lastSyncEpochMs = null;
    _loaded = true;
    if (await databaseFile.exists()) {
      await databaseFile.delete();
    }
  }
}
