import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fieldpulse/core/database/app_database.dart';
import 'package:fieldpulse/core/offline/job_cache_repository.dart';
import '../../helpers/test_factories.dart';

AppDatabase _createDb() => AppDatabase.forTesting(NativeDatabase.memory());

void main() {
  late AppDatabase db;
  late JobCacheRepository repo;

  setUp(() {
    db = _createDb();
    repo = JobCacheRepository(db);
  });

  tearDown(() => db.close());

  // ── Job list ────────────────────────────────────────────────────────────────

  group('cacheJobList / getCachedJobList', () {
    const techId = 5;
    const from = '2025-06-01T00:00:00Z';
    const to = '2025-06-01T23:59:59Z';

    test('returns null when nothing is cached', () async {
      final result =
          await repo.getCachedJobList(technicianId: techId, fromIso: from, toIso: to);
      expect(result, isNull);
    });

    test('round-trips a list of job summaries', () async {
      final jobs = [makeJobSummary(id: 1), makeJobSummary(id: 2)];
      await repo.cacheJobList(
          technicianId: techId, fromIso: from, toIso: to, jobs: jobs);
      final cached = await repo.getCachedJobList(
          technicianId: techId, fromIso: from, toIso: to);
      expect(cached, isNotNull);
      expect(cached!.map((j) => j.id), containsAll([1, 2]));
    });

    test('overwriting with a new list replaces the old one', () async {
      final old = [makeJobSummary(id: 1)];
      final fresh = [makeJobSummary(id: 10), makeJobSummary(id: 11)];
      await repo.cacheJobList(
          technicianId: techId, fromIso: from, toIso: to, jobs: old);
      await repo.cacheJobList(
          technicianId: techId, fromIso: from, toIso: to, jobs: fresh);
      final cached = await repo.getCachedJobList(
          technicianId: techId, fromIso: from, toIso: to);
      expect(cached!.map((j) => j.id), containsAll([10, 11]));
      expect(cached.any((j) => j.id == 1), isFalse);
    });

    test('caches each summary individually for detail-screen fallback', () async {
      final jobs = [makeJobSummary(id: 7), makeJobSummary(id: 8)];
      await repo.cacheJobList(
          technicianId: techId, fromIso: from, toIso: to, jobs: jobs);
      final s7 = await repo.getCachedJobSummary(7);
      final s8 = await repo.getCachedJobSummary(8);
      expect(s7, isNotNull);
      expect(s8, isNotNull);
      expect(s7!.id, 7);
      expect(s8!.id, 8);
    });

    test('different date ranges are cached independently', () async {
      const from2 = '2025-07-01T00:00:00Z';
      const to2 = '2025-07-01T23:59:59Z';
      await repo.cacheJobList(
          technicianId: techId, fromIso: from, toIso: to, jobs: [makeJobSummary(id: 1)]);
      await repo.cacheJobList(
          technicianId: techId, fromIso: from2, toIso: to2, jobs: [makeJobSummary(id: 2)]);
      final june = await repo.getCachedJobList(
          technicianId: techId, fromIso: from, toIso: to);
      final july = await repo.getCachedJobList(
          technicianId: techId, fromIso: from2, toIso: to2);
      expect(june!.first.id, 1);
      expect(july!.first.id, 2);
    });
  });

  // ── Individual summary ──────────────────────────────────────────────────────

  group('getCachedJobSummary / cacheJobSummary', () {
    test('returns null before any caching', () async {
      expect(await repo.getCachedJobSummary(99), isNull);
    });

    test('round-trips status and address', () async {
      final summary = makeJobSummary(id: 3, status: 'in_progress', address: '1 Test Ave');
      await repo.cacheJobSummary(3, summary);
      final cached = await repo.getCachedJobSummary(3);
      expect(cached!.status, 'in_progress');
      expect(cached.address, '1 Test Ave');
    });
  });

  // ── updateCachedJobStatus ───────────────────────────────────────────────────

  group('updateCachedJobStatus', () {
    test('updates the status in the individual summary cache', () async {
      await repo.cacheJobSummary(5, makeJobSummary(id: 5, status: 'in_progress'));
      await repo.updateCachedJobStatus(5, 'completed');
      final updated = await repo.getCachedJobSummary(5);
      expect(updated!.status, 'completed');
    });

    test('updates the status in the full detail cache', () async {
      await repo.cacheJobDetail(makeJobDetail(id: 6, status: 'in_progress'));
      await repo.updateCachedJobStatus(6, 'completed');
      final updated = await repo.getCachedJobDetail(6);
      expect(updated!.summary.status, 'completed');
    });

    test('is a no-op when nothing is cached for that job', () async {
      // Should not throw.
      await expectLater(repo.updateCachedJobStatus(999, 'completed'), completes);
    });
  });

  // ── Job detail ──────────────────────────────────────────────────────────────

  group('cacheJobDetail / getCachedJobDetail', () {
    test('returns null before any caching', () async {
      expect(await repo.getCachedJobDetail(42), isNull);
    });

    test('round-trips a detail with schema and response', () async {
      final detail = makeJobDetail(
        id: 20,
        status: 'in_progress',
        schema: makeSchema(),
        response: makeChecklistResponse(
          fieldValues: {'notes': 'all clear'},
          status: 'draft',
        ),
      );
      await repo.cacheJobDetail(detail);
      final cached = await repo.getCachedJobDetail(20);
      expect(cached, isNotNull);
      expect(cached!.summary.id, 20);
      expect(cached.checklistSchema, isNotNull);
      expect(cached.checklistResponse!.fieldValues['notes'], 'all clear');
    });

    test('latest write wins (upsert)', () async {
      await repo.cacheJobDetail(makeJobDetail(id: 21, status: 'pending'));
      await repo.cacheJobDetail(makeJobDetail(id: 21, status: 'in_progress'));
      final cached = await repo.getCachedJobDetail(21);
      expect(cached!.summary.status, 'in_progress');
    });
  });

  // ── Checklist drafts ────────────────────────────────────────────────────────

  group('saveChecklistDraft / getChecklistDraft', () {
    test('returns null before any draft is saved', () async {
      expect(await repo.getChecklistDraft(77), isNull);
    });

    test('round-trips fieldValues and checklistStatus', () async {
      await repo.saveChecklistDraft(
        jobId: 30,
        fieldValues: {'q1': 'yes', 'q2': false},
        status: 'queued',
        checklistStatus: 'submitted',
      );
      final d = await repo.getChecklistDraft(30);
      expect(d, isNotNull);
      expect(d!.fieldValues['q1'], 'yes');
      expect(d.status, 'queued');
      expect(d.checklistStatus, 'submitted');
      expect(d.isSubmission, isTrue);
    });

    test('defaults checklistStatus to "draft" when not provided', () async {
      await repo.saveChecklistDraft(
        jobId: 31,
        fieldValues: {},
        status: 'queued',
        // checklistStatus intentionally omitted
      );
      final d = await repo.getChecklistDraft(31);
      expect(d!.checklistStatus, 'draft');
    });

    test('overwrite updates all fields', () async {
      await repo.saveChecklistDraft(
        jobId: 32,
        fieldValues: {'a': '1'},
        status: 'draft',
        checklistStatus: 'draft',
      );
      await repo.saveChecklistDraft(
        jobId: 32,
        fieldValues: {'a': '2', 'b': '3'},
        status: 'queued',
        checklistStatus: 'submitted',
      );
      final d = await repo.getChecklistDraft(32);
      expect(d!.fieldValues['a'], '2');
      expect(d.fieldValues['b'], '3');
      expect(d.status, 'queued');
      expect(d.checklistStatus, 'submitted');
    });

    test('deleteChecklistDraft removes the draft', () async {
      await repo.saveChecklistDraft(jobId: 33, fieldValues: {}, status: 'queued');
      await repo.deleteChecklistDraft(33);
      expect(await repo.getChecklistDraft(33), isNull);
    });
  });

  // ── markDraftQueued / markDraftConflict preserve checklistStatus ────────────

  group('markDraftQueued / markDraftConflict', () {
    test('markDraftQueued preserves checklistStatus = submitted', () async {
      await repo.saveChecklistDraft(
        jobId: 40,
        fieldValues: {'x': '1'},
        status: 'draft',
        checklistStatus: 'submitted',
      );
      await repo.markDraftQueued(40);
      final d = await repo.getChecklistDraft(40);
      expect(d!.status, 'queued');
      expect(d.checklistStatus, 'submitted');
    });

    test('markDraftConflict preserves checklistStatus = submitted', () async {
      await repo.saveChecklistDraft(
        jobId: 41,
        fieldValues: {},
        status: 'queued',
        checklistStatus: 'submitted',
      );
      await repo.markDraftConflict(41);
      final d = await repo.getChecklistDraft(41);
      expect(d!.status, 'conflict');
      expect(d.checklistStatus, 'submitted');
    });
  });

  // ── getAllPendingDrafts ──────────────────────────────────────────────────────

  group('getAllPendingDrafts', () {
    test('returns all drafts regardless of lifecycle status', () async {
      await repo.saveChecklistDraft(jobId: 50, fieldValues: {}, status: 'draft');
      await repo.saveChecklistDraft(jobId: 51, fieldValues: {}, status: 'queued');
      await repo.saveChecklistDraft(jobId: 52, fieldValues: {}, status: 'conflict');
      final all = await repo.getAllPendingDrafts();
      expect(all.map((d) => d.jobId), containsAll([50, 51, 52]));
    });

    test('returns empty when nothing is saved', () async {
      expect(await repo.getAllPendingDrafts(), isEmpty);
    });
  });

  // ── Pending job-start queue ─────────────────────────────────────────────────

  group('queueJobStart / getPendingJobStarts / deletePendingJobStart', () {
    test('returns empty list when nothing is queued', () async {
      expect(await repo.getPendingJobStarts(), isEmpty);
    });

    test('queues a job start and returns it', () async {
      await repo.queueJobStart(
        jobId: 60,
        latitude: -1.2921,
        longitude: 36.8219,
        siteLatitude: -1.2900,
        siteLongitude: 36.8200,
      );
      final starts = await repo.getPendingJobStarts();
      expect(starts, hasLength(1));
      expect(starts.first['job_id'], 60);
      expect((starts.first['latitude'] as num).toDouble(),
          closeTo(-1.2921, 0.0001));
      expect(starts.first['site_latitude'], isNotNull);
    });

    test('deletes a queued job start by jobId', () async {
      await repo.queueJobStart(
          jobId: 61, latitude: 0.0, longitude: 0.0);
      await repo.deletePendingJobStart(61);
      expect(await repo.getPendingJobStarts(), isEmpty);
    });

    test('multiple job starts are all returned', () async {
      await repo.queueJobStart(jobId: 70, latitude: 0, longitude: 0);
      await repo.queueJobStart(jobId: 71, latitude: 1, longitude: 1);
      final starts = await repo.getPendingJobStarts();
      expect(starts.map((s) => s['job_id']), containsAll([70, 71]));
    });
  });
}
