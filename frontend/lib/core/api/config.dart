import 'package:flutter/foundation.dart';

class AppConfigs {
  /// Override with `--dart-define=API_BASE_URL=https://api.example.com`
  static const String _fromEnv = String.fromEnvironment('API_BASE_URL');

  /// Default: Android emulator → `10.0.2.2`, iOS/desktop → `127.0.0.1` (Django :8000).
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
}
