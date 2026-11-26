/// Module: storage/in_memory_local_store.dart
/// Responsibility: Fast, deterministic in-memory implementation of
///   [LocalDatabaseRepository] for unit tests and ephemeral simulations.
/// +Movilidad Spec Alignment:
///   - Section 3: Pluggable repository allowing zero-I/O verification of
///     categorization, P2P sync, and Gemini audit orchestration.
/// Verification: Covered by `test/backend/storage_test.dart`.
library;

import '../core/mobility_profile.dart';
import '../models/barrier_report.dart';
import '../models/route_accessibility_payload.dart';
import '../models/telemetry_models.dart';
import 'local_store.dart';

/// In-memory [LocalDatabaseRepository] backed by standard Dart maps.
class InMemoryLocalStore implements LocalDatabaseRepository {
  final Map<String, RouteAccessibilityPayload> _routes = {};
  final Map<String, BarrierReport> _reports = {};
  final Map<String, GnssTrace> _traces = {};
  int? _lastSyncEpochMs;

  static String _routeKey(String routeId, MobilityProfile profile) =>
      '$routeId::${profile.wireCode}';

  @override
  Future<void> saveRoutePayload(RouteAccessibilityPayload payload) async {
    _routes[_routeKey(payload.routeId, payload.mobilityProfile)] = payload;
  }

  @override
  Future<RouteAccessibilityPayload?> getRoutePayload(
    String routeId, {
    MobilityProfile? profile,
  }) async {
    if (profile != null) {
      return _routes[_routeKey(routeId, profile)];
    }
    for (final entry in _routes.values) {
      if (entry.routeId == routeId) {
        return entry;
      }
    }
    return null;
  }

  @override
  Future<List<RouteAccessibilityPayload>> listRoutePayloads({
    MobilityProfile? profile,
  }) async {
    final values = _routes.values.where(
      (payload) => profile == null || payload.mobilityProfile == profile,
    );
    return List.unmodifiable(values);
  }

  @override
  Future<void> saveBarrierReport(BarrierReport report) async {
    _reports[report.reportId] = report;
  }

  @override
  Future<BarrierReport?> getBarrierReport(String reportId) async {
    return _reports[reportId];
  }

  @override
  Future<List<BarrierReport>> listBarrierReports({
    String? routeId,
    SyncStatus? status,
  }) async {
    final matches = _reports.values.where((report) {
      if (routeId != null && report.routeId != routeId) {
        return false;
      }
      if (status != null && report.syncStatus != status) {
        return false;
      }
      return true;
    });
    return List.unmodifiable(matches);
  }

  @override
  Future<BarrierReport?> incrementReportConfirmation(String reportId) async {
    final existing = _reports[reportId];
    if (existing == null) {
      return null;
    }
    final updated = existing.copyWith(
      confirmationsCount: existing.confirmationsCount + 1,
    );
    _reports[reportId] = updated;
    return updated;
  }

  @override
  Future<void> updateReportSyncStatus(
    String reportId,
    SyncStatus status,
  ) async {
    final existing = _reports[reportId];
    if (existing == null) {
      return;
    }
    _reports[reportId] = existing.copyWith(syncStatus: status);
  }

  @override
  Future<void> saveGnssTrace(GnssTrace trace) async {
    _traces[trace.traceId] = trace;
  }

  @override
  Future<List<GnssTrace>> listGnssTraces({bool? onlyUnsynced}) async {
    final matches = _traces.values.where((trace) {
      if (onlyUnsynced == true) {
        return !trace.synced;
      }
      if (onlyUnsynced == false) {
        return trace.synced;
      }
      return true;
    });
    return List.unmodifiable(matches);
  }

  @override
  Future<void> markTraceSynced(String traceId) async {
    final existing = _traces[traceId];
    if (existing == null) {
      return;
    }
    _traces[traceId] = existing.copyWith(synced: true);
  }

  @override
  Future<int?> getLastSyncEpochMs() async => _lastSyncEpochMs;

  @override
  Future<void> setLastSyncEpochMs(int epochMs) async {
    _lastSyncEpochMs = epochMs;
  }

  @override
  Future<void> clearAll() async {
    _routes.clear();
    _reports.clear();
    _traces.clear();
    _lastSyncEpochMs = null;
  }
}
