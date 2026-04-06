import 'package:fpdart/fpdart.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';

/// Manual fake for [JobsRepository].
///
/// All methods default to returning [AppFailure] so tests only need to
/// configure the calls they actually exercise.  Call history is recorded in
/// [startJobCalls] and [postJobChecklistCalls].
class FakeJobsRepository implements JobsRepository {
  // ── Configurable responses ──────────────────────────────────────────────────

  Either<AppFailure, JobDetail>? startJobResult;
  Either<AppFailure, JobDetail>? getJobResult;
  Either<AppFailure, ChecklistResponseRef>? postJobChecklistResult;
  Either<AppFailure, JobsPageResult>? listJobsPageResult;
  Either<AppFailure, List<JobSummary>>? listJobsForLocalCalendarDayResult;

  // ── Call history ────────────────────────────────────────────────────────────

  final List<({int jobId, double lat, double lng})> startJobCalls = [];
  final List<({int jobId, Map<String, dynamic> fieldValues, String status})>
      postJobChecklistCalls = [];
  final List<int> getJobCalls = [];

  // ── Implemented stubs ───────────────────────────────────────────────────────

  @override
  Future<Either<AppFailure, JobDetail>> startJob(
    int id, {
    required double latitude,
    required double longitude,
    double? siteLatitude,
    double? siteLongitude,
  }) async {
    startJobCalls.add((jobId: id, lat: latitude, lng: longitude));
    return startJobResult ?? Left(AppFailure('startJob not configured'));
  }

  @override
  Future<Either<AppFailure, JobDetail>> getJob(int id) async {
    getJobCalls.add(id);
    return getJobResult ?? Left(AppFailure('getJob not configured'));
  }

  @override
  Future<Either<AppFailure, ChecklistResponseRef>> postJobChecklist({
    required int jobId,
    required Map<String, dynamic> fieldValues,
    required String status,
  }) async {
    postJobChecklistCalls
        .add((jobId: jobId, fieldValues: fieldValues, status: status));
    return postJobChecklistResult ??
        Left(AppFailure('postJobChecklist not configured'));
  }

  // ── Unused methods — throw to catch accidental calls ───────────────────────

  @override
  Future<Either<AppFailure, List<JobSummary>>> listJobsForLocalCalendarDay({
    required DateTime dateOnlyLocal,
    String? status,
    int? assignedTechnicianId,
    int pageSize = 100,
  }) async =>
      listJobsForLocalCalendarDayResult ??
      Left(AppFailure('listJobsForLocalCalendarDay not configured'));

  @override
  Future<Either<AppFailure, List<JobSummary>>> listJobsForDate({
    required String scheduledDateYyyyMmDd,
    String? status,
    int? assignedTechnicianId,
    int pageSize = 100,
  }) =>
      throw UnimplementedError('listJobsForDate not stubbed');

  @override
  Future<Either<AppFailure, List<JobSummary>>> listJobsInRange({
    required String scheduledFromIso,
    required String scheduledToIso,
    String? status,
    int? assignedTechnicianId,
    int pageSize = 100,
  }) =>
      throw UnimplementedError('listJobsInRange not stubbed');

  @override
  Future<Either<AppFailure, JobsPageResult>> listJobsPage({
    required String scheduledFromIso,
    required String scheduledToIso,
    String? status,
    int? assignedTechnicianId,
    int pageSize = 20,
    String? nextUrl,
  }) async =>
      listJobsPageResult ??
      Left(AppFailure('listJobsPage not configured'));

  @override
  Future<Either<AppFailure, JobDetail>> createJob(
          Map<String, dynamic> payload) =>
      throw UnimplementedError('createJob not stubbed');

  @override
  Future<Either<AppFailure, JobDetail>> updateJob(
          int id, Map<String, dynamic> payload) =>
      throw UnimplementedError('updateJob not stubbed');

  @override
  Future<Either<AppFailure, JobDetail>> assignJob(
          int id, int technicianId) =>
      throw UnimplementedError('assignJob not stubbed');

  @override
  Future<Either<AppFailure, Unit>> cancelJob(int id) =>
      throw UnimplementedError('cancelJob not stubbed');

  @override
  Future<Either<AppFailure, ChecklistResponseRef?>> getJobChecklist(int id) =>
      throw UnimplementedError('getJobChecklist not stubbed');

  @override
  Future<Either<AppFailure, Map<String, dynamic>>> uploadChecklistPhoto({
    required int jobId,
    required String fieldKey,
    required List<int> bytes,
    String filename = 'photo.jpg',
  }) =>
      throw UnimplementedError('uploadChecklistPhoto not stubbed');

  @override
  Future<Either<AppFailure, Map<String, dynamic>>> uploadChecklistSignature({
    required int jobId,
    required String fieldKey,
    required List<int> bytes,
    String filename = 'signature.png',
  }) =>
      throw UnimplementedError('uploadChecklistSignature not stubbed');
}
