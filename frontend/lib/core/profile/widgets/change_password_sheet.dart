import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/auth/controllers/auth_validation.dart';
import 'package:fieldpulse/features/auth/repository/user_profile_repository.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ChangePasswordSheet extends StatefulWidget {
  const ChangePasswordSheet({super.key, required this.repo});

  final UserProfileRepository repo;

  static Future<bool?> show(
    BuildContext context, {
    required UserProfileRepository repo,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPallete.scaffoldBg,
      builder: (ctx) => ChangePasswordSheet(repo: repo),
    );
  }

  @override
  State<ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<ChangePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _validateNew(String? value) {
    final v = value ?? '';
    if (v.length < 8) return 'At least 8 characters';
    return null;
  }

  String? _validateConfirm(String? value) {
    if (value != _new.text) return 'Does not match new password';
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final r = await widget.repo.changePassword(
      oldPassword: _old.text,
      newPassword: _new.text,
      newPasswordConfirm: _confirm.text,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    r.fold(
      (f) => AppToast.error(context, f.message),
      (_) => Navigator.of(context).pop(true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppPallete.fieldpulseGrey,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Change password',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.cypress,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Use at least 8 characters for your new password.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  color: AppPallete.greyColor,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _old,
                obscureText: _obscureOld,
                decoration: InputDecoration(
                  labelText: 'Current password',
                  labelStyle: GoogleFonts.plusJakartaSans(),
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscureOld = !_obscureOld),
                    icon: Icon(
                      _obscureOld
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AppPallete.greyColor,
                    ),
                  ),
                ),
                style: GoogleFonts.plusJakartaSans(),
                validator: AuthValidation.passwordSignIn,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _new,
                obscureText: _obscureNew,
                decoration: InputDecoration(
                  labelText: 'New password',
                  labelStyle: GoogleFonts.plusJakartaSans(),
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscureNew = !_obscureNew),
                    icon: Icon(
                      _obscureNew
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AppPallete.greyColor,
                    ),
                  ),
                ),
                style: GoogleFonts.plusJakartaSans(),
                validator: _validateNew,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirm,
                obscureText: _obscureConfirm,
                decoration: InputDecoration(
                  labelText: 'Confirm new password',
                  labelStyle: GoogleFonts.plusJakartaSans(),
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                    icon: Icon(
                      _obscureConfirm
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: AppPallete.greyColor,
                    ),
                  ),
                ),
                style: GoogleFonts.plusJakartaSans(),
                validator: _validateConfirm,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: AppTheme.primaryCtaElevatedFullWidth,
                  onPressed: _saving ? null : _submit,
                  child: _saving
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppPallete.cypress,
                          ),
                        )
                      : Text(
                          'Update password',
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
    );
  }
}
