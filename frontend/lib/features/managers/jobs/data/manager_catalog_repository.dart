import 'dart:convert';

import 'package:fieldpulse/core/api/api_headers_provider.dart';
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/core/api/endpoints.dart';
import 'package:fieldpulse/core/network/connectivity_service.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';
import 'package:fieldpulse/features/managers/jobs/models/checklist_schema_model.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_model.dart';
import 'package:fpdart/fpdart.dart';
import 'package:http/http.dart' as http;
import 'package:injectable/injectable.dart';

/// Technicians + checklist schemas for manager UI. Registered in GetIt; uses
/// authorized headers and connectivity the same way as [JobsRepository].
@lazySingleton
class ManagerCatalogRepository {
  ManagerCatalogRepository(this._headers, this._connectivity);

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

  Future<Either<AppFailure, List<TechnicianModel>>> listTechnicians({
    int pageSize = 100,
  }) async {
    if (!await _connectivity.hasConnection) {
      return Left(AppFailure('No internet connection.'));
    }
    try {
      final headers = await _headers.authorizedHeaders();
      final out = <TechnicianModel>[];
      Uri? nextUri = _uri(Endpoints.technicians, {'page_size': '$pageSize'});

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
                  : 'Failed to load team',
            ),
          );
        }
        final results = body['results'] as List<dynamic>? ?? [];
        for (final row in results) {
          if (row is Map<String, dynamic>) {
            out.add(TechnicianModel.fromJson(row));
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

  Future<Either<AppFailure, List<ChecklistSchemaModel>>>
      listChecklistSchemas() async {
    if (!await _connectivity.hasConnection) {
      return Left(AppFailure('No internet connection.'));
    }
    try {
      final response = await http
          .get(
            _uri(Endpoints.checklistSchemas),
            headers: await _headers.authorizedHeaders(),
          )
          .timeout(Duration(seconds: AppConfigs.timeoutDuration));
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to load schemas'));
      }
      final list = decoded as List<dynamic>;
      return Right(
        list
            .whereType<Map<String, dynamic>>()
            .map(ChecklistSchemaModel.fromJson)
            .toList(),
      );
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }
}
