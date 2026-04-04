import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/managers/jobs/data/manager_catalog_repository.dart';
import 'package:fieldpulse/features/managers/team/models/team_invitation_result.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class InviteTeamMemberSheet extends StatefulWidget {
  const InviteTeamMemberSheet({super.key, required this.catalog});

  final ManagerCatalogRepository catalog;

  static Future<TeamInvitationResult?> show(
    BuildContext context,
    ManagerCatalogRepository catalog,
  ) {
    return showModalBottomSheet<TeamInvitationResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPallete.scaffoldBg,
      builder: (ctx) => InviteTeamMemberSheet(catalog: catalog),
    );
  }

  @override
  State<InviteTeamMemberSheet> createState() => _InviteTeamMemberSheetState();
}

class _InviteTeamMemberSheetState extends State<InviteTeamMemberSheet> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _first = TextEditingController();
  final _last = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _email.dispose();
    _first.dispose();
    _last.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final r = await widget.catalog.createInvitation(
      email: _email.text.trim(),
      firstName: _first.text.trim().isEmpty ? null : _first.text.trim(),
      lastName: _last.text.trim().isEmpty ? null : _last.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    r.fold(
      (f) => AppToast.error(context, f.message),
      (inv) => Navigator.of(context).pop(inv),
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
                'Invite team member',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.cypress,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'They will use the invite token to create a technician account in the app.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  height: 1.35,
                  color: AppPallete.greyColor,
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Required';
                  if (!v.contains('@')) return 'Enter a valid email';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _first,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'First name (optional)'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _last,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Last name (optional)'),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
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
                        'Send invite',
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w600,
                          color: AppPallete.cypress,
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
