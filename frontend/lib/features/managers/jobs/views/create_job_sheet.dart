import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/managers/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/features/managers/jobs/data/manager_catalog_repository.dart';
import 'package:fieldpulse/features/managers/schemas/data/checklist_schemas_repository.dart';
import 'package:fieldpulse/features/managers/jobs/models/checklist_schema_model.dart';
import 'package:fieldpulse/features/managers/jobs/models/job_models.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_model.dart';
import 'package:fieldpulse/features/managers/jobs/widgets/address_location_picker_sheet.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:intl_phone_field/phone_number.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart' as pnp;

/// [Job] uses `DecimalField(..., decimal_places=6)`; geocoders often return more.
double _quantizeCoord(double v) => double.parse(v.toStringAsFixed(6));

class CreateJobSheet extends StatefulWidget {
  const CreateJobSheet({
    super.key,
    required this.jobsRepository,
    required this.catalogRepository,
    this.initialForEdit,
  });

  final JobsRepository jobsRepository;
  final ManagerCatalogRepository catalogRepository;
  final JobDetail? initialForEdit;

  @override
  State<CreateJobSheet> createState() => _CreateJobSheetState();
}

class _CreateJobSheetState extends State<CreateJobSheet> {
  final _formKey = GlobalKey<FormState>();
  final _customerName = TextEditingController();
  final _address = TextEditingController();
  final _description = TextEditingController();
  final _notes = TextEditingController();
  final _scheduleStartDisplay = TextEditingController();
  final _scheduleEndDisplay = TextEditingController();

  List<TechnicianModel> _techs = [];
  List<ChecklistSchemaModel> _schemas = [];
  int? _techId;
  int? _schemaId;
  DateTime _start = DateTime.now().add(const Duration(hours: 1));
  DateTime _end = DateTime.now().add(const Duration(hours: 3));
  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  double? _addressLat;
  double? _addressLng;

  String _phoneCountryIso = 'US';
  String _phoneNationalDigits = '';
  String _phoneComplete = '';
  int _phoneFieldKey = 0;

  @override
  void initState() {
    super.initState();
    _load();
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

  Future<void> _load() async {
    final t = await widget.catalogRepository.listTechnicians();
    final s = await getIt<ChecklistSchemasRepository>().listSchemas();
    if (!mounted) return;
    t.fold(
      (f) => _loadError = f.message,
      (list) => _techs = list,
    );
    s.fold(
      (f) => _loadError ??= f.message,
      (list) => _schemas = list,
    );
    final edit = widget.initialForEdit;
    setState(() {
      _loading = false;
      if (edit != null) {
        final j = edit.summary;
        _customerName.text = j.customerName;
        _initPhoneFromStored(j.customerPhone);
        _phoneFieldKey++;
        _address.text = j.address;
        _addressLat = j.latitude;
        _addressLng = j.longitude;
        _description.text = j.description;
        _notes.text = j.notes;
        _start = j.scheduledStart.toLocal();
        _end = j.scheduledEnd.toLocal();
        _techId = j.assignedTechnicianId ??
            (_techs.isNotEmpty ? _techs.first.id : null);
        _schemaId = edit.checklistSchema?.id ??
            j.checklistSchemaId ??
            (_schemas.isNotEmpty ? _schemas.first.id : null);
      } else {
        _initPhoneFromStored('');
        if (_techs.isNotEmpty) _techId = _techs.first.id;
        if (_schemas.isNotEmpty) _schemaId = _schemas.first.id;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncScheduleDisplayControllers();
    });
  }

  void _syncScheduleDisplayControllers() {
    if (!mounted) return;
    final loc = Localizations.localeOf(context).toString();
    final fmt = DateFormat.yMMMEd(loc).add_jm();
    _scheduleStartDisplay.text = fmt.format(_start);
    _scheduleEndDisplay.text = fmt.format(_end);
  }

  InputDecoration _scheduleDecoration(String label) {
    final base = Theme.of(context).inputDecorationTheme;
    return InputDecoration(
      labelText: label,
      filled: base.filled,
      fillColor: base.fillColor,
      contentPadding: base.contentPadding,
      labelStyle: base.labelStyle,
      floatingLabelStyle: base.floatingLabelStyle,
      border: base.border,
      enabledBorder: base.enabledBorder,
      focusedBorder: base.focusedBorder,
      errorBorder: base.errorBorder,
      focusedErrorBorder: base.focusedErrorBorder,
      suffixIcon: const Icon(
        Icons.calendar_today_outlined,
        color: AppPallete.cypress,
        size: 20,
      ),
    );
  }

  Future<void> _pickStart() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (d == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_start),
    );
    if (time == null || !mounted) return;
    setState(() {
      _start = DateTime(d.year, d.month, d.day, time.hour, time.minute);
      if (!_end.isAfter(_start)) {
        _end = _start.add(const Duration(hours: 2));
      }
      _syncScheduleDisplayControllers();
    });
  }

