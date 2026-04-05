import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Fieldpulse light theme: Plus Jakarta Sans, soft jade / cypress, cloud white surfaces.
abstract final class AppTheme {
  /// Primary actions: same look as sign-in and “Create job” (soft jade, cypress text).
  static ButtonStyle get primaryCtaElevated => ElevatedButton.styleFrom(
        backgroundColor: AppPallete.softjade,
        foregroundColor: AppPallete.cypress,
        disabledBackgroundColor: AppPallete.softjade.withValues(alpha: 0.5),
        disabledForegroundColor: AppPallete.cypress.withValues(alpha: 0.5),
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: GoogleFonts.plusJakartaSans(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: AppPallete.cypress,
        ),
      );

  /// Full-width footer CTA (bottom sheets, editor footers).
  static ButtonStyle get primaryCtaElevatedFullWidth =>
      primaryCtaElevated.copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(double.infinity, 52)),
      );

  /// Destructive filled actions (delete, cancel job, suspend) — same radius/padding as [primaryCtaElevated].
  static ButtonStyle get dangerElevated => ElevatedButton.styleFrom(
        backgroundColor: AppPallete.error,
        foregroundColor: AppPallete.cloudwhite,
        disabledBackgroundColor: AppPallete.error.withValues(alpha: 0.45),
        disabledForegroundColor: AppPallete.cloudwhite.withValues(alpha: 0.65),
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: GoogleFonts.plusJakartaSans(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: AppPallete.cloudwhite,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      );

  /// Cypress fill + white label (dark toolbars, photo preview) — same corner radius as primary CTAs.
  static ButtonStyle get cypressElevated => ElevatedButton.styleFrom(
        backgroundColor: AppPallete.cypress,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppPallete.cypress.withValues(alpha: 0.45),
        disabledForegroundColor: Colors.white54,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: GoogleFonts.plusJakartaSans(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      );

  static ThemeData get light {
    const outline = AppPallete.fieldpulseGrey;
    final colorScheme = ColorScheme.light(
      primary: AppPallete.softjade,
      onPrimary: AppPallete.cypress,
      primaryContainer: AppPallete.softjade,
      onPrimaryContainer: AppPallete.cypress,
      secondary: AppPallete.cypress,
      onSecondary: AppPallete.cloudwhite,
      secondaryContainer: AppPallete.cypress,
      onSecondaryContainer: AppPallete.cloudwhite,
      surface: AppPallete.cloudwhite,
      onSurface: AppPallete.black,
      error: AppPallete.error,
      onError: AppPallete.cloudwhite,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppPallete.scaffoldBg,
      primaryColor: AppPallete.softjade,
    );

    final textTheme = GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(
      bodyColor: AppPallete.black,
      displayColor: AppPallete.cypress,
    );

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: outline, width: 1),
    );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        elevation: 0,
        centerTitle: true,
        backgroundColor: AppPallete.scaffoldBg,
        foregroundColor: AppPallete.cypress,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GoogleFonts.plusJakartaSans(
          color: AppPallete.cypress,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: primaryCtaElevated.copyWith(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppPallete.cypress,
          disabledForegroundColor: AppPallete.cypress.withValues(alpha: 0.38),
          side: const BorderSide(color: AppPallete.fieldpulseGrey),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppPallete.cypress,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w600,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppPallete.cloudwhite,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: GoogleFonts.plusJakartaSans(
          color: AppPallete.greyColor,
          fontSize: 15,
        ),
        labelStyle: GoogleFonts.plusJakartaSans(
          color: AppPallete.cypress,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: GoogleFonts.plusJakartaSans(
          color: AppPallete.cypress,
          fontWeight: FontWeight.w600,
        ),
        errorStyle: GoogleFonts.plusJakartaSans(
          color: AppPallete.error,
          fontSize: 12,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppPallete.cypress, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppPallete.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppPallete.error, width: 2),
        ),
      ),
    );
  }
}
