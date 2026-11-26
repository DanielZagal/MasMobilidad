/// Module: storage/sqlite_schema.dart
/// Responsibility: Canonical SQLite / Android Room DDL statements matching the
///   [LocalDatabaseRepository] contract so an `sqflite` or Room adapter can be
///   dropped in with zero model changes.
/// +Movilidad Spec Alignment:
///   - Section 2 & 3: Local database (`SQLite` / `Room`) schema for routes,
///     architectural barrier reports, GNSS traces, and sync metadata.
/// Verification: Covered by `test/backend/storage_test.dart`.
library;

/// Canonical SQLite schema definition for +Movilidad offline persistence.
abstract final class SqliteSchema {
  /// Monotonically incremented database schema version.
  static const int schemaVersion = 1;

  /// Ordered `CREATE TABLE` DDL statements for initial provisioning.
  static const List<String> createTableStatements = [
    '''
CREATE TABLE IF NOT EXISTS routes (
  route_id TEXT NOT NULL,
  mobility_profile TEXT NOT NULL,
  category TEXT NOT NULL,
  status_icon TEXT NOT NULL,
  confidence REAL NOT NULL,
  payload_json TEXT NOT NULL,
  updated_at_ms INTEGER NOT NULL,
  PRIMARY KEY (route_id, mobility_profile)
);''',
    '''
CREATE TABLE IF NOT EXISTS barrier_reports (
  report_id TEXT PRIMARY KEY,
  route_id TEXT NOT NULL,
  latitude REAL NOT NULL,
  longitude REAL NOT NULL,
  barrier_icon TEXT NOT NULL,
  severity_icon TEXT NOT NULL,
  mobility_profile TEXT NOT NULL,
  clearance_meters REAL NOT NULL,
  slope_percent REAL,
  step_height_cm REAL,
  confirmations_count INTEGER NOT NULL DEFAULT 1,
  webp_path TEXT,
  webp_checksum TEXT,
  photo_evidence_json TEXT,
  sync_status TEXT NOT NULL,
  created_at_ms INTEGER NOT NULL
);''',
    '''
CREATE TABLE IF NOT EXISTS gnss_traces (
  trace_id TEXT PRIMARY KEY,
  mobility_profile TEXT NOT NULL,
  points_json TEXT NOT NULL,
  anomalies_json TEXT NOT NULL,
  started_at_ms INTEGER NOT NULL,
  ended_at_ms INTEGER NOT NULL,
  synced INTEGER NOT NULL DEFAULT 0
);''',
    '''
CREATE TABLE IF NOT EXISTS sync_metadata (
  meta_key TEXT PRIMARY KEY,
  meta_value TEXT NOT NULL
);''',
  ];

  /// Secondary indexes optimizing offline queries by route and sync state.
  static const List<String> createIndexStatements = [
    'CREATE INDEX IF NOT EXISTS idx_reports_route_status '
        'ON barrier_reports(route_id, sync_status);',
    'CREATE INDEX IF NOT EXISTS idx_traces_synced '
        'ON gnss_traces(synced);',
  ];

  /// Complete list of DDL statements to run during database initialization.
  static List<String> get allInitializationStatements => [
        ...createTableStatements,
        ...createIndexStatements,
      ];
}
