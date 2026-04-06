import 'dart:convert';

import 'package:fieldpulse/core/api/authorized_http.dart';
import 'package:http/http.dart' as http;
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/core/api/endpoints.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

/// Result of a single cursor-paginated jobs page.
class JobsPageResult {
  const JobsPageResult({required this.jobs, this.nextCursor});

  final List<JobSummary> jobs;

  /// Full DRF "next" URL to pass back as [listJobsPage]'s [nextUrl].
  /// `null` means there are no more pages.
  final String? nextCursor;

  bool get hasMore => nextCursor != null;
}

@lazySingleton
class JobsRepository {
  JobsRepository(this._http);

  final AuthorizedHttp _http;

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = Uri.parse('${AppConfigs.appBaseUrl}$path');
    if (query == null || query.isEmpty) return base;
    return base.replace(
      queryParameters: {...base.queryParameters, ...query},
    );
  }

  String _err(Map<String, dynamic> body) {
    final err = body['error'];
    if (err is Map<String, dynamic>) {
      return err['message']?.toString() ?? 'Request failed';
    }
    return body['detail']?.toString() ?? 'Request failed';
  }

  /// DRF often returns `detail`: "You do not have permission to perform this action."
  /// That refers to the HTTP request below, not a named in-app "action".
  String _requestFailedMessage(Uri uri, int statusCode, Map<String, dynamic>? body) {
    final detail = body != null ? _err(body) : 'Request failed';
    final q = uri.query.isEmpty ? '' : '?${uri.query}';
    return '$detail\n($statusCode ${uri.path}$q)';
  }

  /// Jobs with [scheduled_start] on this **device-local** calendar day.
  ///
  /// Uses `scheduled_from` / `scheduled_to` as UTC instants. The old
  /// `scheduled_date` + Django `__date` filter uses the server (UTC) calendar
  /// day, which misses jobs when local midnight maps to a different UTC date.
  Future<Either<AppFailure, List<JobSummary>>> listJobsForLocalCalendarDay({
    required DateTime dateOnlyLocal,
    String? status,
    int? assignedTechnicianId,
    int pageSize = 100,
  }) {
    final startLocal =
        DateTime(dateOnlyLocal.year, dateOnlyLocal.month, dateOnlyLocal.day);
    final endLocal = DateTime(
      dateOnlyLocal.year,
      dateOnlyLocal.month,
      dateOnlyLocal.day,
      23,
      59,
      59,
      999,
    );
    return listJobsInRange(
      scheduledFromIso: startLocal.toUtc().toIso8601String(),
      scheduledToIso: endLocal.toUtc().toIso8601String(),
      status: status,
      assignedTechnicianId: assignedTechnicianId,
      pageSize: pageSize,
    );
  }

  /// Parses `yyyy-MM-dd` as a **local** calendar day, then uses
  /// [listJobsForLocalCalendarDay].
  Future<Either<AppFailure, List<JobSummary>>> listJobsForDate({
    required String scheduledDateYyyyMmDd,
    String? status,
    int? assignedTechnicianId,
    int pageSize = 100,
  }) async {
    final parts = scheduledDateYyyyMmDd.split('-');
    if (parts.length != 3) {
      return Left(AppFailure('Invalid scheduled date'));
    }
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) {
      return Left(AppFailure('Invalid scheduled date'));
    }
    return listJobsForLocalCalendarDay(
      dateOnlyLocal: DateTime(y, m, d),
      status: status,
      assignedTechnicianId: assignedTechnicianId,
      pageSize: pageSize,
    );
  }

  Future<Either<AppFailure, List<JobSummary>>> listJobsInRange({
    required String scheduledFromIso,
    required String scheduledToIso,
    String? status,
    int? assignedTechnicianId,
    int pageSize = 100,
  }) async {
    try {
      final out = <JobSummary>[];
      Uri? nextUri = _uri(
        Endpoints.jobs,
        {
          'scheduled_from': scheduledFromIso,
          'scheduled_to': scheduledToIso,
          'page_size': '$pageSize',
          if (status != null && status.isNotEmpty) 'status': status,
          if (assignedTechnicianId != null)
            'assigned_technician_id': '$assignedTechnicianId',
        },
      );

      while (nextUri != null) {
        final response = await _http.get(nextUri);
        final body = jsonDecode(response.body);
        final decoded = body is Map<String, dynamic> ? body : null;
        if (response.statusCode != 200 || decoded == null) {
          return Left(
            AppFailure(
              _requestFailedMessage(
                nextUri,
                response.statusCode,
                decoded,
              ),
            ),
          );
        }
        final results = decoded['results'] as List<dynamic>? ?? [];
        for (final row in results) {
          if (row is Map<String, dynamic>) {
            out.add(JobSummary.fromJson(row));
          }
        }
        final next = decoded['next'];
        if (next == null || (next is String && next.isEmpty)) {
          break;
        }
        nextUri = Uri.parse(next as String);
      }
      return Right(out);
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  /// Fetches a single cursor-paginated page of jobs.
  ///
  /// Pass [nextUrl] from a previous [JobsPageResult.nextCursor] to advance.
  /// Omit [nextUrl] (or pass null) to start from the first page.
  Future<Either<AppFailure, JobsPageResult>> listJobsPage({
    required String scheduledFromIso,
    required String scheduledToIso,
    String? status,
    int? assignedTechnicianId,
    int pageSize = 20,
    String? nextUrl,
  }) async {
    try {
      final uri = nextUrl != null
          ? Uri.parse(nextUrl)
          : _uri(
              Endpoints.jobs,
              {
                'scheduled_from': scheduledFromIso,
                'scheduled_to': scheduledToIso,
                'page_size': '$pageSize',
                if (status != null && status.isNotEmpty) 'status': status,
                if (assignedTechnicianId != null)
                  'assigned_technician_id': '$assignedTechnicianId',
              },
            );

      final response = await _http.get(uri);
      final body = jsonDecode(response.body);
      final decoded = body is Map<String, dynamic> ? body : null;

      if (response.statusCode != 200 || decoded == null) {
        return Left(
          AppFailure(
            _requestFailedMessage(uri, response.statusCode, decoded),
          ),
        );
      }

      final results = decoded['results'] as List<dynamic>? ?? [];
      final jobs = results
          .whereType<Map<String, dynamic>>()
          .map(JobSummary.fromJson)
          .toList();

      final next = decoded['next'];
      final nextCursor =
          (next is String && next.isNotEmpty) ? next : null;

      return Right(JobsPageResult(jobs: jobs, nextCursor: nextCursor));
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, JobDetail>> getJob(int id) async {
    try {
      final response = await _http.get(_uri(Endpoints.jobDetail(id)));
      final body = jsonDecode(response.body);
      if (response.statusCode != 200 || body is! Map<String, dynamic>) {
        return Left(
          AppFailure(
            body is Map<String, dynamic> ? _err(body) : 'Failed to load job',
          ),
        );
      }
      return Right(JobDetail.fromJson(body));
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, JobDetail>> createJob(
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _http.post(
        _uri(Endpoints.jobs),
        body: jsonEncode(payload),
        headers: {'Content-Type': 'application/json'},
      );
      final body = jsonDecode(response.body);
      if (response.statusCode != 201 && response.statusCode != 200) {
        return Left(
          AppFailure(
            body is Map<String, dynamic> ? _err(body) : 'Failed to create job',
          ),
        );
      }
      if (body is! Map<String, dynamic>) {
        return Left(AppFailure('Invalid response'));
      }
      return Right(JobDetail.fromJson(body));
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, JobDetail>> updateJob(
    int id,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _http.put(
        _uri(Endpoints.jobDetail(id)),
        body: jsonEncode(payload),
        headers: {'Content-Type': 'application/json'},
      );
      final body = jsonDecode(response.body);
      if (response.statusCode != 200) {
        return Left(
          AppFailure(
            body is Map<String, dynamic> ? _err(body) : 'Failed to update job',
          ),
        );
      }
      if (body is! Map<String, dynamic>) {
        return Left(AppFailure('Invalid response'));
      }
      return Right(JobDetail.fromJson(body));
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  /// POST `/jobs/{id}/start/` — assigned technician: pending → in_progress (idempotent).
  ///
  /// [latitude] / [longitude] are the technician's current GPS fix.
  /// When [siteLatitude] / [siteLongitude] are set (the map pin), the API
  /// checks distance to that pin and ties it to the job record on the server.
  Future<Either<AppFailure, JobDetail>> startJob(
    int id, {
    required double latitude,
    required double longitude,
    double? siteLatitude,
    double? siteLongitude,
  }) async {
    try {
      final payload = <String, dynamic>{
        'latitude': latitude,
        'longitude': longitude,
        if (siteLatitude != null && siteLongitude != null) ...{
          'site_latitude': siteLatitude,
          'site_longitude': siteLongitude,
        },
      };
      final response = await _http.post(
        _uri(Endpoints.jobStart(id)),
        body: jsonEncode(payload),
        headers: {'Content-Type': 'application/json'},
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200) {
        return Left(
          AppFailure(
            decoded is Map<String, dynamic>
                ? _err(decoded)
                : 'Failed to start job',
          ),
        );
      }
      if (decoded is! Map<String, dynamic>) {
        return Left(AppFailure('Invalid response'));
      }
      return Right(JobDetail.fromJson(decoded));
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, JobDetail>> assignJob(
    int id,
    int technicianId,
  ) async {
    try {
      final response = await _http.post(
        _uri(Endpoints.jobAssign(id)),
        body: jsonEncode({'assigned_technician_id': technicianId}),
      );
      final body = jsonDecode(response.body);
      if (response.statusCode != 200) {
        return Left(
          AppFailure(
            body is Map<String, dynamic>
                ? _err(body)
                : 'Failed to reassign job',
          ),
        );
      }
      if (body is! Map<String, dynamic>) {
        return Left(AppFailure('Invalid response'));
      }
      return Right(JobDetail.fromJson(body));
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  /// GET `/jobs/{id}/checklist/` — `null` when no response exists yet.
  Future<Either<AppFailure, ChecklistResponseRef?>> getJobChecklist(int id) async {
    try {
      final response = await _http.get(_uri(Endpoints.jobChecklist(id)));
      final raw = response.body.trim();
      if (response.statusCode != 200) {
        final body = raw.isEmpty ? null : jsonDecode(raw);
        return Left(
          AppFailure(
            body is Map<String, dynamic> ? _err(body) : 'Failed to load checklist',
          ),
        );
      }
      if (raw.isEmpty || raw == 'null') {
        return const Right(null);
      }
      final body = jsonDecode(raw);
      if (body == null) return const Right(null);
      if (body is! Map<String, dynamic>) {
        return Left(AppFailure('Invalid checklist response'));
      }
      return Right(ChecklistResponseRef.fromJson(body));
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  /// POST `/jobs/{id}/checklist/` — save draft or submit (completes job when submitted).
  Future<Either<AppFailure, ChecklistResponseRef>> postJobChecklist({
    required int jobId,
    required Map<String, dynamic> fieldValues,
    required String status,
  }) async {
    try {
      final response = await _http.post(
        _uri(Endpoints.jobChecklist(jobId)),
        body: jsonEncode({'field_values': fieldValues, 'status': status}),
        headers: {'Content-Type': 'application/json'},
      );
      final body = jsonDecode(response.body);
      if (response.statusCode != 200 && response.statusCode != 201) {
        return Left(
          AppFailure(
            body is Map<String, dynamic> ? _err(body) : 'Failed to save checklist',
          ),
        );
      }
      if (body is! Map<String, dynamic>) {
        return Left(AppFailure('Invalid response'));
      }
      return Right(ChecklistResponseRef.fromJson(body));
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, Map<String, dynamic>>> uploadChecklistPhoto({
    required int jobId,
    required String fieldKey,
    required List<int> bytes,
    String filename = 'photo.jpg',
  }) async {
    return _uploadChecklistMedia(
      uri: _uri(Endpoints.uploadsPhoto),
      jobId: jobId,
      fieldKey: fieldKey,
      bytes: bytes,
      filename: filename,
    );
  }

  Future<Either<AppFailure, Map<String, dynamic>>> uploadChecklistSignature({
    required int jobId,
    required String fieldKey,
    required List<int> bytes,
    String filename = 'signature.png',
  }) async {
    return _uploadChecklistMedia(
      uri: _uri(Endpoints.uploadsSignature),
      jobId: jobId,
      fieldKey: fieldKey,
      bytes: bytes,
      filename: filename,
    );
  }

  Future<Either<AppFailure, Map<String, dynamic>>> _uploadChecklistMedia({
    required Uri uri,
    required int jobId,
    required String fieldKey,
    required List<int> bytes,
    required String filename,
  }) async {
    try {
      final file = http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: filename,
      );
      final req = http.MultipartRequest('POST', uri)
        ..fields['job_id'] = '$jobId'
        ..fields['field_key'] = fieldKey
        ..files.add(file);

      final response = await _http.sendMultipart(req);
      final raw = response.body;
      Map<String, dynamic>? bodyMap;
      try {
        if (raw.isNotEmpty) {
          final decoded = jsonDecode(raw);
          bodyMap = decoded is Map<String, dynamic> ? decoded : null;
        }
      } catch (_) {
        return Left(
          AppFailure(
            response.statusCode >= 500
                ? 'Upload storage is unavailable (e.g. MinIO bucket missing). '
                    'If you use Docker, restart so minio-init creates the bucket.'
                : 'Upload failed (${response.statusCode})',
          ),
        );
      }
      if (response.statusCode != 201 && response.statusCode != 200) {
        return Left(
          AppFailure(
            bodyMap != null ? _err(bodyMap) : 'Upload failed',
          ),
        );
      }
      if (bodyMap == null) {
        return Left(AppFailure('Invalid upload response'));
      }
      return Right(bodyMap);
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, Unit>> cancelJob(int id) async {
    try {
      final response = await _http.post(
        _uri(Endpoints.jobCancel(id)),
        body: '{}',
        headers: {'Content-Type': 'application/json'},
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to cancel job'));
      }
      return const Right(unit);
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }
}
