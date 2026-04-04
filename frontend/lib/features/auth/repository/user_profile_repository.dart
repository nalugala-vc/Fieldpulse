import 'dart:convert';

import 'package:fieldpulse/core/api/authorized_http.dart';
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/core/api/endpoints.dart';
import 'package:fieldpulse/core/api/token_keys.dart';
import 'package:fieldpulse/core/storage/secure_storage_service.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';
import 'package:fieldpulse/features/auth/models/auth_user.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class UserProfileRepository {
  UserProfileRepository(this._http, this._secure);

  final AuthorizedHttp _http;
  final SecureStorageService _secure;

  Uri _uri(String path) => Uri.parse('${AppConfigs.appBaseUrl}$path');

  String _err(Map<String, dynamic> body) {
    final err = body['error'];
    if (err is Map<String, dynamic>) {
      return err['message']?.toString() ?? 'Request failed';
    }
    return body['detail']?.toString() ?? 'Request failed';
  }

  /// Loads `/me` using stored tokens (e.g. after biometric unlock).
  Future<Either<AppFailure, AuthUser>> fetchCurrentUserProfile() async {
    final access = await _secure.read(TokenKeys.access);
    final refresh = await _secure.read(TokenKeys.refresh);
    if (access == null ||
        access.isEmpty ||
        refresh == null ||
        refresh.isEmpty) {
      return Left(AppFailure('Not signed in'));
    }
    try {
      final response = await _http.get(_uri(Endpoints.currentUser));
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to load profile'));
      }
      if (decoded is! Map<String, dynamic>) {
        return Left(AppFailure('Invalid profile response'));
      }
      return Right(
        AuthUser.fromMeJson(
          decoded,
          accessToken: access,
          refreshToken: refresh,
        ),
      );
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, AuthUser>> updateProfile({
    required String firstName,
    required String lastName,
    required String email,
  }) async {
    final access = await _secure.read(TokenKeys.access);
    final refresh = await _secure.read(TokenKeys.refresh);
    if (access == null ||
        access.isEmpty ||
        refresh == null ||
        refresh.isEmpty) {
      return Left(AppFailure('Not signed in'));
    }
    try {
      final response = await _http.patch(
        _uri(Endpoints.currentUser),
        body: jsonEncode({
          'first_name': firstName.trim(),
          'last_name': lastName.trim(),
          'email': email.trim().toLowerCase(),
        }),
        headers: {'Content-Type': 'application/json'},
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to update profile'));
      }
      if (decoded is! Map<String, dynamic>) {
        return Left(AppFailure('Invalid profile response'));
      }
      return Right(
        AuthUser.fromMeJson(
          decoded,
          accessToken: access,
          refreshToken: refresh,
        ),
      );
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<Either<AppFailure, Unit>> changePassword({
    required String oldPassword,
    required String newPassword,
    required String newPasswordConfirm,
  }) async {
    try {
      final response = await _http.post(
        _uri(Endpoints.passwordChange),
        body: jsonEncode({
          'old_password': oldPassword,
          'new_password': newPassword,
          'new_password_confirm': newPasswordConfirm,
        }),
        headers: {'Content-Type': 'application/json'},
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode != 200) {
        if (decoded is Map<String, dynamic>) {
          return Left(AppFailure(_err(decoded)));
        }
        return Left(AppFailure('Failed to change password'));
      }
      return const Right(unit);
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }
}
