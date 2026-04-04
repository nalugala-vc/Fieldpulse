import 'package:fieldpulse/core/api/api_headers_provider.dart';
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/features/auth/repository/auth_repository.dart';
import 'package:http/http.dart' as http;
import 'package:injectable/injectable.dart';

/// Wraps authenticated [http] calls: on 401, refreshes the access token once and retries.
@lazySingleton
class AuthorizedHttp {
  AuthorizedHttp(this._headers, this._auth);

  final ApiHeadersProvider _headers;
  final AuthRepository _auth;

  Future<http.Response> get(Uri url) => _withRefresh((h) => http.get(url, headers: h));

  Future<http.Response> post(
    Uri url, {
    Object? body,
    Map<String, String>? headers,
  }) =>
      _withRefresh(
        (h) => http.post(url, headers: {...h, ...?headers}, body: body),
      );

  Future<http.Response> put(
    Uri url, {
    Object? body,
    Map<String, String>? headers,
  }) =>
      _withRefresh(
        (h) => http.put(url, headers: {...h, ...?headers}, body: body),
      );

  Future<http.Response> patch(
    Uri url, {
    Object? body,
    Map<String, String>? headers,
  }) =>
      _withRefresh(
        (h) => http.patch(url, headers: {...h, ...?headers}, body: body),
      );

  Future<http.Response> delete(
    Uri url, {
    Map<String, String>? headers,
  }) =>
      _withRefresh(
        (h) => http.delete(url, headers: {...h, ...?headers}),
      );

  /// Multipart POST (e.g. checklist photo/signature). Omits JSON Content-Type so
  /// the boundary is set by [request].
  Future<http.Response> sendMultipart(http.MultipartRequest request) async {
    Future<http.Response> attempt() async {
      final auth = await _headers.authorizedHeaders();
      auth.remove('Content-Type');
      request.headers.addAll(auth);
      final streamed = await request
          .send()
          .timeout(Duration(seconds: AppConfigs.timeoutDuration * 3));
      return http.Response.fromStream(streamed);
    }

    var response = await attempt();
    if (response.statusCode != 401) return response;

    final refreshed = await _auth.refreshAccessToken();
    if (refreshed.isLeft()) return response;

    return attempt();
  }

  Future<http.Response> _withRefresh(
    Future<http.Response> Function(Map<String, String> h) send,
  ) async {
    Future<http.Response> once() async {
      final merged = await _headers.authorizedHeaders();
      return send(merged).timeout(Duration(seconds: AppConfigs.timeoutDuration));
    }

    var response = await once();
    if (response.statusCode != 401) return response;

    final refreshed = await _auth.refreshAccessToken();
    if (refreshed.isLeft()) return response;

    return once();
  }
}
