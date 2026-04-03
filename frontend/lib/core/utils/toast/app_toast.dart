import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:toastification/toastification.dart';

/// System-facing messages via [toastification] — use from controllers/repos.
abstract final class AppToast {
  static TextStyle get _titleStyle => GoogleFonts.plusJakartaSans(
        fontWeight: FontWeight.w600,
        fontSize: 15,
      );

  static TextStyle get _bodyStyle => GoogleFonts.plusJakartaSans(
        fontSize: 14,
        height: 1.35,
        color: AppPallete.greyColor,
      );

  static void error(BuildContext context, String message, {String? title}) {
    toastification.show(
      context: context,
      type: ToastificationType.error,
      style: ToastificationStyle.flat,
      alignment: Alignment.topCenter,
      title: Text(title ?? 'Error', style: _titleStyle),
      description: Text(message, style: _bodyStyle),
      autoCloseDuration: const Duration(seconds: 5),
      dragToClose: true,
    );
  }

  static void success(BuildContext context, String title, {String? description}) {
    toastification.show(
      context: context,
      type: ToastificationType.success,
      style: ToastificationStyle.flat,
      alignment: Alignment.topCenter,
      title: Text(title, style: _titleStyle),
      description: description != null
          ? Text(description, style: _bodyStyle)
          : null,
      autoCloseDuration: const Duration(seconds: 4),
      dragToClose: true,
    );
  }

  static void info(BuildContext context, String title, {String? description}) {
    toastification.show(
      context: context,
      type: ToastificationType.info,
      style: ToastificationStyle.flat,
      alignment: Alignment.topCenter,
      title: Text(title, style: _titleStyle),
      description: description != null
          ? Text(description, style: _bodyStyle)
          : null,
      autoCloseDuration: const Duration(seconds: 4),
      dragToClose: true,
    );
  }

  static void warning(BuildContext context, String title, {String? description}) {
    toastification.show(
      context: context,
      type: ToastificationType.warning,
      style: ToastificationStyle.flat,
      alignment: Alignment.topCenter,
      title: Text(title, style: _titleStyle),
      description: description != null
          ? Text(description, style: _bodyStyle)
          : null,
      autoCloseDuration: const Duration(seconds: 5),
      dragToClose: true,
    );
  }
}
