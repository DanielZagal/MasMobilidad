/// Module: sync/async_sync_coordinator.dart
/// Responsibility: Orchestrates asynchronous upload/audit of locally buffered
///   barrier reports and GNSS traces when connectivity is regained, stores the
///   resulting `< 15 KB` route payloads locally, and broadcasts updates over P2P.
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Asynchronous sync upon regaining Wi-Fi or mobile data,
///     followed by local persistence and Nearby Connections P2P propagation.
/// Verification: Covered by `test/backend/gemini_and_async_sync_test.dart`.
library;

import '../core/app_config.dart';
import '../core/mobility_profile.dart';
import '../models/barrier_report.dart';
import '../models/payload_validator.dart';
import '../models/telemetry_models.dart';
import '../p2p/p2p_sync_manager.dart';
import '../storage/local_store.dart';
import 'gemini_client.dart';

/// Outcome summary returned after an asynchronous sync pass finishes.
class SyncCycleSummary {
  final int routesAudited;
  final int reportsSynced;
  final int tracesSynced;
  final int p2pBroadcastCount;
  final bool usedLiveGemini;
  final List<String> errors;

  const SyncCycleSummary({
    required this.routesAudited,
    required this.reportsSynced,
    required this.tracesSynced,
    required this.p2pBroadcastCount,
    required this.usedLiveGemini,
    required this.errors,
  });

  bool get hasErrors => errors.isNotEmpty;
}

/// Coordinates offline-to-cloud synchronization and post-audit P2P seeding.
class AsyncSyncCoordinator {
  final LocalDatabaseRepository _repository;
  final GeminiAuditClient _geminiClient;
  final P2pSyncManager? _p2pSyncManager;
  final PayloadValidator _validator;
  final void Function(String message)? _onLog;

  AsyncSyncCoordinator({
    required this._repository,
    required this._geminiClient,
    this._p2pSyncManager,
    this._validator = const PayloadValidator(),
    this._onLog,
  });

  /// Drains pending local/P2P reports and unsynced GNSS traces, audits them
  /// per `(routeId, profile)` via [GeminiAuditClient], persists validated
  /// `< 15 KB` payloads, and optionally seeds nearby peers via P2P.
  Future<SyncCycleSummary> runSyncCycle({bool broadcastToP2p = true}) async {
    final pendingLocal = await _repository.listBarrierReports(
      status: SyncStatus.pendingLocal,
    );
    final sharedP2p = await _repository.listBarrierReports(
      status: SyncStatus.sharedP2p,
    );
    final pendingReports = [...pendingLocal, ...sharedP2p];
    final unsyncedTraces = await _repository.listGnssTraces(onlyUnsynced: true);

    if (pendingReports.isEmpty && unsyncedTraces.isEmpty) {
      return SyncCycleSummary(
        routesAudited: 0,
        reportsSynced: 0,
        tracesSynced: 0,
        p2pBroadcastCount: 0,
        usedLiveGemini: _geminiClient.isLiveMode,
        errors: const [],
      );
    }

    // Group reports by (routeId, profile) because categorization thresholds
    // differ per mobility profile.
    final groupedReports = <(String, MobilityProfile), List<BarrierReport>>{};
    for (final report in pendingReports) {
      final key = (report.routeId, report.profile);
      groupedReports.putIfAbsent(key, () => []).add(report);
    }

    final tracesByProfile = <MobilityProfile, List<GnssTrace>>{};
    for (final trace in unsyncedTraces) {
      tracesByProfile.putIfAbsent(trace.profile, () => []).add(trace);
    }

    // If a profile has unsynced GNSS traces without any pending reports,
    // audit them as a trace-derived route update so anomalies still propagate.
    final auditBatches = <GeminiAuditRequest>[];
    final coveredProfiles = <MobilityProfile>{};

    for (final entry in groupedReports.entries) {
      final (routeId, profile) = entry.key;
      coveredProfiles.add(profile);
      auditBatches.add(
        GeminiAuditRequest(
          routeId: routeId,
          profile: profile,
          reports: List.unmodifiable(entry.value),
          traces: List.unmodifiable(tracesByProfile[profile] ?? const []),
        ),
      );
    }

    for (final entry in tracesByProfile.entries) {
      if (coveredProfiles.contains(entry.key)) {
        continue;
      }
      for (final trace in entry.value) {
        auditBatches.add(
          GeminiAuditRequest(
            routeId: 'TRACE-${trace.traceId}',
            profile: trace.profile,
            reports: const [],
            traces: [trace],
          ),
        );
      }
    }

    var routesAudited = 0;
    var reportsSynced = 0;
    var p2pBroadcastCount = 0;
    final syncedTraceIds = <String>{};
    final errors = <String>[];

    for (final batch in auditBatches) {
      try {
        final payload = await _geminiClient.auditRoute(batch);
        _validator.validateOrThrow(payload);
        await _repository.saveRoutePayload(payload);
        routesAudited++;

        for (final report in batch.reports) {
          await _repository.updateReportSyncStatus(
            report.reportId,
            SyncStatus.syncedCloud,
          );
          reportsSynced++;
        }

        for (final trace in batch.traces) {
          syncedTraceIds.add(trace.traceId);
        }

        if (broadcastToP2p && _p2pSyncManager != null) {
          await _p2pSyncManager.broadcastRoutePayload(payload);
          p2pBroadcastCount++;
        }
      } on BackendException catch (e) {
        final msg = 'Sync failed for ${batch.routeId} '
            '(${batch.profile.wireCode}): ${e.message}';
        errors.add(msg);
        _onLog?.call(msg);
      }
    }

    for (final traceId in syncedTraceIds) {
      await _repository.markTraceSynced(traceId);
    }

    await _repository.setLastSyncEpochMs(
      DateTime.now().millisecondsSinceEpoch,
    );

    return SyncCycleSummary(
      routesAudited: routesAudited,
      reportsSynced: reportsSynced,
      tracesSynced: syncedTraceIds.length,
      p2pBroadcastCount: p2pBroadcastCount,
      usedLiveGemini: _geminiClient.isLiveMode,
      errors: List.unmodifiable(errors),
    );
  }
}
