import 'package:fieldpulse/core/biometrics/biometric_unlock_service.dart';
import 'package:fieldpulse/core/database/app_database.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/network/connectivity_service.dart';
import 'package:fieldpulse/core/offline/job_cache_repository.dart';
import 'package:fieldpulse/core/offline/offline_sync_service.dart';
import 'package:fieldpulse/features/technicians/jobs/data/sync_queue_worker.dart';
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

  // Offline support — manually registered to avoid build_runner re-gen.
  if (!getIt.isRegistered<JobCacheRepository>()) {
    getIt.registerLazySingleton<JobCacheRepository>(
      () => JobCacheRepository(getIt<AppDatabase>()),
    );
  }
  if (!getIt.isRegistered<OfflineSyncService>()) {
    getIt.registerLazySingleton<OfflineSyncService>(
      () => OfflineSyncService(
        jobsRepository: getIt<JobsRepository>(),
        cacheRepository: getIt<JobCacheRepository>(),
        connectivityService: getIt<ConnectivityService>(),
        syncQueueWorker: getIt<SyncQueueWorker>(),
        database: getIt<AppDatabase>(),
      ),
    );
  }
}
