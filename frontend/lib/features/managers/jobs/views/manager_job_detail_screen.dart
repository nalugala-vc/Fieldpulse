import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/managers/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/features/managers/jobs/data/manager_catalog_repository.dart';
import 'package:fieldpulse/features/managers/jobs/models/job_models.dart';
import 'package:fieldpulse/features/managers/jobs/views/create_job_sheet.dart';
import 'package:fieldpulse/features/managers/jobs/views/reassign_job_sheet.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class ManagerJobDetailScreen extends StatefulWidget {
  const ManagerJobDetailScreen({super.key, required this.jobId});

  final int jobId;

  @override
  State<ManagerJobDetailScreen> createState() => _ManagerJobDetailScreenState();
}

class _ManagerJobDetailScreenState extends State<ManagerJobDetailScreen> {
  JobDetail? _detail;
  bool _loading = true;
  String? _error;

  JobsRepository get _jobs => getIt<JobsRepository>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await _jobs.getJob(widget.jobId);
    if (!mounted) return;
    res.fold(
      (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
      (d) => setState(() {
        _loading = false;
        _detail = d;
      }),
    );
  }

  Future<void> _edit() async {
    final d = _detail;
    if (d == null) return;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPallete.scaffoldBg,
      builder: (ctx) => CreateJobSheet(
        jobsRepository: _jobs,
        catalogRepository: getIt<ManagerCatalogRepository>(),
        initialForEdit: d,
      ),
    );
    if (ok == true && mounted) {
      AppToast.success(context, 'Job updated');
      await _load();
    }
  }

  Future<void> _reassign() async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPallete.scaffoldBg,
      builder: (ctx) => ReassignJobSheet(
        jobId: widget.jobId,
        jobsRepository: _jobs,
        catalogRepository: getIt<ManagerCatalogRepository>(),
      ),
    );
    if (ok == true && mounted) {
      AppToast.success(context, 'Technician updated');
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPallete.scaffoldBg,
      appBar: AppBar(
        title: Text(
          'Job #${widget.jobId}',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppPallete.cypress),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(color: AppPallete.error),
                    ),
                  ),
                )
              : _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final d = _detail!;
    final j = d.summary;
    final fmt = DateFormat.yMMMEd().add_jm();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _sectionTitle('Status'),
        Text(
          j.status.replaceAll('_', ' '),
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppPallete.cypress,
          ),
        ),
        spaceH20,
        _sectionTitle('Schedule'),
        Text(
          '${fmt.format(j.scheduledStart.toLocal())} → ${fmt.format(j.scheduledEnd.toLocal())}',
          style: GoogleFonts.plusJakartaSans(fontSize: 15, height: 1.4),
        ),
        spaceH20,
        _sectionTitle('Customer'),
        Text(
          j.customerName,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (j.customerPhone.isNotEmpty) ...[
          spaceH6,
          Text(j.customerPhone, style: GoogleFonts.plusJakartaSans()),
        ],
        spaceH20,
        _sectionTitle('Address'),
        Text(j.address, style: GoogleFonts.plusJakartaSans(height: 1.4)),
        spaceH20,
        _sectionTitle('Description'),
        Text(j.description, style: GoogleFonts.plusJakartaSans(height: 1.4)),
        spaceH20,
        _sectionTitle('Notes'),
        Text(
          j.notes.isEmpty ? '—' : j.notes,
          style: GoogleFonts.plusJakartaSans(height: 1.4),
        ),
        spaceH20,
        if (d.checklistSchema != null) ...[
          _sectionTitle('Checklist schema'),
          Text(
            '${d.checklistSchema!.jobType} v${d.checklistSchema!.version}',
            style: GoogleFonts.plusJakartaSans(),
          ),
          spaceH20,
        ],
        if (d.checklistResponse != null) ...[
          _sectionTitle('Submitted checklist'),
          Text(
            'Status: ${d.checklistResponse!.status}',
            style: GoogleFonts.plusJakartaSans(),
          ),
          spaceH8,
          Text(
            d.checklistResponse!.fieldValues.toString(),
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: AppPallete.greyColor,
            ),
          ),
          spaceH20,
        ],
        spaceH12,
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _reassign,
                child: Text(
                  'Reassign',
                  style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            spaceW12,
            Expanded(
              child: ElevatedButton(
                onPressed: d.isPending ? _edit : null,
                child: Text(
                  'Edit',
                  style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
        if (!d.isPending) ...[
          spaceH8,
          Text(
            'Editing is only allowed while the job is pending.',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: AppPallete.greyColor,
            ),
          ),
        ],
      ],
    );
  }

  Widget _sectionTitle(String t) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        t,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppPallete.greyColor,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
