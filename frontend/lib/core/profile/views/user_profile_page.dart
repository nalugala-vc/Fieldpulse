import 'package:fieldpulse/core/biometrics/biometric_unlock_service.dart';
import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/profile/widgets/change_password_sheet.dart';
import 'package:fieldpulse/core/profile/widgets/edit_profile_sheet.dart';
import 'package:fieldpulse/core/routes/app_routes.dart';
import 'package:fieldpulse/core/session/session_store.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/auth/repository/auth_repository.dart';
import 'package:fieldpulse/features/auth/repository/user_profile_repository.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:heroicons/heroicons.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Account, security, and sign-out — shared by manager and technician apps via [core].
class UserProfilePage extends StatefulWidget {
  const UserProfilePage({super.key});

  @override
  State<UserProfilePage> createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> {
  bool _bioLoading = false;
  bool? _bioAvailable;

  @override
  void initState() {
    super.initState();
    _checkBio();
  }

  Future<void> _checkBio() async {
    if (!getIt.isRegistered<BiometricUnlockService>()) {
      if (mounted) setState(() => _bioAvailable = null);
      return;
    }
    final can = await getIt<BiometricUnlockService>().canUseBiometrics;
    if (mounted) setState(() => _bioAvailable = can);
  }

  Future<void> _onBiometricChanged(bool value) async {
    if (!getIt.isRegistered<BiometricUnlockService>()) return;
    final bio = getIt<BiometricUnlockService>();
    if (value) {
      final can = await bio.canUseBiometrics;
      if (!can) {
        if (mounted) {
          AppToast.error(
            context,
            'Biometric unlock isn’t available on this device.',
          );
        }
        return;
      }
      setState(() => _bioLoading = true);
      final ok = await bio.authenticate(
        localizedReason: 'Confirm to enable biometric unlock',
      );
      if (!mounted) return;
      setState(() => _bioLoading = false);
      if (!ok) return;
      await bio.setUnlockEnabled(true);
    } else {
      await bio.setUnlockEnabled(false);
    }
    if (mounted) setState(() {});
  }

  Future<void> _openEditProfile() async {
    final session = getIt<SessionStore>();
    final user = session.currentUser;
    if (user == null) return;
    final updated = await EditProfileSheet.show(
      context,
      repo: getIt<UserProfileRepository>(),
      user: user,
    );
    if (updated != null && mounted) {
      session.setUser(updated);
      AppToast.success(context, 'Profile updated');
      setState(() {});
    }
  }

  Future<void> _openChangePassword() async {
    final ok = await ChangePasswordSheet.show(
      context,
      repo: getIt<UserProfileRepository>(),
    );
    if (ok == true && mounted) {
      AppToast.success(context, 'Password updated');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = getIt<SessionStore>().currentUser;
    final bioRegistered = getIt.isRegistered<BiometricUnlockService>();
    final bio = bioRegistered ? getIt<BiometricUnlockService>() : null;
    final display = user?.displayName ?? '—';
    final initial = display.isNotEmpty && display != '—'
        ? display[0].toUpperCase()
        : (user?.email.isNotEmpty == true ? user!.email[0].toUpperCase() : 'M');

    return Scaffold(
      backgroundColor: AppPallete.scaffoldBg,
      appBar: AppBar(
        title: Text(
          'Profile',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            const SizedBox(height: 8),
            Center(
              child: CircleAvatar(
                radius: 44,
                backgroundColor: AppPallete.softjade,
                child: Text(
                  initial,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    color: AppPallete.cypress,
                  ),
                ),
              ),
            ),
            spaceH16,
            Text(
              display,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppPallete.cypress,
              ),
            ),
            spaceH8,
            Text(
              user?.email ?? '—',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                color: AppPallete.greyColor,
              ),
            ),
            spaceH16,
            if (user != null && user.roles.isNotEmpty)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: user.roles
                    .map(
                      (r) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppPallete.softjade.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppPallete.cypress.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Text(
                          r,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppPallete.cypress,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            spaceH20,
            Card(
              elevation: 0,
              color: AppPallete.cloudwhite,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppPallete.fieldpulseGrey),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    tileColor: AppPallete.cloudwhite,
                    shape: const RoundedRectangleBorder(),
                    leading: HeroIcon(
                      HeroIcons.pencilSquare,
                      style: HeroIconStyle.outline,
                      color: AppPallete.cypress,
                    ),
                    title: Text(
                      'Edit name & email',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600,
                        color: AppPallete.cypress,
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openEditProfile,
                  ),
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 16,
                    endIndent: 16,
                    color: AppPallete.fieldpulseGrey.withValues(alpha: 0.55),
                  ),
                  ListTile(
                    tileColor: AppPallete.cloudwhite,
                    shape: const RoundedRectangleBorder(),
                    leading: HeroIcon(
                      HeroIcons.key,
                      style: HeroIconStyle.outline,
                      color: AppPallete.cypress,
                    ),
                    title: Text(
                      'Change password',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600,
                        color: AppPallete.cypress,
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openChangePassword,
                  ),
                ],
              ),
            ),
            spaceH16,
            if (bioRegistered && _bioAvailable == true && bio != null)
              Card(
                elevation: 0,
                color: AppPallete.cloudwhite,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: AppPallete.fieldpulseGrey),
                ),
                child: SwitchListTile(
                  secondary: HeroIcon(
                    HeroIcons.fingerPrint,
                    style: HeroIconStyle.outline,
                    color: AppPallete.cypress,
                  ),
                  title: Text(
                    'Biometric unlock',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                      color: AppPallete.cypress,
                    ),
                  ),
                  subtitle: Text(
                    'Use Face ID or fingerprint on the sign-in screen when a session is saved.',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: AppPallete.greyColor,
                      height: 1.3,
                    ),
                  ),
                  value: bio.isUnlockEnabled,
                  onChanged: _bioLoading ? null : _onBiometricChanged,
                ),
              )
            else if (bioRegistered && _bioAvailable == false)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Biometric unlock isn’t available on this device.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: AppPallete.greyColor,
                  ),
                ),
              ),
            spaceH20,
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppPallete.error,
                side: const BorderSide(color: AppPallete.error),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () async {
                await getIt<AuthRepository>().logout();
                if (context.mounted) {
                  context.go(AppRoutePaths.signIn);
                }
              },
              icon: const HeroIcon(
                HeroIcons.arrowRightOnRectangle,
                style: HeroIconStyle.outline,
                color: AppPallete.error,
                size: 22,
              ),
              label: Text(
                'Sign out',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w600,
                  color: AppPallete.error,
                ),
              ),
            ),
            spaceH32,
            FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snap) {
                final v = snap.data;
                final text = v == null
                    ? '…'
                    : 'Version ${v.version}${v.buildNumber.isNotEmpty ? ' (${v.buildNumber})' : ''}';
                return Text(
                  text,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: AppPallete.fieldpulseGrey,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
