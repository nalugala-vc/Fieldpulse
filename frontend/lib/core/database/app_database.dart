import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:fieldpulse/core/database/tables/local_kv.dart';
import 'package:fieldpulse/core/database/tables/sync_queue.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3_flutter_libs/sqlite3_flutter_libs.dart';

part 'app_database.g.dart';

/// Bump [schemaVersion] and implement steps in [onUpgrade] when the schema changes.
@DriftDatabase(tables: [LocalKv, SyncQueue])
@lazySingleton
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// Creates a database backed by [executor].
  /// Use [NativeDatabase.memory()] in tests to avoid touching the filesystem.
  @visibleForTesting
  AppDatabase.forTesting(QueryExecutor executor) : super(executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.createTable(syncQueue);
          }
        },
      );

  // ── SyncQueue DAO ──────────────────────────────────────────────────────────

  /// Returns all items eligible for retry (pending or failed, < 4 attempts).
  Future<List<SyncQueueRow>> getPendingItems() => (select(syncQueue)
        ..where(
          (t) =>
              t.status.isIn(['pending', 'failed']) &
              t.retryCount.isSmallerThanValue(4),
        )
        ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
      .get();

  Future<void> addToSyncQueue(SyncQueueCompanion item) =>
      into(syncQueue).insert(item);

  Future<void> updateQueueItemStatus(int id, String status) =>
      (update(syncQueue)..where((t) => t.id.equals(id))).write(
        SyncQueueCompanion(status: Value(status)),
      );

  Future<void> incrementRetryCount(int id) async {
    final row = await (select(syncQueue)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return;
    await (update(syncQueue)..where((t) => t.id.equals(id))).write(
      SyncQueueCompanion(
        status: const Value('pending'),
        retryCount: Value(row.retryCount + 1),
      ),
    );
  }

  /// Marks an item as permanently failed by setting [retryCount] to 4, which
  /// puts it above the `retryCount < 4` threshold in [getPendingItems] so it
  /// is never counted or retried again.
  Future<void> markQueueItemPermanentlyFailed(int id) =>
      (update(syncQueue)..where((t) => t.id.equals(id))).write(
        const SyncQueueCompanion(
          status: Value('failed'),
          retryCount: Value(4),
        ),
      );

  Future<void> deleteQueueItem(int id) =>
      (delete(syncQueue)..where((t) => t.id.equals(id))).go();

  // ── LocalKv DAO ────────────────────────────────────────────────────────────

  /// Upserts a key→value pair; [updatedAt] is always refreshed.
  Future<void> kvSet(String key, String value) =>
      into(localKv).insertOnConflictUpdate(
        LocalKvCompanion(
          key: Value(key),
          value: Value(value),
          updatedAt: Value(DateTime.now()),
        ),
      );

  /// Returns the row for [key], or `null` if not found.
  Future<LocalKvRow?> kvGet(String key) =>
      (select(localKv)..where((t) => t.key.equals(key))).getSingleOrNull();

  /// Returns all rows whose key starts with [prefix].
  Future<List<LocalKvRow>> kvGetPrefix(String prefix) =>
      (select(localKv)..where((t) => t.key.like('$prefix%'))).get();

  /// Removes the row for [key] (no-op if absent).
  Future<void> kvDelete(String key) =>
      (delete(localKv)..where((t) => t.key.equals(key))).go();

  /// Removes all rows whose key starts with [prefix].
  Future<void> kvDeletePrefix(String prefix) =>
      (delete(localKv)..where((t) => t.key.like('$prefix%'))).go();
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    if (Platform.isAndroid) {
      await applyWorkaroundToOpenSqlite3OnOldAndroidVersions();
    }
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'fieldpulse.sqlite'));
    return NativeDatabase(file);
  });
}