  Future<void> _pickEnd() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _end,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (d == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_end),
    );
    if (time == null || !mounted) return;
    setState(() {
      _end = DateTime(d.year, d.month, d.day, time.hour, time.minute);
      _syncScheduleDisplayControllers();
    });
  }

  Future<void> _openLocationPicker() async {
    final r = await AddressLocationPickerSheet.show(
      context,
      initialQuery: _address.text.trim().isEmpty ? null : _address.text.trim(),
      initialLatitude: _addressLat,
      initialLongitude: _addressLng,
    );
    if (r != null && mounted) {
      setState(() {
        _address.text = r.displayName;
        _addressLat = r.latitude;
        _addressLng = r.longitude;
      });
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final form = _formKey.currentState;
    if (form == null) return;
    if (!form.validate()) {
      if (mounted) {
        AppToast.error(
          context,
          'Check required fields: customer name, job location, description, '
          'and a valid phone (or clear the phone field).',
          title: 'Form incomplete',
        );
      }
      return;
    }
    if (_techId == null || _schemaId == null) {
      if (mounted) {
        AppToast.error(
          context,
          _techs.isEmpty
              ? 'No technicians available. Add a technician first.'
              : _schemas.isEmpty
                  ? 'No checklist schemas. Create a schema first.'
                  : 'Choose a technician and checklist schema.',
          title: 'Missing selection',
        );
      }
      return;
    }
    setState(() => _saving = true);
    try {
      final payload = <String, dynamic>{
        'customer_name': _customerName.text.trim(),
        'customer_phone': _phoneComplete.trim(),
        'address': _address.text.trim(),
        'description': _description.text.trim(),
        'notes': _notes.text.trim(),
        'scheduled_start': _start.toUtc().toIso8601String(),
        'scheduled_end': _end.toUtc().toIso8601String(),
        'assigned_technician_id': _techId,
        'checklist_schema_id': _schemaId,
      };
      if (_addressLat != null) {
        payload['latitude'] = _quantizeCoord(_addressLat!);
      }
      if (_addressLng != null) {
        payload['longitude'] = _quantizeCoord(_addressLng!);
      }
      final edit = widget.initialForEdit;
      final res = edit == null
          ? await widget.jobsRepository.createJob(payload)
          : await widget.jobsRepository.updateJob(edit.summary.id, payload);
      if (!mounted) return;
      res.fold(
        (f) => AppToast.error(context, f.message),
        (_) => Navigator.of(context).pop(true),
      );
    } catch (e) {
      if (mounted) {
        AppToast.error(context, e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  void dispose() {
    _customerName.dispose();
    _address.dispose();
    _description.dispose();
    _notes.dispose();
    _scheduleStartDisplay.dispose();
    _scheduleEndDisplay.dispose();
    super.dispose();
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
              spaceH16,
              Text(
                widget.initialForEdit == null ? 'New job' : 'Edit job',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.cypress,
                ),
              ),
              if (widget.initialForEdit == null) ...[
                spaceH8,
                Text(
                  'Create work and assign technician.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    height: 1.35,
                    fontWeight: FontWeight.w400,
                    color: AppPallete.greyColor,
                  ),
                ),
                spaceH20,
              ],
              spaceH16,
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: CircularProgressIndicator(color: AppPallete.cypress),
                  ),
                )
              else if (_loadError != null)
                Text(
                  _loadError!,
                  style: GoogleFonts.plusJakartaSans(color: AppPallete.error),
                )
              else ...[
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<int>(
                        value: _techId,
                        decoration: const InputDecoration(labelText: 'Technician'),
                        items: _techs
                            .map(
                              (e) => DropdownMenuItem(
                                value: e.id,
                                child: Text(e.displayName),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _techId = v),
                      ),
                      spaceH12,
                      DropdownButtonFormField<int>(
                        value: _schemaId,
                        decoration:
                            const InputDecoration(labelText: 'Checklist schema'),
                        items: _schemas
                            .map(
                              (e) => DropdownMenuItem(
                                value: e.id,
                                child: Text(e.label),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _schemaId = v),
                      ),
                      spaceH12,
                      TextFormField(
                        controller: _customerName,
                        decoration:
                            const InputDecoration(labelText: 'Customer name'),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Required' : null,
                      ),
                      spaceH12,
                      IntlPhoneField(
                        key: ValueKey(_phoneFieldKey),
                        initialCountryCode: _phoneCountryIso,
                        initialValue: _phoneNationalDigits,
                        decoration: InputDecoration(
                          labelText: 'Customer phone',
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
                      spaceH12,
                      TextFormField(
                        controller: _address,
                        readOnly: true,
                        onTap: _openLocationPicker,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: 'Job location',
                          hintText: 'Tap to search address',
                          filled: inputTheme.filled,
                          fillColor: inputTheme.fillColor,
                          contentPadding: inputTheme.contentPadding,
                          labelStyle: inputTheme.labelStyle,
                          floatingLabelStyle: inputTheme.floatingLabelStyle,
                          border: inputTheme.border,
                          enabledBorder: inputTheme.enabledBorder,
                          focusedBorder: inputTheme.focusedBorder,
                          suffixIcon: const Icon(
                            Icons.location_on_outlined,
                            color: AppPallete.cypress,
                          ),
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Pick a location' : null,
                      ),
                      spaceH12,
                      TextFormField(
                        controller: _description,
                        decoration: const InputDecoration(labelText: 'Description'),
                        maxLines: 2,
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Required' : null,
                      ),
                      spaceH12,
                      TextFormField(
                        controller: _notes,
                        decoration: const InputDecoration(labelText: 'Notes'),
                        maxLines: 2,
                      ),
                      spaceH12,
                      TextFormField(
                        controller: _scheduleStartDisplay,
                        readOnly: true,
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          _pickStart();
                        },
                        decoration: _scheduleDecoration('Start'),
                      ),
                      spaceH12,
                      TextFormField(
                        controller: _scheduleEndDisplay,
                        readOnly: true,
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          _pickEnd();
                        },
                        decoration: _scheduleDecoration('End'),
                      ),
                      spaceH20,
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
                                widget.initialForEdit == null
                                    ? 'Create job'
                                    : 'Save changes',
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.w600,
                                  color: AppPallete.cypress,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
