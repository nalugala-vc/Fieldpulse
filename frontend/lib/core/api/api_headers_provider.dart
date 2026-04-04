import 'package:fieldpulse/core/api/token_keys.dart';
import 'package:fieldpulse/core/storage/secure_storage_service.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class ApiHeadersProvider {
  ApiHeadersProvider(this._secure);

  final SecureStorageService _secure;

  static const Map<String, String> _json = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  Map<String, String> jsonHeaders() => Map<String, String>.from(_json);

  Future<Map<String, String>> authorizedHeaders() async {
    final raw = await _secure.read(TokenKeys.access);
    final token = raw?.trim();
    final headers = jsonHeaders();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }
}
