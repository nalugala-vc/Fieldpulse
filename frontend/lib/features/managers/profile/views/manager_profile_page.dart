import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/routes/app_routes.dart';
import 'package:fieldpulse/core/session/session_store.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/features/auth/repository/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

class ManagerProfilePage extends StatelessWidget {
  const ManagerProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = getIt<SessionStore>().currentUser;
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
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CircleAvatar(
                radius: 40,
                backgroundColor: AppPallete.softjade,
                child: Text(
                  (user?.email.isNotEmpty == true)
                      ? user!.email[0].toUpperCase()
                      : 'M',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: AppPallete.cypress,
                  ),
                ),
              ),
              spaceH16,
              Text(
                '${user?.firstName ?? ''} ${user?.lastName ?? ''}'.trim().isEmpty
                    ? 'Manager'
                    : '${user?.firstName ?? ''} ${user?.lastName ?? ''}'.trim(),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.cypress,
                ),
              ),
              spaceH6,
              Text(
                user?.email ?? '—',
                style: GoogleFonts.plusJakartaSans(
                  color: AppPallete.greyColor,
                ),
              ),
              spaceH32,
              OutlinedButton.icon(
                onPressed: () async {
                  await getIt<AuthRepository>().logout();
                  if (context.mounted) {
                    context.go(AppRoutePaths.signIn);
                  }
                },
                icon: const Icon(Icons.logout, color: AppPallete.error),
                label: Text(
                  'Sign out',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w600,
                    color: AppPallete.error,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
