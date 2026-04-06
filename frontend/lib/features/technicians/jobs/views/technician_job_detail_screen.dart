import 'dart:async';

import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:fieldpulse/core/network/connectivity_service.dart';
import 'package:fieldpulse/core/offline/job_cache_repository.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:fieldpulse/features/technicians/jobs/views/technician_checklist_sheet.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

/// Technician-only job detail: summary, checklist progress, and fill/submit flow.
class TechnicianJobDetailScreen extends StatefulWidget {
  const TechnicianJobDetailScreen({super.key, required this.jobId});

  final int jobId;

  @override
  State<TechnicianJobDetailScreen> createState() =>
      _TechnicianJobDetailScreenState();
}

class _TechnicianJobDetailScreenState extends State<TechnicianJobDetailScreen> {
  JobDetail? _detail;
  bool _loading = true;
  String? _error;
  bool _isOfflineSummaryOnly = false;

  JobsRepository get _jobs => getIt<JobsRepository>();
  JobCacheRepository? get _cache => getIt.isRegistered<JobCacheRepository>()
      ? getIt<JobCacheRepository>()
      : null;
  ConnectivityService? get _connectivity =>
      getIt.isRegistered<ConnectivityService>()
          ? getIt<ConnectivityService>()
          : null;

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

    // Check connectivity first — skip the 30-second TCP timeout when offline
    // and serve from cache immediately.
    final isOnline =
        await (_connectivity?.hasConnection ?? Future.value(true));

    if (!isOnline) {
      await _loadFromCache(networkError: null);
      return;
    }

    final res = await _jobs.getJob(widget.jobId);
    if (!mounted) return;
    await res.fold(
      (f) => _loadFromCache(networkError: f.message),
      (d) async {
        unawaited(_cache?.cacheJobDetail(d));
        if (!mounted) return;
        setState(() {
          _loading = false;
          _detail = d;
          _isOfflineSummaryOnly = false;
        });
      },
    );
  }

  /// Tries to serve the job from local cache.  Falls back in order:
  /// full detail → summary-only → error message.
  Future<void> _loadFromCache({required String? networkError}) async {
    final cached = await _cache?.getCachedJobDetail(widget.jobId);
    if (!mounted) return;
    if (cached != null) {
      setState(() {
        _loading = false;
        _detail = cached;
        _isOfflineSummaryOnly = false;
      });
      return;
    }
    final summary = await _cache?.getCachedJobSummary(widget.jobId);
    if (!mounted) return;
    if (summary != null) {
      setState(() {
        _loading = false;
        _detail = JobDetail(summary: summary);
        _isOfflineSummaryOnly = true;
      });
      return;
    }
    setState(() {
      _loading = false;
      _error = networkError ??
          'You\'re offline and this job hasn\'t been cached yet. '
              'Connect to the internet and open the job once to enable offline access.';
    });
  }

  Future<void> _openChecklist() async {
    final d = _detail;
    if (d == null || d.checklistSchema == null) return;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.92,
        child: TechnicianChecklistSheet(jobDetail: d),
      ),
    );
    if (ok == true && mounted) await _load();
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
                        style: GoogleFonts.plusJakartaSans(
                          color: AppPallete.error,
                        ),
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
    final cr = d.checklistResponse;
    final readOnlyChecklist = cr != null &&
        (j.status == 'completed' ||
            j.status == 'cancelled' ||
            cr.status == 'submitted');
    final canFillChecklist = d.checklistSchema != null &&
        j.status != 'completed' &&
        j.status != 'cancelled' &&
        (cr == null || cr.status != 'submitted');

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (_isOfflineSummaryOnly) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              border: Border.all(color: Colors.orange.shade200),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.wifi_off_rounded,
                    size: 16, color: Colors.orange.shade700),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Offline — showing basic info. Checklist requires connectivity or a prior visit.',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: Colors.orange.shade800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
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
          _sectionTitle('Checklist'),
          Text(
            '${d.checklistSchema!.jobType} v${d.checklistSchema!.version}',
            style: GoogleFonts.plusJakartaSans(),
          ),
          spaceH16,
          if (canFillChecklist)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _openChecklist,
                style: AppTheme.primaryCtaElevatedFullWidth,
                child: Text(
                  cr == null ? 'Fill checklist' : 'Continue checklist',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700,
                    color: AppPallete.cypress,
                  ),
                ),
              ),
            ),
          spaceH20,
        ],
        if (cr != null) ...[
          _sectionTitle(
            cr.status == 'submitted'
                ? 'Submitted checklist'
                : 'Draft checklist',
          ),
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
          if (m.displayUrl.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: Image.network(
                  m.displayUrl,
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
