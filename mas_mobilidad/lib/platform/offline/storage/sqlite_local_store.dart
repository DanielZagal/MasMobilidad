/// Module: platform/offline/storage/sqlite_local_store.dart
/// Responsibility: Production SQLite implementation of
///   [LocalDatabaseRepository] backed by `sqflite` and [SqliteSchema].
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Offline SQLite persistence of GNSS traces, architectural
///     barrier reports (including WebP metadata), `< 15 KB` route payloads, and
///     sync watermarks on low- and mid-range Android devices.
/// Verification: Covered by `test/platform/offline/sqlite_local_store_test.dart`
///   using real SQLite via `sqflite_common_ffi`.
library;

import 'dart:convert';

import 'package:mas_mobilidad/backend/backend.dart';
import 'package:sqflite/sqflite.dart';

/// SQLite-backed [LocalDatabaseRepository] adhering to [SqliteSchema].
class SqliteLocalStore implements LocalDatabaseRepository {
  static const String _lastSyncMetaKey = 'last_sync_epoch_ms';

  final Database _db;

  SqliteLocalStore._(this._db);

  /// Opens (or creates) the SQLite database at [databasePath] using
  /// [SqliteSchema.allInitializationStatements].
  ///
  /// Inject [databaseFactory] (for example `databaseFactoryFfi`) in desktop
  /// tests; omit it on Android to use `sqflite`'s default native factory.
  static Future<SqliteLocalStore> open({
    required String databasePath,
    DatabaseFactory? databaseFactory,
  }) async {
    try {
      final factory = databaseFactory ?? sqfliteDatabaseFactory;
      final db = await factory.openDatabase(
        databasePath,
        options: OpenDatabaseOptions(
          version: SqliteSchema.schemaVersion,
          onCreate: (db, version) async {
            for (final sql in SqliteSchema.allInitializationStatements) {
              await db.execute(sql);
            }
          },
        ),
      );
      return SqliteLocalStore._(db);
    } on DatabaseException catch (e) {
      throw StorageException(
        'Failed to open SQLite database at "$databasePath"',
        cause: e,
      );
    }
  }

  /// Resolves `sqflite`'s default global factory when no override is passed.
  static DatabaseFactory get sqfliteDatabaseFactory => databaseFactory;

