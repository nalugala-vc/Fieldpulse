import 'dart:convert';

import 'package:fieldpulse/core/api/authorized_http.dart';
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/core/api/endpoints.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_model.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_overview_model.dart';
import 'package:fieldpulse/features/managers/team/models/team_invitation_result.dart';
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

  Future<Either<AppFailure, TeamInvitationResult>> createInvitation({
    required String email,
    String? firstName,
    String? lastName,
  }) async {
    try {
      final body = <String, dynamic>{
        'email': email.trim(),
        if (firstName != null && firstName.isNotEmpty) 'first_name': firstName,
        if (lastName != null && lastName.isNotEmpty) 'last_name': lastName,
      };
      final response = await _http.post(
        _uri(Endpoints.invitations),
        body: jsonEncode(body),
        headers: {'Content-Type': 'application/json'},
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 201 && response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to create invitation'));
      }
      if (decoded is! Map<String, dynamic>) {
        return Left(AppFailure('Invalid invitation response'));
      }
      return Right(TeamInvitationResult.fromJson(decoded));
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, TechnicianModel>> updateTechnician(
    int id, {
    required String firstName,
    required String lastName,
    required String phoneNumber,
  }) async {
    try {
      final response = await _http.patch(
        _uri(Endpoints.technicianDetail(id)),
        body: jsonEncode({
          'first_name': firstName.trim(),
          'last_name': lastName.trim(),
          'phone_number': phoneNumber.trim(),
        }),
        headers: {'Content-Type': 'application/json'},
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to update team member'));
      }
      if (decoded is! Map<String, dynamic>) {
        return Left(AppFailure('Invalid response'));
      }
      return Right(TechnicianModel.fromJson(decoded));
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, TechnicianModel>> suspendTechnician(int id) async {
    try {
      final response = await _http.post(
        _uri(Endpoints.technicianSuspend(id)),
        body: '{}',
        headers: {'Content-Type': 'application/json'},
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to suspend team member'));
      }
      if (decoded is! Map<String, dynamic>) {
        return Left(AppFailure('Invalid response'));
      }
      return Right(TechnicianModel.fromJson(decoded));
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, TechnicianModel>> activateTechnician(int id) async {
    try {
      final response = await _http.post(
        _uri(Endpoints.technicianActivate(id)),
        body: '{}',
        headers: {'Content-Type': 'application/json'},
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to activate team member'));
      }
      if (decoded is! Map<String, dynamic>) {
        return Left(AppFailure('Invalid response'));
      }
      return Right(TechnicianModel.fromJson(decoded));
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }
}
