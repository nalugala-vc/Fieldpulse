import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:fieldpulse/features/managers/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/features/managers/jobs/data/manager_catalog_repository.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_model.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ReassignJobSheet extends StatefulWidget {
  const ReassignJobSheet({
    super.key,
    required this.jobId,
    required this.jobsRepository,
    required this.catalogRepository,
  });

  final int jobId;
  final JobsRepository jobsRepository;
  final ManagerCatalogRepository catalogRepository;

  @override
  State<ReassignJobSheet> createState() => _ReassignJobSheetState();
}

class _ReassignJobSheetState extends State<ReassignJobSheet> {
  List<TechnicianModel> _techs = [];
  int? _techId;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await widget.catalogRepository.listTechnicians();
    if (!mounted) return;
    res.fold(
      (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
      (list) => setState(() {
        _loading = false;
        _techs = list;
        if (list.isNotEmpty) _techId = list.first.id;
      }),
    );
  }

  Future<void> _submit() async {
    if (_techId == null) return;
    setState(() => _saving = true);
    final res = await widget.jobsRepository.assignJob(widget.jobId, _techId!);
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
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
              'Reassign technician',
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
            else if (_error != null)
              Text(
                _error!,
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
                        'Assign',
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w600,
                          color: AppPallete.cypress,
                        ),
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
