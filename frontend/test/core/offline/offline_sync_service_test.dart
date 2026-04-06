import 'package:drift/native.dart';
import 'package:fpdart/fpdart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fieldpulse/core/database/app_database.dart';
import 'package:fieldpulse/core/offline/job_cache_repository.dart';
import 'package:fieldpulse/core/offline/offline_sync_service.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';
import '../../helpers/fake_connectivity_service.dart';
import '../../helpers/fake_jobs_repository.dart';
import '../../helpers/fake_sync_queue_worker.dart';
import '../../helpers/test_factories.dart';

void main() {
  late AppDatabase db;
  late JobCacheRepository cache;
  late FakeJobsRepository jobs;
  late FakeConnectivityService connectivity;
  late FakeSyncQueueWorker worker;
  late OfflineSyncService service;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    cache = JobCacheRepository(db);
    jobs = FakeJobsRepository();
    connectivity = FakeConnectivityService(initiallyOnline: true);
    worker = FakeSyncQueueWorker();
    service = OfflineSyncService(
      jobsRepository: jobs,
      cacheRepository: cache,
      connectivityService: connectivity,
      syncQueueWorker: worker,
      database: db,
    );
  });

  tearDown(() async {
    service.dispose();
    connectivity.dispose();
    await db.close();
  });

  // ── syncNow guard conditions ────────────────────────────────────────────────

  group('syncNow', () {
    test('is a no-op when offline', () async {
      connectivity.goOffline();
      service.isOnline.value = false;
      await service.syncNow();
      expect(worker.processQueueCallCount, 0);
      expect(jobs.startJobCalls, isEmpty);
    });

    test('is a no-op when already syncing (reentrancy guard)', () async {
      service.isOnline.value = true;
      service.isSyncing.value = true; // simulate in-progress
      await service.syncNow();
      expect(worker.processQueueCallCount, 0);
    });

    test('sets isSyncing to true during sync and resets it after', () async {
      service.isOnline.value = true;
      jobs.startJobResult = Right(makeJobDetail(id: 1));
      jobs.getJobResult = Left(AppFailure('not found'));
      jobs.postJobChecklistResult = Left(AppFailure('nothing'));

      final syncingStates = <bool>[];
      service.isSyncing.addListener(() => syncingStates.add(service.isSyncing.value));
      await service.syncNow();
      expect(syncingStates, containsAll([true, false]));
      expect(service.isSyncing.value, isFalse);
    });

    test('delegates to processQueue for media uploads', () async {
      service.isOnline.value = true;
      await service.syncNow();
      expect(worker.processQueueCallCount, 1);
    });
  });

  // ── _syncPendingJobStarts ───────────────────────────────────────────────────

  group('pending job starts', () {
    test('sends startJob with stored coordinates and removes from queue on success',
        () async {
      await cache.queueJobStart(
        jobId: 10,
        latitude: -1.2921,
        longitude: 36.8219,
      );
      jobs.startJobResult = Right(makeJobDetail(id: 10, status: 'in_progress'));
      jobs.getJobResult = Left(AppFailure('skip'));

      service.isOnline.value = true;
      await service.syncNow();

      expect(jobs.startJobCalls, hasLength(1));
      expect(jobs.startJobCalls.first.jobId, 10);
      expect(jobs.startJobCalls.first.lat, closeTo(-1.2921, 0.0001));
      // Queue should now be empty.
      expect(await cache.getPendingJobStarts(), isEmpty);
    });

    test('keeps job start in queue when server returns an error', () async {
      await cache.queueJobStart(jobId: 11, latitude: 0.0, longitude: 0.0);
      jobs.startJobResult = Left(AppFailure('server error'));

      service.isOnline.value = true;
      await service.syncNow();

      expect(await cache.getPendingJobStarts(), hasLength(1));
    });

    test('syncs multiple queued job starts in one pass', () async {
      await cache.queueJobStart(jobId: 20, latitude: 0, longitude: 0);
      await cache.queueJobStart(jobId: 21, latitude: 1, longitude: 1);
      jobs.startJobResult = Right(makeJobDetail(id: 1, status: 'in_progress'));
      jobs.getJobResult = Left(AppFailure('skip'));

      service.isOnline.value = true;
      await service.syncNow();

      expect(jobs.startJobCalls.map((c) => c.jobId), containsAll([20, 21]));
      expect(await cache.getPendingJobStarts(), isEmpty);
    });
  });

  // ── _syncPendingChecklists ──────────────────────────────────────────────────

  group('pending checklist sync', () {
    test(
        'sends the stored checklistStatus ("submitted") — not hardcoded "draft"',
        () async {
      await cache.saveChecklistDraft(
        jobId: 30,
        fieldValues: {'notes': 'done'},
        status: 'queued',
        checklistStatus: 'submitted',
      );
      // getJob returns a detail with no conflicting response.
      jobs.getJobResult = Right(makeJobDetail(id: 30));
      jobs.postJobChecklistResult = Right(
        makeChecklistResponse(id: 200, status: 'submitted'),
      );

      service.isOnline.value = true;
      await service.syncNow();

      expect(jobs.postJobChecklistCalls, hasLength(1));
      expect(jobs.postJobChecklistCalls.first.status, 'submitted');
    });

    test('sends checklistStatus "draft" for a queued save-draft action', () async {
      await cache.saveChecklistDraft(
        jobId: 31,
        fieldValues: {'notes': 'in progress'},
        status: 'queued',
        checklistStatus: 'draft',
      );
      jobs.getJobResult = Right(makeJobDetail(id: 31));
      jobs.postJobChecklistResult = Right(makeChecklistResponse(id: 201));

      service.isOnline.value = true;
      await service.syncNow();

      expect(jobs.postJobChecklistCalls.first.status, 'draft');
    });

    test('deletes draft after successful sync', () async {
      await cache.saveChecklistDraft(
        jobId: 32, fieldValues: {}, status: 'queued', checklistStatus: 'draft');
      jobs.getJobResult = Right(makeJobDetail(id: 32));
      jobs.postJobChecklistResult = Right(makeChecklistResponse(id: 202));

      service.isOnline.value = true;
      await service.syncNow();

      expect(await cache.getChecklistDraft(32), isNull);
    });

    test('leaves draft queued when postJobChecklist fails', () async {
      await cache.saveChecklistDraft(
        jobId: 33, fieldValues: {}, status: 'queued', checklistStatus: 'submitted');
      jobs.getJobResult = Right(makeJobDetail(id: 33));
      jobs.postJobChecklistResult = Left(AppFailure('server 500'));

      service.isOnline.value = true;
      await service.syncNow();

      final draft = await cache.getChecklistDraft(33);
      expect(draft, isNotNull);
      expect(draft!.isQueued, isTrue);
    });

    test('skips drafts that are still in "draft" lifecycle status', () async {
      await cache.saveChecklistDraft(
        jobId: 34, fieldValues: {}, status: 'draft'); // not queued
      jobs.getJobResult = Right(makeJobDetail(id: 34));

      service.isOnline.value = true;
      await service.syncNow();

      expect(jobs.postJobChecklistCalls, isEmpty);
    });

    test(
        'marks draft as conflict and emits conflictStream when server response '
        'is newer than the local draft\'s serverUpdatedAt', () async {
      const localTs = '2025-06-01T10:00:00Z';
      // Must be UTC so isAfter comparison against the parsed ISO string works.
      final serverUpdatedAt = DateTime.utc(2025, 6, 1, 11); // 1 hour newer (UTC)

      await cache.saveChecklistDraft(
        jobId: 35,
        fieldValues: {},
        status: 'queued',
        checklistStatus: 'submitted',
        serverUpdatedAt: localTs,
      );

      jobs.getJobResult = Right(makeJobDetail(
        id: 35,
        response: makeChecklistResponse(updatedAt: serverUpdatedAt),
      ));

      final conflicts = <int>[];
      service.conflictStream.stream.listen(conflicts.add);

      service.isOnline.value = true;
      await service.syncNow();
      // Allow microtasks to flush.
      await Future<void>.delayed(Duration.zero);

      final draft = await cache.getChecklistDraft(35);
      expect(draft!.isConflict, isTrue);
      expect(conflicts, contains(35));
      // postJobChecklist must NOT have been called.
      expect(jobs.postJobChecklistCalls, isEmpty);
    });

    test(
        'updates cached job status to "completed" after a submitted checklist '
        'syncs successfully', () async {
      await cache.cacheJobDetail(makeJobDetail(id: 36, status: 'in_progress'));
      await cache.saveChecklistDraft(
        jobId: 36,
        fieldValues: {},
        status: 'queued',
        checklistStatus: 'submitted',
      );
      jobs.getJobResult = Right(makeJobDetail(id: 36, status: 'completed'));
      jobs.postJobChecklistResult = Right(
          makeChecklistResponse(id: 300, status: 'submitted'));

      service.isOnline.value = true;
      await service.syncNow();
      // Allow background unawaited calls to settle.
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final cached = await cache.getCachedJobDetail(36);
      expect(cached!.summary.status, 'completed');
    });

    test(
        'does NOT update cached status to "completed" for a queued draft save '
        '(checklistStatus = "draft")', () async {
      await cache.cacheJobDetail(makeJobDetail(id: 37, status: 'in_progress'));
      await cache.saveChecklistDraft(
        jobId: 37,
        fieldValues: {},
        status: 'queued',
        checklistStatus: 'draft',
      );
      jobs.getJobResult = Right(makeJobDetail(id: 37, status: 'in_progress'));
      jobs.postJobChecklistResult = Right(makeChecklistResponse(id: 301));

      service.isOnline.value = true;
      await service.syncNow();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final cached = await cache.getCachedJobDetail(37);
      expect(cached!.summary.status, 'in_progress');
    });
  });

  // ── pendingCount ────────────────────────────────────────────────────────────

  group('pendingCount', () {
    test('counts queued drafts', () async {
      await cache.saveChecklistDraft(jobId: 50, fieldValues: {}, status: 'queued');
      await cache.saveChecklistDraft(jobId: 51, fieldValues: {}, status: 'queued');
      await service.refreshCount();
      expect(service.pendingCount.value, 2);
    });

    test('counts pending job starts', () async {
      await cache.queueJobStart(jobId: 60, latitude: 0, longitude: 0);
      await service.refreshCount();
      expect(service.pendingCount.value, 1);
    });

    test('accumulates all categories', () async {
      await cache.saveChecklistDraft(jobId: 70, fieldValues: {}, status: 'queued');
      await cache.queueJobStart(jobId: 71, latitude: 0, longitude: 0);
      await service.refreshCount();
      expect(service.pendingCount.value, 2);
    });

    test('draft-status (not queued) items do not increase pendingCount', () async {
      await cache.saveChecklistDraft(jobId: 80, fieldValues: {}, status: 'draft');
      await service.refreshCount();
      expect(service.pendingCount.value, 0);
    });

    test('decreases after successful sync', () async {
      await cache.saveChecklistDraft(
          jobId: 90, fieldValues: {}, status: 'queued', checklistStatus: 'draft');
      await service.refreshCount();
      expect(service.pendingCount.value, 1);

      jobs.getJobResult = Right(makeJobDetail(id: 90));
      jobs.postJobChecklistResult = Right(makeChecklistResponse(id: 400));
      service.isOnline.value = true;
      await service.syncNow();

      expect(service.pendingCount.value, 0);
    });
  });

  // ── Auto-sync on connectivity restored ─────────────────────────────────────

  group('init — auto-sync on reconnect', () {
    test('triggers syncNow when connectivity transitions offline → online',
        () async {
      connectivity = FakeConnectivityService(initiallyOnline: false);
      service = OfflineSyncService(
        jobsRepository: jobs,
        cacheRepository: cache,
        connectivityService: connectivity,
        syncQueueWorker: worker,
        database: db,
      );
      await service.init();

      expect(service.isOnline.value, isFalse);

      // Simulate coming back online.
      connectivity.goOnline();
      // Allow the stream listener to run.
      await Future<void>.delayed(Duration.zero);

      expect(service.isOnline.value, isTrue);
      // processQueue is called as part of syncNow.
      expect(worker.processQueueCallCount, greaterThanOrEqualTo(1));
    });
  });
}
