import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/jobs/models/job_list_scope.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:fieldpulse/core/session/session_store.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';
import 'package:fieldpulse/features/auth/models/auth_user.dart';
import 'package:fieldpulse/features/technicians/jobs/controllers/technician_jobs_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

import '../../helpers/fake_jobs_repository.dart';
import '../../helpers/test_factories.dart';

AuthUser _fakeUser({int id = 7}) => AuthUser(
      id: id,
      email: 'tech@example.com',
      firstName: 'T',
      lastName: 'Ech',
      roles: ['Technician'],
      accessToken: 'tok',
      refreshToken: 'rtok',
    );

TechnicianJobsController _makeController(FakeJobsRepository repo) {
  final session = SessionStore()..setUser(_fakeUser());
  return TechnicianJobsController(
    jobsRepository: repo,
    sessionStore: session,
  );
}

void main() {
  // -------------------------------------------------------------------------
  // JobsPageResult model
  // -------------------------------------------------------------------------

  group('JobsPageResult', () {
    test('hasMore is true when nextCursor is non-null', () {
      final result = JobsPageResult(
        jobs: [makeJobSummary()],
        nextCursor: 'http://api/jobs/?cursor=abc123',
      );
      expect(result.hasMore, isTrue);
    });

    test('hasMore is false when nextCursor is null', () {
      final result = JobsPageResult(jobs: [makeJobSummary()]);
      expect(result.hasMore, isFalse);
    });

    test('jobs list is preserved', () {
      final jobs = [makeJobSummary(id: 1), makeJobSummary(id: 2)];
      expect(JobsPageResult(jobs: jobs).jobs, equals(jobs));
    });
  });

  // -------------------------------------------------------------------------
  // TechnicianJobsController – cursor pagination
  // -------------------------------------------------------------------------

  group('TechnicianJobsController – infinite scroll', () {
    late FakeJobsRepository fakeRepo;
    late TechnicianJobsController controller;

    // Created fresh per test to prevent list aliasing across tests.
    late List<JobSummary> page1Jobs;
    late List<JobSummary> page2Jobs;
    const nextUrl = 'http://api/jobs/?cursor=page2token';

    setUp(() {
      fakeRepo = FakeJobsRepository();
      controller = _makeController(fakeRepo);
      controller.jobListScope = JobListScope.month;
      page1Jobs = [makeJobSummary(id: 1), makeJobSummary(id: 2)];
      page2Jobs = [makeJobSummary(id: 3), makeJobSummary(id: 4)];
    });

    tearDown(() => controller.dispose());

    test('reloadJobList stores first page and cursor', () async {
      fakeRepo.listJobsPageResult = Right(
        JobsPageResult(jobs: page1Jobs, nextCursor: nextUrl),
      );

      await controller.reloadJobList();

      expect(controller.visibleJobs, equals(page1Jobs));
      expect(controller.hasMore, isTrue);
      expect(controller.isLoadingMore, isFalse);
    });

    test('hasMore is false when server returns null nextCursor', () async {
      fakeRepo.listJobsPageResult = Right(
        JobsPageResult(jobs: page1Jobs),
      );

      await controller.reloadJobList();

      expect(controller.hasMore, isFalse);
    });

    test('loadMore appends next page and clears cursor', () async {
      fakeRepo.listJobsPageResult = Right(
        JobsPageResult(jobs: page1Jobs, nextCursor: nextUrl),
      );
      await controller.reloadJobList();

      fakeRepo.listJobsPageResult = Right(
        JobsPageResult(jobs: page2Jobs), // last page
      );
      await controller.loadMore();

      expect(controller.visibleJobs.length, equals(4));
      expect(
        controller.visibleJobs.map((j) => j.id),
        containsAll([1, 2, 3, 4]),
      );
      expect(controller.hasMore, isFalse);
    });

    test('loadMore is a no-op when hasMore is false', () async {
      fakeRepo.listJobsPageResult = Right(
        JobsPageResult(jobs: page1Jobs), // no cursor
      );
      await controller.reloadJobList();

      // If loadMore hit the repo it would return an error (null configured).
      fakeRepo.listJobsPageResult = null;
      await controller.loadMore();

      expect(controller.visibleJobs, equals(page1Jobs));
    });

    test('loadMore is a no-op for the day scope', () async {
      fakeRepo.listJobsForLocalCalendarDayResult = Right(page1Jobs);
      controller.jobListScope = JobListScope.day;
      await controller.reloadJobList();

      fakeRepo.listJobsPageResult = null; // would throw if called
      await controller.loadMore();

      expect(controller.hasMore, isFalse);
    });

    test('reloadJobList resets cursor before fresh load', () async {
      fakeRepo.listJobsPageResult = Right(
        JobsPageResult(jobs: page1Jobs, nextCursor: nextUrl),
      );
      await controller.reloadJobList();
      expect(controller.hasMore, isTrue);

      // Next reload returns a last page.
      fakeRepo.listJobsPageResult = Right(
        JobsPageResult(jobs: page1Jobs),
      );
      await controller.reloadJobList();

      expect(controller.hasMore, isFalse);
    });

    test('isLoadingMore flag is set synchronously before any await', () async {
      fakeRepo.listJobsPageResult = Right(
        JobsPageResult(jobs: page1Jobs, nextCursor: nextUrl),
      );
      await controller.reloadJobList();

      fakeRepo.listJobsPageResult = Right(
        JobsPageResult(jobs: page2Jobs),
      );

      // The flag must be visible to any code running synchronously
      // after loadMore() is called (before the first await).
      final firstLoad = controller.loadMore();
      expect(controller.isLoadingMore, isTrue);

      await firstLoad;
      expect(controller.isLoadingMore, isFalse);
      expect(controller.visibleJobs.length, equals(4));
    });

    test('loadMore with isLoadingMore=true exits without appending', () async {
      fakeRepo.listJobsPageResult = Right(
        JobsPageResult(jobs: page1Jobs, nextCursor: nextUrl),
      );
      await controller.reloadJobList();

      // Simulate an in-flight load by setting the guard directly.
      controller.isLoadingMore = true;

      // loadMore must exit without touching the repo.
      // Null result means it would fail if the repo were called.
      fakeRepo.listJobsPageResult = null;
      await controller.loadMore();

      // List must be unchanged.
      expect(controller.visibleJobs, equals(page1Jobs));
    });

    test('API failure in loadMore is silent and preserves existing list',
        () async {
      fakeRepo.listJobsPageResult = Right(
        JobsPageResult(jobs: page1Jobs, nextCursor: nextUrl),
      );
      await controller.reloadJobList();

      fakeRepo.listJobsPageResult = Left(AppFailure('network error'));
      await controller.loadMore();

      expect(controller.visibleJobs, equals(page1Jobs));
      expect(controller.isLoadingMore, isFalse);
    });
  });
}
