import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:fieldpulse/features/managers/jobs/data/manager_catalog_repository.dart';
import 'package:fieldpulse/features/managers/jobs/views/create_job_sheet.dart';
import 'package:fieldpulse/features/managers/jobs/views/reassign_job_sheet.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class ManagerJobDetailScreen extends StatefulWidget {
  const ManagerJobDetailScreen({
    super.key,
    required this.jobId,
    this.technicianMode = false,
  });

  final int jobId;

  /// Hides edit / reassign / cancel actions (technician app shell).
  final bool technicianMode;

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
    if (d == null || d.summary.status != 'pending') return;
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

  Future<void> _confirmCancelFromDetail() async {
    final d = _detail;
    if (d == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Cancel this job?',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'The job will be marked cancelled. You can still view it in the list.',
          style: GoogleFonts.plusJakartaSans(height: 1.35),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Back',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppPallete.error,
              foregroundColor: AppPallete.cloudwhite,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel job'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await _jobs.cancelJob(d.summary.id);
    if (!mounted) return;
    r.fold(
      (f) => AppToast.error(context, f.message),
      (_) {
        AppToast.success(context, 'Job cancelled');
        _load();
      },
    );
  }

  Future<void> _reassign() async {
    final d = _detail;
    if (d == null ||
        d.summary.status == 'completed' ||
        d.summary.status == 'cancelled') {
      return;
    }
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
            color: AppPallete.cypress,
            onPressed: _load,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _loading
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
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final d = _detail!;
    final j = d.summary;
    final fmt = DateFormat.yMMMEd().add_jm();
    final canEdit = j.status == 'pending';
    final canReassign =
        j.status != 'completed' && j.status != 'cancelled';
    final canCancelJob =
        j.status == 'pending' || j.status == 'in_progress';
    final cr = d.checklistResponse;
    final readOnlyChecklist = cr != null &&
        (j.status == 'completed' ||
            j.status == 'cancelled' ||
            cr.status == 'submitted');

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (readOnlyChecklist) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppPallete.softjade.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Submitted checklist is read-only.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppPallete.cypress,
              ),
            ),
          ),
          spaceH16,
        ],
        _sectionTitle('Status'),
        Text(
          _statusLabel(j.status),
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: j.status == 'cancelled'
                ? AppPallete.error
                : AppPallete.cypress,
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
        if (cr != null) ...[
          _sectionTitle('Submitted checklist'),
          Text(
            'Status: ${cr.status}'
            '${cr.submittedAt != null ? ' · ${fmt.format(cr.submittedAt!.toLocal())}' : ''}',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: AppPallete.greyColor,
            ),
          ),
          spaceH12,
          Card(
            elevation: 0,
            color: AppPallete.cloudwhite,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppPallete.fieldpulseGrey),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (cr.fieldValues.isEmpty)
                    Text(
                      'No field values recorded.',
                      style: GoogleFonts.plusJakartaSans(
                        color: AppPallete.greyColor,
                      ),
                    )
                  else
                    ...cr.fieldValues.entries.map((e) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.key,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppPallete.greyColor,
                              ),
                            ),
                            spaceH4,
                            SelectableText(
                              e.value?.toString() ?? '—',
                              style: GoogleFonts.plusJakartaSans(fontSize: 15),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
          if (cr.mediaUploads.isNotEmpty) ...[
            spaceH16,
            _sectionTitle('Photos & signatures'),
            ...cr.mediaUploads.map(_mediaTile),
          ] else if (readOnlyChecklist) ...[
            spaceH12,
            Text(
              'No photos or signatures uploaded for this submission.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: AppPallete.greyColor,
              ),
            ),
          ],
          spaceH20,
        ],
        if (!widget.technicianMode) ...[
          spaceH12,
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: canReassign ? _reassign : null,
                  child: Text(
                    'Reassign',
                    style:
                        GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              spaceW12,
              Expanded(
                child: ElevatedButton(
                  onPressed: canEdit ? _edit : null,
                  child: Text(
                    'Edit',
                    style:
                        GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
          if (canCancelJob) ...[
            spaceH12,
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppPallete.error,
                  side: const BorderSide(color: AppPallete.error),
                ),
                onPressed: _confirmCancelFromDetail,
                child: Text(
                  'Cancel job',
                  style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
          if (!canEdit) ...[
            spaceH8,
            Text(
              j.status == 'cancelled'
                  ? 'Cancelled jobs cannot be edited.'
                  : 'Only pending jobs can be edited. Jobs in progress or completed cannot be changed here.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: AppPallete.greyColor,
                height: 1.35,
              ),
            ),
          ],
          if (!canReassign) ...[
            spaceH8,
            Text(
              j.status == 'cancelled'
                  ? 'Cancelled jobs cannot be reassigned.'
                  : 'Completed jobs cannot be reassigned.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: AppPallete.greyColor,
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _mediaTile(ChecklistMediaRef m) {
    final label =
        m.isSignature ? 'Signature · ${m.fieldKey}' : 'Photo · ${m.fieldKey}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppPallete.greyColor,
            ),
          ),
          spaceH8,
          if (m.url.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: Image.network(
                  m.url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: AppPallete.fieldpulseGrey,
                    alignment: Alignment.center,
                    child: Text(
                      'Could not load image',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: AppPallete.greyColor,
                      ),
                    ),
                  ),
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return Container(
                      color: AppPallete.fieldpulseGrey.withValues(alpha: 0.3),
                      alignment: Alignment.center,
                      child: const CircularProgressIndicator(
                        color: AppPallete.cypress,
                        strokeWidth: 2,
                      ),
                    );
                  },
                ),
              ),
            )
          else
            Text(
              'File not yet available (no URL).',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: AppPallete.greyColor,
              ),
            ),
        ],
      ),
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

  static String _statusLabel(String status) {
    switch (status) {
      case 'in_progress':
        return 'In progress';
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      default:
        return 'Pending';
    }
  }
}
