import 'package:fieldpulse/core/routes/app_routes.dart';
import 'package:fieldpulse/features/auth/views/screens/sign_in.dart';
import 'package:fieldpulse/features/home/views/manager_home_screen.dart';
import 'package:fieldpulse/features/home/views/technician_home_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class AppRouter {
  AppRouter() : goRouter = _createRouter();

  final GoRouter goRouter;

  static GoRouter _createRouter() {
    return GoRouter(
      initialLocation: AppRoutePaths.signIn,
      debugLogDiagnostics: kDebugMode,
      routes: [
        GoRoute(
          path: AppRoutePaths.root,
          redirect: (_, __) => AppRoutePaths.signIn,
        ),
        GoRoute(
          path: AppRoutePaths.signIn,
          name: AppRouteNames.signIn,
          builder: (context, state) => const SignInScreen(),
        ),
        GoRoute(
          path: AppRoutePaths.managerHome,
          name: AppRouteNames.managerHome,
          builder: (context, state) => const ManagerHomeScreen(),
        ),
        GoRoute(
          path: AppRoutePaths.technicianHome,
          name: AppRouteNames.technicianHome,
          builder: (context, state) => const TechnicianHomeScreen(),
        ),
      ],
    );
  }
}
