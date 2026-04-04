import 'dart:convert';
import 'dart:developer' as developer;

import 'package:fieldpulse/core/api/authorized_http.dart';
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/core/api/endpoints.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';
import 'package:fieldpulse/features/managers/jobs/models/checklist_schema_model.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class ChecklistSchemasRepository {
  ChecklistSchemasRepository(this._http);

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

  List<dynamic> _decodedRows(dynamic decoded) {
    if (decoded is List<dynamic>) return decoded;
    if (decoded is Map<String, dynamic>) {
      final r = decoded['results'];
      if (r is List<dynamic>) return r;
    }
    return const [];
  }

  Future<Either<AppFailure, List<ChecklistSchemaModel>>> listSchemas() async {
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

  void _logSchemaFailure(
    String op,
    Object e,
    StackTrace st, {
    int? statusCode,
    String? bodyPreview,
    Object? decoded,
  }) {
    developer.log(
      'ChecklistSchemasRepository.$op failed: $e',
      name: 'fieldpulse.schemas',
      error: e,
      stackTrace: st,
    );
    if (statusCode != null) {
      developer.log('HTTP status: $statusCode', name: 'fieldpulse.schemas');
    }
    if (bodyPreview != null) {
      developer.log(
        'Response body (preview): $bodyPreview',
        name: 'fieldpulse.schemas',
      );
    }
    if (decoded != null) {
      developer.log('Decoded JSON: $decoded', name: 'fieldpulse.schemas');
    }
  }

  Future<Either<AppFailure, ChecklistSchemaModel>> createSchema({
    required String jobType,
    required List<Map<String, dynamic>> fields,
  }) async {
    try {
      final uri = _uri(Endpoints.checklistSchemas);
      final payload = {'job_type': jobType, 'fields': fields};
      developer.log(
        'POST $uri job_type="$jobType" fields=${fields.length} item(s)',
        name: 'fieldpulse.schemas',
      );
      final response = await _http.post(
        uri,
        body: jsonEncode(payload),
        headers: {'Content-Type': 'application/json'},
      );
      final body = response.body;
      final decoded = jsonDecode(body);
      if (response.statusCode != 201 && response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to create schema'));
      }
      if (decoded is! Map<String, dynamic>) {
        _logSchemaFailure(
          'createSchema',
          StateError('Expected JSON object in success response'),
          StackTrace.current,
          statusCode: response.statusCode,
          bodyPreview: body.length > 800 ? '${body.substring(0, 800)}…' : body,
          decoded: decoded,
        );
        return Left(AppFailure('Invalid schema response'));
      }
      try {
        return right<AppFailure, ChecklistSchemaModel>(
          ChecklistSchemaModel.fromJson(decoded),
        );
      } catch (e, st) {
        _logSchemaFailure(
          'createSchema (parse)',
          e,
          st,
          statusCode: response.statusCode,
          bodyPreview: body.length > 800 ? '${body.substring(0, 800)}…' : body,
          decoded: decoded,
        );
        return Left(
          AppFailure(
            'Could not read created schema from server. '
            'Check debug console (fieldpulse.schemas). ${e.toString()}',
          ),
        );
      }
    } catch (e, st) {
      _logSchemaFailure('createSchema', e, st);
      return Left(AppFailure(e.toString()));
    }
  }

  /// PUT /schemas/{id} — new row, same job_type, next version.
  Future<Either<AppFailure, ChecklistSchemaModel>> forkNewVersion({
    required int schemaId,
    required List<Map<String, dynamic>> fields,
  }) async {
    try {
      final uri = _uri(Endpoints.checklistSchemaDetail(schemaId));
      developer.log(
        'PUT $uri fields=${fields.length} item(s)',
        name: 'fieldpulse.schemas',
      );
      final response = await _http.put(
        uri,
        body: jsonEncode({'fields': fields}),
        headers: {'Content-Type': 'application/json'},
      );
      final body = response.body;
      final decoded = jsonDecode(body);
      if (response.statusCode != 201 && response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to save schema version'));
      }
      if (decoded is! Map<String, dynamic>) {
        _logSchemaFailure(
          'forkNewVersion',
          StateError('Expected JSON object in success response'),
          StackTrace.current,
          statusCode: response.statusCode,
          bodyPreview: body.length > 800 ? '${body.substring(0, 800)}…' : body,
          decoded: decoded,
        );
        return Left(AppFailure('Invalid schema response'));
      }
      try {
        return right<AppFailure, ChecklistSchemaModel>(
          ChecklistSchemaModel.fromJson(decoded),
        );
      } catch (e, st) {
        _logSchemaFailure(
          'forkNewVersion (parse)',
          e,
          st,
          statusCode: response.statusCode,
          bodyPreview: body.length > 800 ? '${body.substring(0, 800)}…' : body,
          decoded: decoded,
        );
        return Left(
          AppFailure(
            'Could not read saved schema from server. '
            'Check debug console (fieldpulse.schemas). ${e.toString()}',
          ),
        );
      }
    } catch (e, st) {
      _logSchemaFailure('forkNewVersion', e, st);
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, Unit>> deleteSchema(int id) async {
    try {
      final uri = _uri(Endpoints.checklistSchemaDetail(id));
      developer.log('DELETE $uri', name: 'fieldpulse.schemas');
      final response = await _http.delete(uri);
      if (response.statusCode == 204) {
        return const Right(unit);
      }
      Map<String, dynamic>? decoded;
      if (response.body.isNotEmpty) {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      }
      if (decoded != null) {
        return Left(AppFailure(_err(decoded)));
      }
      return Left(
        AppFailure(
          response.statusCode == 404
              ? 'Schema not found'
              : 'Failed to delete schema (HTTP ${response.statusCode})',
        ),
      );
    } catch (e, st) {
      _logSchemaFailure('deleteSchema', e, st);
      return Left(AppFailure(e.toString()));
    }
  }
}
