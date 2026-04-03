import 'package:fieldpulse/core/routes/app_routes.dart';
import 'package:fieldpulse/features/auth/views/screens/sign_up.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class AppRouter {
  AppRouter() : goRouter = _createRouter();

  final GoRouter goRouter;

  static GoRouter _createRouter() {
    return GoRouter(
      initialLocation: AppRoutePaths.signUp,
      debugLogDiagnostics: kDebugMode,
      routes: [
        GoRoute(
          path: AppRoutePaths.root,
          redirect: (_, __) => AppRoutePaths.signUp,
        ),
        GoRoute(
          path: AppRoutePaths.signUp,
          name: AppRouteNames.signUp,
          builder: (context, state) => const SignUp(),
        ),
      ],
    );
  }
}
