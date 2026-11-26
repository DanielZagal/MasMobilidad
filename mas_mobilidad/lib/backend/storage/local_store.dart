/// Module: storage/local_store.dart
/// Responsibility: Abstract offline-first persistence contract (`LocalDatabaseRepository`)
///   decoupling all backend services from the underlying storage engine.
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Supports offline recording of GNSS traces, barrier
///     reports, and `< 15 KB` route accessibility payloads.
///   - Pluggable so the app can run on [InMemoryLocalStore], [JsonFileLocalStore],
///     or a future SQLite/Room adapter without changing domain logic.
/// Verification: Covered by `test/backend/storage_test.dart`.
library;

import '../core/mobility_profile.dart';
import '../models/barrier_report.dart';
import '../models/route_accessibility_payload.dart';
import '../models/telemetry_models.dart';

/// Offline-first repository contract for routes, barrier reports, GNSS traces,
/// and sync watermarks.
abstract interface class LocalDatabaseRepository {
  /// Inserts or replaces a route payload keyed by `(routeId, mobilityProfile)`.
  Future<void> saveRoutePayload(RouteAccessibilityPayload payload);

  /// Retrieves a stored route payload by [routeId], optionally filtered by
  /// [profile].
  Future<RouteAccessibilityPayload?> getRoutePayload(
    String routeId, {
    MobilityProfile? profile,
  });

  /// Lists all stored route payloads, optionally filtered by [profile].
  Future<List<RouteAccessibilityPayload>> listRoutePayloads({
    MobilityProfile? profile,
  });

  /// Persists or updates a citizen architectural barrier report.
  Future<void> saveBarrierReport(BarrierReport report);

  /// Looks up a single barrier report by [reportId].
  Future<BarrierReport?> getBarrierReport(String reportId);

  /// Lists stored barrier reports filtered by optional [routeId] and [status].
  Future<List<BarrierReport>> listBarrierReports({
    String? routeId,
    SyncStatus? status,
  });

  /// Increments community confirmations on an existing report and returns the
  /// updated report, or `null` if [reportId] was not found.
  Future<BarrierReport?> incrementReportConfirmation(String reportId);

  /// Updates the synchronization lifecycle [status] of [reportId].
  Future<void> updateReportSyncStatus(String reportId, SyncStatus status);

  /// Saves an offline GNSS trace session.
  Future<void> saveGnssTrace(GnssTrace trace);

  /// Lists GNSS traces; when [onlyUnsynced] is `true`, returns only traces not
  /// yet audited by Gemini.
  Future<List<GnssTrace>> listGnssTraces({bool? onlyUnsynced});

  /// Marks [traceId] as synced after cloud audit completes.
  Future<void> markTraceSynced(String traceId);

  /// Returns the Unix epoch timestamp (ms) of the last completed sync cycle.
  Future<int?> getLastSyncEpochMs();

  /// Updates the Unix epoch timestamp (ms) of the last completed sync cycle.
  Future<void> setLastSyncEpochMs(int epochMs);

  /// Clears all locally persisted state (primarily for tests or reset flows).
  Future<void> clearAll();
}
