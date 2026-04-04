import 'package:fieldpulse/core/controller/base_controller.dart';
import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/services/fcm_service.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/auth/auth_navigation.dart';
import 'package:fieldpulse/features/auth/controllers/auth_validation.dart';
import 'package:fieldpulse/features/auth/repository/auth_repository.dart';
import 'package:flutter/material.dart';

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
          AppToast.error(context, failure.message);
        },
        (user) {
          // Register FCM push token now that we have a valid session.
          getIt<FcmService>().registerToken();
          navigateAfterAuth(context, user);
        },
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
