import 'package:easy_date_timeline/easy_date_timeline.dart';
import 'package:fieldpulse/core/api/config.dart';
import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/routes/app_router.dart';
import 'package:fieldpulse/core/services/fcm_service.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:toastification/toastification.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();

  // Firebase must be initialised before configureDependencies so that
  // FcmService (which is a @lazySingleton) can call FirebaseMessaging.instance.
  await Firebase.initializeApp();

  await configureDependencies();

  if (kDebugMode) {
    debugPrint('[API] appBaseUrl = ${AppConfigs.appBaseUrl}');
    debugPrint('[API] WebSocket base = ${AppConfigs.wsBaseUrl}');
  }

  // Set up foreground notification channel and FCM message listeners.
  await getIt<FcmService>().init();

  runApp(const FieldpulseApp());
}

class FieldpulseApp extends StatelessWidget {
  const FieldpulseApp({super.key});

  @override
  Widget build(BuildContext context) {
    final router = getIt<AppRouter>().goRouter;
    return ToastificationWrapper(
      config: ToastificationConfig(
        alignment: Alignment.topCenter,
        marginBuilder: (context, alignment) =>
            EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 8, 16, 0),
      ),
      child: MaterialApp.router(
        routerConfig: router,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        localizationsDelegates:
            EasyDateTimelineLocalizations.localizationsDelegates,
        supportedLocales: EasyDateTimelineLocalizations.supportedLocales,
      ),
    );
  }
}
