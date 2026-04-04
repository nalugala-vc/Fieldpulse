import 'package:fieldpulse/core/routes/app_routes.dart';
import 'package:fieldpulse/features/auth/models/auth_user.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

void navigateAfterAuth(BuildContext context, AuthUser user) {
  final router = GoRouter.of(context);
  if (user.isManager) {
    router.go(AppRoutePaths.managerHome);
  } else if (user.isTechnician) {
    router.go(AppRoutePaths.technicianHome);
  } else {
    router.go(AppRoutePaths.technicianHome);
  }
}
