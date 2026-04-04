import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/session/session_store.dart';
import 'package:fieldpulse/core/biometrics/biometric_unlock_service.dart';
import 'package:fieldpulse/features/auth/auth_navigation.dart';
import 'package:fieldpulse/features/auth/repository/auth_repository.dart';
import 'package:fieldpulse/features/auth/repository/user_profile_repository.dart';
import 'package:flutter/material.dart';

/// After sign-in screen builds, optionally unlocks the app with biometrics when
/// tokens exist and the user enabled biometric unlock in profile.
class SignInBiometricListener extends StatefulWidget {
  const SignInBiometricListener({super.key, required this.child});

  final Widget child;

  @override
  State<SignInBiometricListener> createState() =>
      _SignInBiometricListenerState();
}

class _SignInBiometricListenerState extends State<SignInBiometricListener> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryUnlock());
  }

  Future<void> _tryUnlock() async {
    if (!mounted) return;
    if (!getIt.isRegistered<BiometricUnlockService>()) return;
    final auth = getIt<AuthRepository>();
    final bio = getIt<BiometricUnlockService>();
    if (!await auth.hasLocalSession || !bio.isUnlockEnabled) return;
    if (!await bio.canUseBiometrics) return;
    final ok = await bio.authenticate(
      localizedReason: 'Unlock to continue',
    );
    if (!ok || !mounted) return;
    final repo = getIt<UserProfileRepository>();
    final r = await repo.fetchCurrentUserProfile();
    if (!mounted) return;
    r.fold((_) => null, (user) {
      getIt<SessionStore>().setUser(user);
      navigateAfterAuth(context, user);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
