import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/managers/jobs/data/manager_catalog_repository.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_model.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:intl_phone_field/phone_number.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart' as pnp;

class EditTeamMemberSheet extends StatefulWidget {
  const EditTeamMemberSheet({
    super.key,
    required this.catalog,
    required this.technician,
  });

  final ManagerCatalogRepository catalog;
  final TechnicianModel technician;

  static Future<bool?> show(
    BuildContext context, {
    required ManagerCatalogRepository catalog,
    required TechnicianModel technician,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPallete.scaffoldBg,
      builder: (ctx) => EditTeamMemberSheet(
        catalog: catalog,
        technician: technician,
      ),
    );
  }

  @override
  State<EditTeamMemberSheet> createState() => _EditTeamMemberSheetState();
}

class _EditTeamMemberSheetState extends State<EditTeamMemberSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _first;
  late final TextEditingController _last;
  bool _saving = false;

  String _phoneCountryIso = 'US';
  String _phoneNationalDigits = '';
  String _phoneComplete = '';

  @override
  void initState() {
    super.initState();
    final t = widget.technician;
    _first = TextEditingController(text: t.firstName);
    _last = TextEditingController(text: t.lastName);
    _initPhoneFromStored(t.phoneNumber);
  }

  void _initPhoneFromStored(String raw) {
    final s = raw.trim();
    if (s.isEmpty) {
      _phoneNationalDigits = '';
      _phoneComplete = '';
      return;
    }
    try {
      final p = pnp.PhoneNumber.parse(s);
      _phoneCountryIso = p.isoCode.name;
      _phoneNationalDigits = p.nsn;
      _phoneComplete = p.international;
    } catch (_) {
      _phoneNationalDigits = s;
      _phoneComplete = s;
    }
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final r = await widget.catalog.updateTechnician(
      widget.technician.id,
      firstName: _first.text,
      lastName: _last.text,
      phoneNumber: _phoneComplete.trim(),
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
    final inputTheme = Theme.of(context).inputDecorationTheme;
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
                'Edit team member',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.cypress,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.technician.email,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  color: AppPallete.greyColor,
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _first,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'First name',
                  labelStyle: GoogleFonts.plusJakartaSans(),
                ),
                style: GoogleFonts.plusJakartaSans(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _last,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Last name',
                  labelStyle: GoogleFonts.plusJakartaSans(),
                ),
                style: GoogleFonts.plusJakartaSans(),
              ),
              const SizedBox(height: 12),
              Theme(
                data: Theme.of(context).copyWith(
                  inputDecorationTheme:
                      Theme.of(context).inputDecorationTheme.copyWith(
                            labelStyle: GoogleFonts.plusJakartaSans(
                              color: AppPallete.greyColor,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                            floatingLabelStyle: GoogleFonts.plusJakartaSans(
                              color: AppPallete.greyColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                ),
                child: IntlPhoneField(
                  key: ValueKey(widget.technician.id),
                  initialCountryCode: _phoneCountryIso,
                  initialValue: _phoneNationalDigits,
                  decoration: InputDecoration(
                    labelText: 'Phone',
                    hintText: 'Phone number',
                    filled: inputTheme.filled,
                    fillColor: inputTheme.fillColor,
                    contentPadding: inputTheme.contentPadding,
                    labelStyle: inputTheme.labelStyle,
                    floatingLabelStyle: inputTheme.floatingLabelStyle,
                    border: inputTheme.border,
                    enabledBorder: inputTheme.enabledBorder,
                    focusedBorder: inputTheme.focusedBorder,
                    errorBorder: inputTheme.errorBorder,
                    focusedErrorBorder: inputTheme.focusedErrorBorder,
                  ),
                  dropdownTextStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    color: AppPallete.cypress,
                    fontWeight: FontWeight.w600,
                  ),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    color: AppPallete.black,
                  ),
                  flagsButtonPadding: const EdgeInsets.only(left: 8),
                  showDropdownIcon: true,
                  dropdownIcon: const Icon(
                    Icons.arrow_drop_down,
                    color: AppPallete.cypress,
                  ),
                  disableLengthCheck: true,
                  invalidNumberMessage: 'Invalid phone number',
                  validator: (PhoneNumber? p) {
                    if (p == null) return null;
                    final digits = p.number.replaceAll(RegExp(r'\D'), '');
                    if (digits.isEmpty) return null;
                    if (digits.length < 7) {
                      return 'Enter a complete number or clear the field';
                    }
                    return null;
                  },
                  onChanged: (PhoneNumber phone) {
                    _phoneComplete = phone.completeNumber;
                  },
                ),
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
                          'Save',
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
