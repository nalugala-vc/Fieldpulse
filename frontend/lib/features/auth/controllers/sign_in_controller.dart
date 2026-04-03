import 'package:fieldpulse/core/controller/base_controller.dart';
import 'package:fieldpulse/core/routes/app_routes.dart';
import 'package:fieldpulse/features/auth/controllers/auth_validation.dart';
import 'package:fieldpulse/features/auth/data/auth_repository.dart';
import 'package:fieldpulse/features/auth/models/auth_user.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class SignInController extends BaseController {
  SignInController({required AuthRepository authRepository})
      : _authRepository = authRepository;

  final AuthRepository _authRepository;

  final formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool obscurePassword = true;

  @override
  void setBusy(bool value) {
    super.setBusy(value);
    update();
  }

  void toggleObscurePassword() {
    obscurePassword = !obscurePassword;
    update();
  }

  String? validateEmail(String? value) => AuthValidation.email(value);

  String? validatePassword(String? value) =>
      AuthValidation.passwordSignIn(value);

  void _navigateForRole(BuildContext context, AuthUser user) {
    final router = GoRouter.of(context);
    if (user.isManager) {
      router.go(AppRoutePaths.managerHome);
    } else if (user.isTechnician) {
      router.go(AppRoutePaths.technicianHome);
    } else {
      router.go(AppRoutePaths.technicianHome);
    }
  }

  Future<void> submit(BuildContext context) async {
    FocusScope.of(context).unfocus();
    if (!(formKey.currentState?.validate() ?? false)) return;

    setBusy(true);
    try {
      final result = await _authRepository.login(
        email: emailController.text,
        password: passwordController.text,
      );
      if (!context.mounted) return;

      result.fold(
        (failure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(failure.message)),
          );
        },
        (user) => _navigateForRole(context, user),
      );
    } finally {
      setBusy(false);
    }
  }

  @override
  void onClose() {
    emailController.dispose();
    passwordController.dispose();
    super.onClose();
  }
}
