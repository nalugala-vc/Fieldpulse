import 'dart:convert';

import 'package:fieldpulse/core/api/api_headers_provider.dart';
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/core/api/endpoints.dart';
import 'package:fieldpulse/core/network/connectivity_service.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';
import 'package:fieldpulse/features/managers/jobs/models/job_models.dart';
import 'package:fpdart/fpdart.dart';
import 'package:http/http.dart' as http;
import 'package:injectable/injectable.dart';

/// Manager job API. Uses [get_it] + [ApiHeadersProvider] (Bearer token from
/// secure storage) and checks [ConnectivityService] before network calls.
@lazySingleton
class JobsRepository {
  JobsRepository(this._headers, this._connectivity);

  final ApiHeadersProvider _headers;
  final ConnectivityService _connectivity;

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
    int pageSize = 100,
  }) async {
    if (!await _connectivity.hasConnection) {
      return Left(AppFailure('No internet connection.'));
    }
    try {
      final headers = await _headers.authorizedHeaders();
      final out = <JobSummary>[];
      Uri? nextUri = _uri(
        Endpoints.jobs,
        {
          'scheduled_date': scheduledDateYyyyMmDd,
          'page_size': '$pageSize',
          if (status != null && status.isNotEmpty) 'status': status,
        },
      );

      while (nextUri != null) {
        final response = await http
            .get(nextUri, headers: headers)
            .timeout(Duration(seconds: AppConfigs.timeoutDuration));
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

  /// Jobs with `scheduled_start` in `[fromInclusive, toInclusive]` (ISO strings for API).
  Future<Either<AppFailure, List<JobSummary>>> listJobsInRange({
    required String scheduledFromIso,
    required String scheduledToIso,
    String? status,
    int pageSize = 100,
  }) async {
    if (!await _connectivity.hasConnection) {
      return Left(AppFailure('No internet connection.'));
    }
    try {
      final headers = await _headers.authorizedHeaders();
      final out = <JobSummary>[];
      Uri? nextUri = _uri(
        Endpoints.jobs,
        {
          'scheduled_from': scheduledFromIso,
          'scheduled_to': scheduledToIso,
          'page_size': '$pageSize',
          if (status != null && status.isNotEmpty) 'status': status,
        },
      );

      while (nextUri != null) {
        final response = await http
            .get(nextUri, headers: headers)
            .timeout(Duration(seconds: AppConfigs.timeoutDuration));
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
    if (!await _connectivity.hasConnection) {
      return Left(AppFailure('No internet connection.'));
    }
    try {
      final response = await http
          .get(
            _uri(Endpoints.jobDetail(id)),
            headers: await _headers.authorizedHeaders(),
          )
          .timeout(Duration(seconds: AppConfigs.timeoutDuration));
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
    if (!await _connectivity.hasConnection) {
      return Left(AppFailure('No internet connection.'));
    }
    try {
      final response = await http
          .post(
            _uri(Endpoints.jobs),
            headers: await _headers.authorizedHeaders(),
            body: jsonEncode(payload),
          )
          .timeout(Duration(seconds: AppConfigs.timeoutDuration));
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
    if (!await _connectivity.hasConnection) {
      return Left(AppFailure('No internet connection.'));
    }
    try {
      final response = await http
          .put(
            _uri(Endpoints.jobDetail(id)),
            headers: await _headers.authorizedHeaders(),
            body: jsonEncode(payload),
          )
          .timeout(Duration(seconds: AppConfigs.timeoutDuration));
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
    if (!await _connectivity.hasConnection) {
      return Left(AppFailure('No internet connection.'));
    }
    try {
      final response = await http
          .post(
            _uri(Endpoints.jobAssign(id)),
            headers: await _headers.authorizedHeaders(),
            body: jsonEncode({'assigned_technician_id': technicianId}),
          )
          .timeout(Duration(seconds: AppConfigs.timeoutDuration));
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
}