  @override
  Future<void> saveRoutePayload(RouteAccessibilityPayload payload) async {
    try {
      await _db.insert(
        'routes',
        {
          'route_id': payload.routeId,
          'mobility_profile': payload.mobilityProfile.wireCode,
          'category': payload.category.wireCode,
          'status_icon': payload.routeStatusIconCode,
          'confidence': payload.confidenceScore,
          'payload_json': payload.toCompactJsonString(),
          'updated_at_ms': DateTime.now().millisecondsSinceEpoch,
        },
        // Composite PK (route_id, mobility_profile) updates cleanly in place.
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } on DatabaseException catch (e) {
      throw StorageException('Failed to save route payload', cause: e);
    }
  }

  @override
  Future<RouteAccessibilityPayload?> getRoutePayload(
    String routeId, {
    MobilityProfile? profile,
  }) async {
    try {
      final rows = await _db.query(
        'routes',
        columns: const ['payload_json'],
        where: profile != null
            ? 'route_id = ? AND mobility_profile = ?'
            : 'route_id = ?',
        whereArgs:
            profile != null ? [routeId, profile.wireCode] : [routeId],
        orderBy: 'updated_at_ms DESC',
        limit: 1,
      );
      if (rows.isEmpty) {
        return null;
      }
      final rawJson = rows.first['payload_json'] as String;
      return RouteAccessibilityPayload.fromJsonString(rawJson);
    } on DatabaseException catch (e) {
      throw StorageException('Failed to query route payload', cause: e);
    }
  }

  @override
  Future<List<RouteAccessibilityPayload>> listRoutePayloads({
    MobilityProfile? profile,
  }) async {
    try {
      final rows = await _db.query(
        'routes',
        columns: const ['payload_json'],
        where: profile != null ? 'mobility_profile = ?' : null,
        whereArgs: profile != null ? [profile.wireCode] : null,
        orderBy: 'updated_at_ms DESC',
      );
      return List.unmodifiable(
        rows.map(
          (row) => RouteAccessibilityPayload.fromJsonString(
            row['payload_json'] as String,
          ),
        ),
      );
    } on DatabaseException catch (e) {
      throw StorageException('Failed to list route payloads', cause: e);
    }
  }

  @override
  Future<void> saveBarrierReport(BarrierReport report) async {
    try {
      await _db.insert(
        'barrier_reports',
        {
          'report_id': report.reportId,
          'route_id': report.routeId,
          'latitude': report.coordinate.latitude,
          'longitude': report.coordinate.longitude,
          'barrier_icon': report.barrierIconCode,
          'severity_icon': report.severityIconCode,
          'mobility_profile': report.profile.wireCode,
          'clearance_meters': report.estimatedClearanceMeters,
          'slope_percent': report.slopePercent,
          'step_height_cm': report.stepHeightCm,
          'confirmations_count': report.confirmationsCount,
          'webp_path': report.photoEvidence?.localFilePath,
          'webp_checksum': report.photoEvidence?.checksumHex,
          'photo_evidence_json': report.photoEvidence != null
              ? jsonEncode(report.photoEvidence!.toJson())
              : null,
          'sync_status': report.syncStatus.wireCode,
          'created_at_ms': report.createdAtEpochMs,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } on DatabaseException catch (e) {
      throw StorageException('Failed to save barrier report', cause: e);
    }
  }

  @override
  Future<BarrierReport?> getBarrierReport(String reportId) async {
    try {
      final rows = await _db.query(
        'barrier_reports',
        where: 'report_id = ?',
        whereArgs: [reportId],
        limit: 1,
      );
      if (rows.isEmpty) {
        return null;
      }
      return _rowToBarrierReport(rows.first);
    } on DatabaseException catch (e) {
      throw StorageException('Failed to load barrier report', cause: e);
    }
  }

  @override
  Future<List<BarrierReport>> listBarrierReports({
    String? routeId,
    SyncStatus? status,
  }) async {
    try {
      final whereClauses = <String>[];
      final whereArgs = <Object?>[];
      if (routeId != null) {
        whereClauses.add('route_id = ?');
        whereArgs.add(routeId);
      }
      if (status != null) {
        whereClauses.add('sync_status = ?');
        whereArgs.add(status.wireCode);
      }

      final rows = await _db.query(
        'barrier_reports',
        where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
        whereArgs: whereArgs.isEmpty ? null : whereArgs,
        orderBy: 'created_at_ms ASC',
      );
      return List.unmodifiable(rows.map(_rowToBarrierReport));
    } on DatabaseException catch (e) {
      throw StorageException('Failed to list barrier reports', cause: e);
    }
  }

  @override
  Future<BarrierReport?> incrementReportConfirmation(String reportId) async {
    try {
      return await _db.transaction((txn) async {
        final updatedRows = await txn.rawUpdate(
          'UPDATE barrier_reports '
          'SET confirmations_count = confirmations_count + 1 '
          'WHERE report_id = ?',
          [reportId],
        );
        if (updatedRows == 0) {
          return null;
        }
        final rows = await txn.query(
          'barrier_reports',
          where: 'report_id = ?',
          whereArgs: [reportId],
          limit: 1,
        );
        if (rows.isEmpty) {
          return null;
        }
        return _rowToBarrierReport(rows.first);
      });
    } on DatabaseException catch (e) {
      throw StorageException(
        'Failed to increment confirmation for "$reportId"',
        cause: e,
      );
    }
  }

  @override
  Future<void> updateReportSyncStatus(
    String reportId,
    SyncStatus status,
  ) async {
    try {
      await _db.update(
        'barrier_reports',
        {'sync_status': status.wireCode},
        where: 'report_id = ?',
        whereArgs: [reportId],
      );
    } on DatabaseException catch (e) {
      throw StorageException('Failed to update report sync status', cause: e);
    }
  }

  @override
  Future<void> saveGnssTrace(GnssTrace trace) async {
    try {
      await _db.insert(
        'gnss_traces',
        {
          'trace_id': trace.traceId,
          'mobility_profile': trace.profile.wireCode,
          'points_json': jsonEncode(
            trace.points.map((p) => p.toJson()).toList(growable: false),
          ),
          'anomalies_json': jsonEncode(
            trace.anomalies.map((a) => a.toJson()).toList(growable: false),
          ),
          'started_at_ms': trace.startedAtEpochMs,
          'ended_at_ms': trace.endedAtEpochMs,
          'synced': trace.synced ? 1 : 0,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } on DatabaseException catch (e) {
      throw StorageException('Failed to save GNSS trace', cause: e);
    }
  }

  @override
  Future<List<GnssTrace>> listGnssTraces({bool? onlyUnsynced}) async {
    try {
      String? where;
      List<Object?>? whereArgs;
      if (onlyUnsynced != null) {
        where = 'synced = ?';
        whereArgs = [onlyUnsynced ? 0 : 1];
      }

      final rows = await _db.query(
        'gnss_traces',
        where: where,
        whereArgs: whereArgs,
        orderBy: 'started_at_ms ASC',
      );
      return List.unmodifiable(rows.map(_rowToGnssTrace));
    } on DatabaseException catch (e) {
      throw StorageException('Failed to list GNSS traces', cause: e);
    }
  }

  @override
  Future<void> markTraceSynced(String traceId) async {
    try {
      await _db.update(
        'gnss_traces',
        {'synced': 1},
        where: 'trace_id = ?',
        whereArgs: [traceId],
      );
    } on DatabaseException catch (e) {
      throw StorageException('Failed to mark trace synced', cause: e);
    }
  }

  @override
  Future<int?> getLastSyncEpochMs() async {
    try {
      final rows = await _db.query(
        'sync_metadata',
        columns: const ['meta_value'],
        where: 'meta_key = ?',
        whereArgs: const [_lastSyncMetaKey],
        limit: 1,
      );
      if (rows.isEmpty) {
        return null;
      }
      return int.tryParse(rows.first['meta_value'] as String);
    } on DatabaseException catch (e) {
      throw StorageException('Failed to read last sync timestamp', cause: e);
    }
  }

  @override
  Future<void> setLastSyncEpochMs(int epochMs) async {
    try {
      await _db.insert(
        'sync_metadata',
        {
          'meta_key': _lastSyncMetaKey,
          'meta_value': epochMs.toString(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } on DatabaseException catch (e) {
      throw StorageException('Failed to persist last sync timestamp', cause: e);
    }
  }

  @override
  Future<void> clearAll() async {
    try {
      await _db.transaction((txn) async {
        await txn.delete('routes');
        await txn.delete('barrier_reports');
        await txn.delete('gnss_traces');
        await txn.delete('sync_metadata');
      });
    } on DatabaseException catch (e) {
      throw StorageException('Failed to clear SQLite tables', cause: e);
    }
  }

  /// Closes the underlying SQLite connection cleanly.
  Future<void> close() async {
    if (_db.isOpen) {
      await _db.close();
    }
  }

  BarrierReport _rowToBarrierReport(Map<String, Object?> row) {
    final evidenceJson = row['photo_evidence_json'] as String?;
    PhotoEvidence? evidence;
    if (evidenceJson != null && evidenceJson.isNotEmpty) {
      evidence = PhotoEvidence.fromJson(
        Map<String, dynamic>.from(jsonDecode(evidenceJson) as Map),
      );
    }

    return BarrierReport(
      reportId: row['report_id'] as String,
      routeId: row['route_id'] as String,
      coordinate: GeoCoordinate(
        latitude: (row['latitude'] as num).toDouble(),
        longitude: (row['longitude'] as num).toDouble(),
      ),
      barrierIconCode: row['barrier_icon'] as String,
      severityIconCode: row['severity_icon'] as String,
      profile: MobilityProfile.fromWireCode(row['mobility_profile'] as String),
      estimatedClearanceMeters: (row['clearance_meters'] as num).toDouble(),
      slopePercent: (row['slope_percent'] as num?)?.toDouble(),
      stepHeightCm: (row['step_height_cm'] as num?)?.toDouble(),
      confirmationsCount: (row['confirmations_count'] as num).toInt(),
      photoEvidence: evidence,
      createdAtEpochMs: (row['created_at_ms'] as num).toInt(),
      syncStatus: SyncStatus.fromWireCode(row['sync_status'] as String),
    );
  }

  GnssTrace _rowToGnssTrace(Map<String, Object?> row) {
    final pointsList = jsonDecode(row['points_json'] as String) as List;
    final anomaliesList = jsonDecode(row['anomalies_json'] as String) as List;

    return GnssTrace(
      traceId: row['trace_id'] as String,
      profile: MobilityProfile.fromWireCode(row['mobility_profile'] as String),
      points: pointsList
          .map((p) => GnssPoint.fromJson(Map<String, dynamic>.from(p as Map)))
          .toList(growable: false),
      anomalies: anomaliesList
          .map(
            (a) => TelemetryAnomaly.fromJson(
              Map<String, dynamic>.from(a as Map),
            ),
          )
          .toList(growable: false),
      startedAtEpochMs: (row['started_at_ms'] as num).toInt(),
      endedAtEpochMs: (row['ended_at_ms'] as num).toInt(),
      synced: (row['synced'] as num).toInt() == 1,
    );
  }
}
