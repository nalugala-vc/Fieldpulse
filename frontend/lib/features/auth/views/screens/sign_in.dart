import 'package:fieldpulse/core/constants/app_assets.dart';
import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/features/auth/data/auth_repository.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/features/auth/controllers/sign_in_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

const double _kAuthFormMaxWidth = 420;

class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<SignInController>(
      init: SignInController(authRepository: getIt<AuthRepository>()),
      autoRemove: true,
      builder: (controller) {
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _kAuthFormMaxWidth),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Form(
                    key: controller.formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        spaceH30,
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Image.asset(
                            AppAssets.logo,
                            height: 100,
                            fit: BoxFit.cover,
                          ),
                        ),
                        spaceH25,
                        Text(
                          'Welcome back',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: AppPallete.cypress,
                          ),
                        ),
                        spaceH10,
                        Text(
                          'Sign in with your work email.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            color: AppPallete.greyColor,
                          ),
                        ),
                        spaceH35,
                        TextFormField(
                          controller: controller.emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(labelText: 'Email'),
                          validator: controller.validateEmail,
                        ),
                        spaceH20,
                        TextFormField(
                          controller: controller.passwordController,
                          obscureText: controller.obscurePassword,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          onFieldSubmitted: (_) => controller.submit(context),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            suffixIcon: IconButton(
                              onPressed: controller.toggleObscurePassword,
                              icon: Icon(
                                controller.obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: AppPallete.greyColor,
                              ),
                            ),
                          ),
                          validator: controller.validatePassword,
                        ),
                        spaceH30,
                        SizedBox(
                          height: 52,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppPallete.softjade,
                              foregroundColor: AppPallete.cypress,
                              disabledBackgroundColor: AppPallete.softjade
                                  .withValues(alpha: 0.5),
                              disabledForegroundColor: AppPallete.cypress
                                  .withValues(alpha: 0.5),
                            ),
                            onPressed:
                                controller.isLoading.value
                                    ? null
                                    : () => controller.submit(context),
                            child:
                                controller.isLoading.value
                                    ? const SizedBox(
                                      height: 22,
                                      width: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppPallete.cypress,
                                      ),
                                    )
                                    : Text(
                                      'Sign in',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontWeight: FontWeight.w600,
                                        color: AppPallete.cypress,
                                      ),
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
