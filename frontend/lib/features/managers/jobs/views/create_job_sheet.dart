import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/features/managers/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/features/managers/jobs/data/manager_catalog_repository.dart';
import 'package:fieldpulse/features/managers/jobs/models/checklist_schema_model.dart';
import 'package:fieldpulse/features/managers/jobs/models/job_models.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_model.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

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
  final _customerPhone = TextEditingController();
  final _address = TextEditingController();
  final _description = TextEditingController();
  final _notes = TextEditingController();

  List<TechnicianModel> _techs = [];
  List<ChecklistSchemaModel> _schemas = [];
  int? _techId;
  int? _schemaId;
  DateTime _start = DateTime.now().add(const Duration(hours: 1));
  DateTime _end = DateTime.now().add(const Duration(hours: 3));
  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final t = await widget.catalogRepository.listTechnicians();
    final s = await widget.catalogRepository.listChecklistSchemas();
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
        _customerPhone.text = j.customerPhone;
        _address.text = j.address;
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
        if (_techs.isNotEmpty) _techId = _techs.first.id;
        if (_schemas.isNotEmpty) _schemaId = _schemas.first.id;
      }
    });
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
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_techId == null || _schemaId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose technician and checklist schema.')),
      );
      return;
    }
    setState(() => _saving = true);
    final payload = {
      'customer_name': _customerName.text.trim(),
      'customer_phone': _customerPhone.text.trim(),
      'address': _address.text.trim(),
      'description': _description.text.trim(),
      'notes': _notes.text.trim(),
      'scheduled_start': _start.toUtc().toIso8601String(),
      'scheduled_end': _end.toUtc().toIso8601String(),
      'assigned_technician_id': _techId,
      'checklist_schema_id': _schemaId,
    };
    final edit = widget.initialForEdit;
    final res = edit == null
        ? await widget.jobsRepository.createJob(payload)
        : await widget.jobsRepository.updateJob(edit.summary.id, payload);
    if (!mounted) return;
    setState(() => _saving = false);
    res.fold(
      (f) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(f.message)),
      ),
      (_) => Navigator.of(context).pop(true),
    );
  }

  @override
  void dispose() {
    _customerName.dispose();
    _customerPhone.dispose();
    _address.dispose();
    _description.dispose();
    _notes.dispose();
    super.dispose();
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
              spaceH16,
              Text(
                widget.initialForEdit == null ? 'New job' : 'Edit job',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppPallete.cypress,
                ),
              ),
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
                  decoration: const InputDecoration(labelText: 'Checklist schema'),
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
                  decoration: const InputDecoration(labelText: 'Customer name'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                spaceH12,
                TextFormField(
                  controller: _customerPhone,
                  decoration: const InputDecoration(labelText: 'Customer phone'),
                ),
                spaceH12,
                TextFormField(
                  controller: _address,
                  decoration: const InputDecoration(labelText: 'Address'),
                  maxLines: 2,
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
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
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Start',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                      color: AppPallete.cypress,
                    ),
                  ),
                  subtitle: Text(_start.toLocal().toString()),
                  trailing: const Icon(Icons.schedule, color: AppPallete.cypress),
                  onTap: _pickStart,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'End',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                      color: AppPallete.cypress,
                    ),
                  ),
                  subtitle: Text(_end.toLocal().toString()),
                  trailing: const Icon(Icons.schedule, color: AppPallete.cypress),
                  onTap: _pickEnd,
                ),
                spaceH20,
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                  ),
                  onPressed: _saving ? null : _submit,
                  child: _saving
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppPallete.cloudwhite,
                          ),
                        )
                      : Text(
                          widget.initialForEdit == null
                              ? 'Create job'
                              : 'Save changes',
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w600,
                          ),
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
