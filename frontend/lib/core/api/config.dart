import 'package:flutter/foundation.dart';

class AppConfigs {
  /// Override with `--dart-define=API_BASE_URL=https://api.example.com`
  static const String _fromEnv = String.fromEnvironment('API_BASE_URL');

  /// Default: Android emulator → `10.0.2.2`, iOS simulator/desktop → `127.0.0.1`.
  ///
  /// **Physical iPhone/iPad:** `127.0.0.1` is the device itself, not your Mac, so
  /// login will fail with "Connection refused". Use
  /// `--dart-define=API_BASE_URL=http://<your-mac-lan-ip>:8000` (same Wi‑Fi).
  ///
  /// Checklist photos/signatures: also pass `--dart-define=MEDIA_BASE_URL=http://<lan-ip>:9000`
  /// (MinIO) or match your `PUBLIC_STORAGE_BASE_URL` on the server — see `media_url.dart`.
  static String get appBaseUrl {
    if (_fromEnv.isNotEmpty) {
      return _fromEnv.endsWith('/')
          ? _fromEnv.substring(0, _fromEnv.length - 1)
          : _fromEnv;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  static const int timeoutDuration = 55;

  /// WebSocket base URL (ws:// or wss://)
  static String get wsBaseUrl {
    final http = appBaseUrl;
    return http.replaceFirst(RegExp(r'^http'), 'ws');
  }

  static String chatWsUrl(int conversationId, String token) =>
      '$wsBaseUrl/ws/chat/$conversationId/?token=$token';
}
