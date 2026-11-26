/// Module: storage/storage.dart
/// Responsibility: Barrel export for pluggable offline storage implementations
///   and the canonical SQLite/Room DDL schema.
library;

export 'in_memory_local_store.dart';
export 'json_file_local_store.dart';
export 'local_store.dart';
export 'sqlite_schema.dart';
