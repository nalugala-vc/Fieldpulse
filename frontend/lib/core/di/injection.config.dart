// dart format width=80
// GENERATED CODE - DO NOT MODIFY BY HAND

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:connectivity_plus/connectivity_plus.dart' as _i895;
import 'package:flutter_secure_storage/flutter_secure_storage.dart' as _i558;
import 'package:get_it/get_it.dart' as _i174;
import 'package:injectable/injectable.dart' as _i526;
import 'package:shared_preferences/shared_preferences.dart' as _i460;

import '../../features/auth/repository/auth_repository.dart' as _i871;
import '../../features/auth/repository/user_profile_repository.dart' as _i894;
import '../../features/managers/jobs/data/manager_catalog_repository.dart'
    as _i774;
import '../../features/managers/schemas/data/checklist_schemas_repository.dart'
    as _i513;
import '../../features/technicians/jobs/data/sync_queue_worker.dart' as _i582;
import '../api/api_headers_provider.dart' as _i175;
import '../api/authorized_http.dart' as _i307;
import '../biometrics/biometric_unlock_service.dart' as _i58;
import '../chat/data/chat_repository.dart' as _i299;
import '../database/app_database.dart' as _i982;
import '../jobs/data/jobs_repository.dart' as _i1023;
import '../network/connectivity_service.dart' as _i491;
import '../notifications/data/notifications_repository.dart' as _i461;
import '../routes/app_router.dart' as _i629;
import '../services/fcm_service.dart' as _i928;
import '../session/session_store.dart' as _i973;
import '../storage/secure_storage_service.dart' as _i666;
import 'register_module.dart' as _i291;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  Future<_i174.GetIt> init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) async {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    final registerModule = _$RegisterModule();
    await gh.factoryAsync<_i460.SharedPreferences>(
      () => registerModule.sharedPreferences,
      preResolve: true,
    );
    gh.singleton<_i558.FlutterSecureStorage>(
      () => registerModule.secureStorage,
    );
    gh.lazySingleton<_i982.AppDatabase>(() => _i982.AppDatabase());
    gh.lazySingleton<_i895.Connectivity>(() => registerModule.connectivity);
    gh.lazySingleton<_i629.AppRouter>(() => _i629.AppRouter());
    gh.lazySingleton<_i973.SessionStore>(() => _i973.SessionStore());
    gh.lazySingleton<_i58.BiometricUnlockService>(
      () => _i58.BiometricUnlockService(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i666.SecureStorageService>(
      () => _i666.SecureStorageService(gh<_i558.FlutterSecureStorage>()),
    );
    gh.lazySingleton<_i491.ConnectivityService>(
      () => _i491.ConnectivityService(gh<_i895.Connectivity>()),
    );
    gh.lazySingleton<_i175.ApiHeadersProvider>(
      () => _i175.ApiHeadersProvider(gh<_i666.SecureStorageService>()),
    );
    gh.lazySingleton<_i871.AuthRepository>(
      () => _i871.AuthRepository(
        gh<_i175.ApiHeadersProvider>(),
        gh<_i666.SecureStorageService>(),
        gh<_i973.SessionStore>(),
      ),
    );
    gh.lazySingleton<_i307.AuthorizedHttp>(
      () => _i307.AuthorizedHttp(
        gh<_i175.ApiHeadersProvider>(),
        gh<_i871.AuthRepository>(),
      ),
    );
    gh.lazySingleton<_i894.UserProfileRepository>(
      () => _i894.UserProfileRepository(
        gh<_i307.AuthorizedHttp>(),
        gh<_i666.SecureStorageService>(),
      ),
    );
    gh.lazySingleton<_i299.ChatRepository>(
      () => _i299.ChatRepository(
        gh<_i307.AuthorizedHttp>(),
        gh<_i666.SecureStorageService>(),
      ),
    );
    gh.lazySingleton<_i1023.JobsRepository>(
      () => _i1023.JobsRepository(gh<_i307.AuthorizedHttp>()),
    );
    gh.lazySingleton<_i461.NotificationsRepository>(
      () => _i461.NotificationsRepository(gh<_i307.AuthorizedHttp>()),
    );
    gh.lazySingleton<_i928.FcmService>(
      () => _i928.FcmService(gh<_i307.AuthorizedHttp>()),
    );
    gh.lazySingleton<_i513.ChecklistSchemasRepository>(
      () => _i513.ChecklistSchemasRepository(gh<_i307.AuthorizedHttp>()),
    );
    gh.lazySingleton<_i774.ManagerCatalogRepository>(
      () => _i774.ManagerCatalogRepository(gh<_i307.AuthorizedHttp>()),
    );
    gh.lazySingleton<_i582.SyncQueueWorker>(
      () => _i582.SyncQueueWorker(
        gh<_i982.AppDatabase>(),
        gh<_i1023.JobsRepository>(),
      ),
    );
    return this;
  }
}

class _$RegisterModule extends _i291.RegisterModule {}
