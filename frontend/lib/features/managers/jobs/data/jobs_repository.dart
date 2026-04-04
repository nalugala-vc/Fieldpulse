import 'dart:convert';

import 'package:fieldpulse/core/api/authorized_http.dart';
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/core/api/endpoints.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';
import 'package:fieldpulse/features/managers/jobs/models/job_models.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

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

  Future<Either<AppFailure, List<JobSummary>>> listJobsForDate({
    required String scheduledDateYyyyMmDd,
    String? status,
    int? assignedTechnicianId,
    int pageSize = 100,
  }) async {
    try {
      final out = <JobSummary>[];
      Uri? nextUri = _uri(
        Endpoints.jobs,
        {
          'scheduled_date': scheduledDateYyyyMmDd,
          'page_size': '$pageSize',
          if (status != null && status.isNotEmpty) 'status': status,
          if (assignedTechnicianId != null)
            'assigned_technician_id': '$assignedTechnicianId',
        },
      );

      while (nextUri != null) {
        final response = await _http.get(nextUri);
        final body = jsonDecode(response.body);
        if (response.statusCode != 200 || body is! Map<String, dynamic>) {
          return Left(
            AppFailure(
              body is Map<String, dynamic>
                  ? _err(body)
                  : 'Failed to load jobs',
            ),
          );
        }
        final results = body['results'] as List<dynamic>? ?? [];
        for (final row in results) {
          if (row is Map<String, dynamic>) {
            out.add(JobSummary.fromJson(row));
          }
        }
        final next = body['next'];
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
        if (response.statusCode != 200 || body is! Map<String, dynamic>) {
          return Left(
            AppFailure(
              body is Map<String, dynamic>
                  ? _err(body)
                  : 'Failed to load jobs',
            ),
          );
        }
        final results = body['results'] as List<dynamic>? ?? [];
        for (final row in results) {
          if (row is Map<String, dynamic>) {
            out.add(JobSummary.fromJson(row));
          }
        }
        final next = body['next'];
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
