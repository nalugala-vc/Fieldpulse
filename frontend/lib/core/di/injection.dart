import 'package:fieldpulse/core/biometrics/biometric_unlock_service.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'injection.config.dart';

final getIt = GetIt.instance;

@InjectableInit(
  initializerName: 'init',
  preferRelativeImports: true,
  asExtension: true,
)
Future<void> configureDependencies() async {
  await getIt.init();
  if (!getIt.isRegistered<BiometricUnlockService>() &&
      getIt.isRegistered<SharedPreferences>()) {
    getIt.registerLazySingleton<BiometricUnlockService>(
      () => BiometricUnlockService(getIt<SharedPreferences>()),
    );
  }
}
