import 'dart:convert';

import 'package:fieldpulse/core/api/api_headers_provider.dart';
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/core/api/endpoints.dart';
import 'package:fieldpulse/core/api/token_keys.dart';
import 'package:fieldpulse/core/network/connectivity_service.dart';
import 'package:fieldpulse/core/session/session_store.dart';
import 'package:fieldpulse/core/storage/secure_storage_service.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';
import 'package:fieldpulse/features/auth/models/auth_user.dart';
import 'package:flutter/foundation.dart';
import 'package:fpdart/fpdart.dart';
import 'package:http/http.dart' as http;
import 'package:injectable/injectable.dart';

/// Auth + session: [ConnectivityService] gate, tokens in [SecureStorageService],
/// JSON headers via [ApiHeadersProvider], in-memory user in [SessionStore].
@lazySingleton
class AuthRepository {
  AuthRepository(
    this._headers,
    this._secure,
    this._connectivity,
    this._sessionStore,
  );

  final ApiHeadersProvider _headers;
  final SecureStorageService _secure;
  final ConnectivityService _connectivity;
  final SessionStore _sessionStore;

  Uri _uri(String path) => Uri.parse('${AppConfigs.appBaseUrl}$path');

  String _extractErrorMessage(dynamic body) {
    if (body is! Map<String, dynamic>) {
      return 'Something went wrong';
    }
    final err = body['error'];
    if (err is Map<String, dynamic>) {
      return err['message']?.toString() ?? 'Request failed';
    }
    if (body['detail'] != null) {
      return body['detail'].toString();
    }
    return 'Something went wrong';
  }

  // ==================== LOGIN ====================
  Future<Either<AppFailure, AuthUser>> login({
    required String email,
    required String password,
  }) async {
    if (!await _connectivity.hasConnection) {
      return Left(AppFailure('No internet connection.'));
    }

    final body = jsonEncode({
      'email': email.trim().toLowerCase(),
      'password': password,
    });
    try {
      final response = await http
          .post(
            _uri(Endpoints.login),
            headers: _headers.jsonHeaders(),
            body: body,
          )
          .timeout(Duration(seconds: AppConfigs.timeoutDuration));

      Map<String, dynamic> resBodyMap;
      try {
        resBodyMap = jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {
        return Left(
          AppFailure(
            response.body.isNotEmpty
                ? response.body
                : 'Invalid server response',
          ),
        );
      }

      if (kDebugMode) {
        debugPrint('login response: $resBodyMap');
      }

      if (response.statusCode != 200 && response.statusCode != 201) {
        return Left(AppFailure(_extractErrorMessage(resBodyMap)));
      }

      final user = AuthUser.fromLoginJson(resBodyMap);
      await _persistSession(user);
      _sessionStore.setUser(user);
      return Right(user);
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  Future<void> _persistSession(AuthUser user) async {
    await _secure.write(TokenKeys.access, user.accessToken);
    await _secure.write(TokenKeys.refresh, user.refreshToken);
  }

  // ==================== REFRESH TOKEN ====================
  Future<Either<AppFailure, String>> refreshAccessToken() async {
    if (!await _connectivity.hasConnection) {
      return Left(AppFailure('No internet connection.'));
    }
    final refresh = await _secure.read(TokenKeys.refresh);
    if (refresh == null || refresh.isEmpty) {
      return Left(AppFailure('No refresh token.'));
    }
    try {
      final response = await http
          .post(
            _uri(Endpoints.refresh),
            headers: _headers.jsonHeaders(),
            body: jsonEncode({'refresh': refresh}),
          )
          .timeout(Duration(seconds: AppConfigs.timeoutDuration));

      final resBodyMap = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        return Left(AppFailure(_extractErrorMessage(resBodyMap)));
      }
      final access = resBodyMap['access'] as String;
      await _secure.write(TokenKeys.access, access);
      if (resBodyMap['refresh'] != null) {
        await _secure.write(
          TokenKeys.refresh,
          resBodyMap['refresh'] as String,
        );
      }
      return Right(access);
    } catch (e) {
      return Left(AppFailure(e.toString()));
    }
  }

  // ==================== LOGOUT ====================
  Future<Either<AppFailure, Unit>> logout() async {
    final refresh = await _secure.read(TokenKeys.refresh);
    if (refresh != null && refresh.isNotEmpty) {
      try {
        await http
            .post(
              _uri(Endpoints.logout),
              headers: _headers.jsonHeaders(),
              body: jsonEncode({'refresh': refresh}),
            )
            .timeout(Duration(seconds: AppConfigs.timeoutDuration));
      } catch (_) {
        // Clear local session even if server is unreachable
      }
    }
    await clearLocalSession();
    _sessionStore.clear();
    return const Right(unit);
  }

  Future<void> clearLocalSession() async {
    await _secure.delete(TokenKeys.access);
    await _secure.delete(TokenKeys.refresh);
    _sessionStore.clear();
  }

  Future<bool> get hasLocalSession async {
    final a = await _secure.read(TokenKeys.access);
    return a != null && a.isNotEmpty;
  }
}
