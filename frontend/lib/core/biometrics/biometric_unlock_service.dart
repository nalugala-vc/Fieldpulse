import 'package:injectable/injectable.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

@lazySingleton
class BiometricUnlockService {
  BiometricUnlockService(this._prefs);

  final SharedPreferences _prefs;
  final LocalAuthentication _localAuth = LocalAuthentication();

  static const _kUnlockEnabled = 'biometric_unlock_enabled';

  bool get isUnlockEnabled => _prefs.getBool(_kUnlockEnabled) ?? false;

  Future<void> setUnlockEnabled(bool value) =>
      _prefs.setBool(_kUnlockEnabled, value);

  Future<bool> get canUseBiometrics async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      if (!supported) return false;
      return await _localAuth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticate({required String localizedReason}) async {
    return _localAuth.authenticate(
      localizedReason: localizedReason,
      options: const AuthenticationOptions(
        biometricOnly: true,
        stickyAuth: true,
      ),
    );
  }
}
