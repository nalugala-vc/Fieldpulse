import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:fieldpulse/core/database/app_database.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:injectable/injectable.dart';

/// Manages the SQLite-backed upload queue for checklist media.
///
/// Items are added via [enqueue] and processed sequentially by
/// [processQueue].  Each item is retried up to 4 times; after that it is
/// marked 'failed' and left for manual inspection / future runs.
///
/// Heavy image I/O (reading bytes) happens here; HTTP is already async
/// non-blocking, so the event loop stays responsive.
@lazySingleton
class SyncQueueWorker {
  SyncQueueWorker(this._db, this._jobs);

  final AppDatabase _db;
  final JobsRepository _jobs;

  bool _running = false;

  /// Callback invoked whenever an item transitions to done or failed.
  /// Signature: `(fieldKey, success, mediaType)`.
  void Function(String fieldKey, bool success, String mediaType)?
      onItemSettled;

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Adds a media item to the queue and immediately triggers [processQueue].
  Future<void> enqueue({
    required int jobId,
    required String fieldKey,
    required String filePath,
    required String mediaType,
    double? latitude,
    double? longitude,
    String? timestamp,
  }) async {
    final meta = jsonEncode({
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (timestamp != null) 'timestamp': timestamp,
    });
    await _db.addToSyncQueue(
      SyncQueueCompanion.insert(
        jobId: jobId,
        fieldKey: fieldKey,
        filePath: filePath,
        mediaType: mediaType,
        metaJson: Value(meta),
      ),
    );
    unawaited(processQueue());
  }

  /// Processes all pending / failed items (< 4 retries) sequentially.
  /// Re-entrant calls while already running are silently ignored.
  Future<void> processQueue() async {
    if (_running) return;
    _running = true;
    try {
      final items = await _db.getPendingItems();
      for (final item in items) {
        await _processItem(item);
      }
    } finally {
      _running = false;
    }
  }

  // ── Private ────────────────────────────────────────────────────────────────

  Future<void> _processItem(SyncQueueRow item) async {
    final file = File(item.filePath);
    if (!await file.exists()) {
      // File was deleted externally; remove stale queue row.
      await _db.deleteQueueItem(item.id);
      return;
    }

    await _db.updateQueueItemStatus(item.id, 'uploading');

    final bytes = await file.readAsBytes();
    final filename = _basename(item.filePath);

    final result = item.mediaType == 'signature'
        ? await _jobs.uploadChecklistSignature(
            jobId: item.jobId,
            fieldKey: item.fieldKey,
            bytes: bytes,
            filename: filename,
          )
        : await _jobs.uploadChecklistPhoto(
            jobId: item.jobId,
            fieldKey: item.fieldKey,
            bytes: bytes,
            filename: filename,
          );

    await result.fold(
      (failure) async {
        if (item.retryCount + 1 >= 4) {
          // Set retryCount = 4 so this row is permanently excluded from
          // getPendingItems() (which filters retryCount < 4).
          await _db.markQueueItemPermanentlyFailed(item.id);
        } else {
          await _db.incrementRetryCount(item.id);
        }
        onItemSettled?.call(item.fieldKey, false, item.mediaType);
      },
      (data) async {
        await _db.deleteQueueItem(item.id);
        // Best-effort cleanup of the local copy.
        await file.delete().catchError((_) => file);
        onItemSettled?.call(item.fieldKey, true, item.mediaType);
      },
    );
  }

  static String _basename(String path) {
    final idx = path.lastIndexOf('/');
    return idx >= 0 ? path.substring(idx + 1) : path;
  }
}
