import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:fieldpulse/core/database/tables/local_kv.dart';
import 'package:fieldpulse/core/database/tables/sync_queue.dart';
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

  Future<void> deleteQueueItem(int id) =>
      (delete(syncQueue)..where((t) => t.id.equals(id))).go();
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
