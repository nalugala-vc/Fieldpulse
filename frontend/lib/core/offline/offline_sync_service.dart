import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fieldpulse/core/database/app_database.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/network/connectivity_service.dart';
import 'package:fieldpulse/core/offline/job_cache_repository.dart';
import 'package:fieldpulse/features/technicians/jobs/data/sync_queue_worker.dart';
import 'package:flutter/foundation.dart';

/// Coordinates all offline→online data synchronisation for field technicians.
///
/// Responsibilities:
///  - Tracks real-time connectivity via [ConnectivityService].
///  - Auto-syncs pending checklist drafts and media when back online.
///  - Provides [pendingCount] for the status banner.
///  - Exposes [syncNow] for the manual "Sync Now" button.
///  - Detects server-side conflicts for checklist responses.
class OfflineSyncService {
  OfflineSyncService({
    required JobsRepository jobsRepository,
    required JobCacheRepository cacheRepository,
    required ConnectivityService connectivityService,
    required SyncQueueWorker syncQueueWorker,
    required AppDatabase database,
  })  : _jobs = jobsRepository,
        _cache = cacheRepository,
        _connectivity = connectivityService,
        _worker = syncQueueWorker,
        _db = database;

  final JobsRepository _jobs;
  final JobCacheRepository _cache;
  final ConnectivityService _connectivity;
  final SyncQueueWorker _worker;
  final AppDatabase _db;

  /// True when the device has an active network interface.
  final isOnline = ValueNotifier<bool>(true);

  /// True while a sync pass is in progress.
  final isSyncing = ValueNotifier<bool>(false);

  /// Total items waiting to be synced (checklist drafts + media queue).
  final pendingCount = ValueNotifier<int>(0);

  /// Fired for each job that had a conflict detected during sync.
  /// Widget layer can listen and show [ConflictResolutionSheet].
  final conflictStream = StreamController<int>.broadcast();

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _initialized = false;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    isOnline.value = await _connectivity.hasConnection;
    await _refreshPendingCount();

    // If the app starts (or restarts) while already online and there is
    // queued offline work, kick off a sync immediately instead of waiting
    // for the next connectivity-change event.
    if (isOnline.value && pendingCount.value > 0) {
      unawaited(syncNow());
    }

    _connectivitySub =
        _connectivity.onConnectivityChanged.listen((results) async {
      final nowOnline = results.isEmpty ||
          results.any((r) => r != ConnectivityResult.none);
      final wasOnline = isOnline.value;
      isOnline.value = nowOnline;

      if (!wasOnline && nowOnline) {
        // Came back online — auto-sync.
        await syncNow();
      }
    });

    // Wire media-queue worker callback to update the count.
    _worker.onItemSettled = (_, __, ___) => unawaited(_refreshPendingCount());
  }

  void dispose() {
    _connectivitySub?.cancel();
    conflictStream.close();
    isOnline.dispose();
    isSyncing.dispose();
    pendingCount.dispose();
  }

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Runs a full sync pass:
  ///  1. Replays queued job-start actions.
  ///  2. Pushes all queued checklist drafts to the server.
  ///  3. Processes the media upload queue (photos / signatures).
  Future<void> syncNow() async {
    if (isSyncing.value) return;
    if (!isOnline.value) return;
    isSyncing.value = true;
    try {
      await _syncPendingJobStarts();
      await _syncPendingChecklists();
      await _worker.processQueue();
    } finally {
      isSyncing.value = false;
      await _refreshPendingCount();
    }
  }

  /// Forcefully refreshes [pendingCount] (call after enqueue / delete).
  Future<void> refreshCount() => _refreshPendingCount();

  // ── Private helpers ────────────────────────────────────────────────────────

  Future<void> _syncPendingJobStarts() async {
    final pending = await _cache.getPendingJobStarts();
    for (final entry in pending) {
      try {
        final jobId = entry['job_id'] as int? ?? 0;
        if (jobId == 0) continue;
        final res = await _jobs.startJob(
          jobId,
          latitude: (entry['latitude'] as num?)?.toDouble() ?? 0.0,
          longitude: (entry['longitude'] as num?)?.toDouble() ?? 0.0,
          siteLatitude: (entry['site_latitude'] as num?)?.toDouble(),
          siteLongitude: (entry['site_longitude'] as num?)?.toDouble(),
        );
        await res.fold(
          (_) async {
            // Keep in queue for next retry.
          },
          (detail) async {
            await _cache.deletePendingJobStart(jobId);
            // Refresh the cached detail with the authoritative server state.
            unawaited(_cache.cacheJobDetail(detail));
          },
        );
      } catch (_) {
        // Non-fatal: leave for next sync attempt.
      }
    }
  }

  Future<void> _syncPendingChecklists() async {
    final drafts = await _cache.getAllPendingDrafts();
    for (final draft in drafts) {
      if (!draft.isQueued) continue;
      try {
        final serverDetail = await _jobs.getJob(draft.jobId);
        // Check if server has a newer checklist response than when we cached.
        final conflict = serverDetail.fold(
          (_) => false,
          (detail) {
            final serverCrUpdatedAt =
                detail.checklistResponse?.updatedAt;
            if (serverCrUpdatedAt == null || draft.serverUpdatedAt == null) {
              return false;
            }
            final serverTs =
                DateTime.tryParse(draft.serverUpdatedAt!) ?? DateTime(0);
            return serverCrUpdatedAt.isAfter(serverTs);
          },
        );

        if (conflict) {
          await _cache.markDraftConflict(draft.jobId);
          conflictStream.add(draft.jobId);
          continue;
        }

        final result = await _jobs.postJobChecklist(
          jobId: draft.jobId,
          fieldValues: draft.fieldValues,
          // Use the status the user intended — 'submitted' completes the job,
          // 'draft' merely saves progress.
          status: draft.checklistStatus,
        );

        await result.fold(
          (_) async {
            // Server error – leave as queued for next attempt.
          },
          (_) async {
            await _cache.deleteChecklistDraft(draft.jobId);
            // Refresh cached detail + list so the UI shows the correct status.
            final fresh = await _jobs.getJob(draft.jobId);
            fresh.fold((_) {}, (d) {
              unawaited(_cache.cacheJobDetail(d));
              // If the checklist was submitted, the job is now completed.
              if (draft.isSubmission) {
                unawaited(
                    _cache.updateCachedJobStatus(draft.jobId, 'completed'));
              }
            });
          },
        );
      } catch (_) {
        // Network error – leave as queued.
      }
    }
  }

  Future<void> _refreshPendingCount() async {
    try {
      final drafts = await _cache.getAllPendingDrafts();
      final queuedDrafts = drafts.where((d) => d.isQueued).length;
      final mediaItems = (await _db.getPendingItems()).length;
      final pendingStarts = (await _cache.getPendingJobStarts()).length;
      pendingCount.value = queuedDrafts + mediaItems + pendingStarts;
    } catch (_) {
      pendingCount.value = 0;
    }
  }
}
