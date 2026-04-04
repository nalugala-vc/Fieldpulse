import 'package:fieldpulse/core/routes/app_routes.dart';
import 'package:fieldpulse/features/auth/views/screens/sign_in.dart';
import 'package:fieldpulse/features/technicians/jobs/views/technician_job_detail_screen.dart';
import 'package:fieldpulse/features/technicians/jobs/views/technician_job_navigation_screen.dart';
import 'package:fieldpulse/features/technicians/navigation/technician_main_navigation.dart';
import 'package:fieldpulse/features/managers/jobs/models/checklist_schema_model.dart';
import 'package:fieldpulse/features/managers/jobs/views/manager_job_detail_screen.dart';
import 'package:fieldpulse/features/managers/navigation/manager_main_navigation.dart';
import 'package:fieldpulse/features/managers/notifications/views/notifications_screen.dart';
import 'package:fieldpulse/features/managers/schemas/views/schema_editor_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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
          builder: (context, state) {
            var tab = 0;
            final extra = state.extra;
            if (extra is Map && extra['initialTab'] is int) {
              tab = extra['initialTab'] as int;
            }
            return ManagerMainNavigation(initialTab: tab);
          },
          routes: [
            GoRoute(
              path: 'job/:jobId',
              name: AppRouteNames.managerJobDetail,
              builder: (context, state) {
                final id = int.parse(state.pathParameters['jobId']!);
                return ManagerJobDetailScreen(jobId: id);
              },
            ),
            GoRoute(
              path: 'notifications',
              name: AppRouteNames.managerNotifications,
              builder: (context, state) => const NotificationsScreen(),
            ),
            GoRoute(
              path: 'schemas/new',
              name: AppRouteNames.managerSchemaNew,
              builder: (context, state) => const SchemaEditorScreen(),
            ),
            GoRoute(
              path: 'schemas/:schemaId/edit',
              name: AppRouteNames.managerSchemaEdit,
              builder: (context, state) {
                final extra = state.extra;
                if (extra is! ChecklistSchemaModel) {
                  return Scaffold(
                    appBar: AppBar(
                      title: const Text('Edit schema'),
                    ),
                    body: const Center(
                      child: Text(
                        'Open this screen from the checklist schemas list.',
                      ),
                    ),
                  );
                }
                return SchemaEditorScreen(forkSourceSchema: extra);
              },
            ),
          ],
        ),
        GoRoute(
          path: AppRoutePaths.technicianHome,
          name: AppRouteNames.technicianHome,
          builder: (context, state) {
            var tab = 0;
            final extra = state.extra;
            if (extra is Map && extra['initialTab'] is int) {
              tab = extra['initialTab'] as int;
            }
            return TechnicianMainNavigation(initialTab: tab);
          },
          routes: [
            GoRoute(
              path: 'job-navigate/:jobId',
              name: AppRouteNames.technicianJobNavigate,
              builder: (context, state) {
                final id = int.parse(state.pathParameters['jobId']!);
                return TechnicianJobNavigationScreen(jobId: id);
              },
            ),
            GoRoute(
              path: 'job/:jobId',
              name: AppRouteNames.technicianJobDetail,
              builder: (context, state) {
                final id = int.parse(state.pathParameters['jobId']!);
                return TechnicianJobDetailScreen(jobId: id);
              },
            ),
            GoRoute(
              path: 'notifications',
              name: AppRouteNames.technicianNotifications,
              builder: (context, state) => const NotificationsScreen(),
            ),
          ],
        ),
      ],
    );
  }
}
