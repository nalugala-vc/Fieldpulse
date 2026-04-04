import 'dart:convert';

import 'package:fieldpulse/core/api/authorized_http.dart';
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/core/api/endpoints.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';
import 'package:fieldpulse/features/managers/jobs/models/checklist_schema_model.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_model.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_overview_model.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class ManagerCatalogRepository {
  ManagerCatalogRepository(this._http);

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

  Future<Either<AppFailure, List<TechnicianModel>>> listTechnicians({
    int pageSize = 100,
  }) async {
    try {
      final out = <TechnicianModel>[];
      Uri? nextUri = _uri(Endpoints.technicians, {'page_size': '$pageSize'});

      while (nextUri != null) {
        final response = await _http.get(nextUri);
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

  List<dynamic> _decodedRows(dynamic decoded) {
    if (decoded is List<dynamic>) return decoded;
    if (decoded is Map<String, dynamic>) {
      final r = decoded['results'];
      if (r is List<dynamic>) return r;
    }
    return const [];
  }

  Future<Either<AppFailure, List<TechnicianOverviewModel>>>
      listTechnicianOverview() async {
    try {
      final response = await _http.get(_uri(Endpoints.techniciansOverview));
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to load team overview'));
      }
      final rows = _decodedRows(decoded);
      final out = <TechnicianOverviewModel>[];
      for (final row in rows) {
        if (row is Map<String, dynamic>) {
          out.add(TechnicianOverviewModel.fromJson(row));
        }
      }
      return right<AppFailure, List<TechnicianOverviewModel>>(out);
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, List<ChecklistSchemaModel>>>
      listChecklistSchemas() async {
    try {
      final response = await _http.get(_uri(Endpoints.checklistSchemas));
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to load schemas'));
      }
      final rows = _decodedRows(decoded);
      final out = <ChecklistSchemaModel>[];
      for (final row in rows) {
        if (row is Map<String, dynamic>) {
          out.add(ChecklistSchemaModel.fromJson(row));
        }
      }
      return right<AppFailure, List<ChecklistSchemaModel>>(out);
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  /// POST /schemas — create next version for [jobType].
  Future<Either<AppFailure, ChecklistSchemaModel>> createChecklistSchema({
    required String jobType,
    required List<Map<String, dynamic>> fields,
  }) async {
    try {
      final response = await _http.post(
        _uri(Endpoints.checklistSchemas),
        body: jsonEncode({
          'job_type': jobType,
          'fields': fields,
        }),
        headers: {'Content-Type': 'application/json'},
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 201 && response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to create schema'));
      }
      if (decoded is! Map<String, dynamic>) {
        return Left(AppFailure('Invalid schema response'));
      }
      return right<AppFailure, ChecklistSchemaModel>(
        ChecklistSchemaModel.fromJson(decoded),
      );
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  /// PUT /schemas/{id} — new version with updated [fields] (does not mutate existing row).
  Future<Either<AppFailure, ChecklistSchemaModel>> forkChecklistSchemaVersion({
    required int schemaId,
    required List<Map<String, dynamic>> fields,
  }) async {
    try {
      final response = await _http.put(
        _uri(Endpoints.checklistSchemaDetail(schemaId)),
        body: jsonEncode({'fields': fields}),
        headers: {'Content-Type': 'application/json'},
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 201 && response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to save schema version'));
      }
      if (decoded is! Map<String, dynamic>) {
        return Left(AppFailure('Invalid schema response'));
      }
      return right<AppFailure, ChecklistSchemaModel>(
        ChecklistSchemaModel.fromJson(decoded),
      );
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }
}
