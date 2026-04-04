import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:fieldpulse/features/technicians/jobs/models/technician_job_timeline_kind.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:timelines_plus/timelines_plus.dart';

/// Technician "today" list using [timelines_plus] (pub.dev: `timelines_plus`).
class TechnicianJobsTimeline extends StatelessWidget {
  const TechnicianJobsTimeline({
    super.key,
    required this.jobs,
    required this.now,
    required this.onJobTap,
    this.shrinkWrap = false,
    this.physics,
  });

  final List<JobSummary> jobs;
  final DateTime now;
  final ValueChanged<JobSummary> onJobTap;
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    if (jobs.isEmpty) {
      return const SizedBox.shrink();
    }

    final scrollPhysics = physics ??
        (shrinkWrap
            ? const NeverScrollableScrollPhysics()
            : const AlwaysScrollableScrollPhysics());

    return Timeline.tileBuilder(
      theme: TimelineThemeData(
        direction: Axis.vertical,
        color: AppPallete.softjade,
        nodePosition: 0,
        nodeItemOverlap: true,
        indicatorPosition: 0.5,
        indicatorTheme: const IndicatorThemeData(size: 14),
        connectorTheme: const ConnectorThemeData(
          thickness: 2,
          color: AppPallete.softjade,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      shrinkWrap: shrinkWrap,
      physics: scrollPhysics,
      builder: TimelineTileBuilder.connected(
        connectionDirection: ConnectionDirection.after,
        itemCount: jobs.length,
        contentsAlign: ContentsAlign.basic,
        oppositeContentsBuilder: (_, __) => const SizedBox.shrink(),
        contentsBuilder: (context, index) {
          final job = jobs[index];
          return Padding(
            padding: const EdgeInsets.only(left: 10, bottom: 14, top: 2),
            child: _TimelineJobCard(
              job: job,
              now: now,
              onTap: () => onJobTap(job),
            ),
          );
        },
        indicatorBuilder: (context, index) {
          final job = jobs[index];
          final kind = technicianTimelineKindFor(job, now);
          return ContainerIndicator(
            size: 14,
            child: _TimelineCheckbox(
              kind: kind,
              accent: AppPallete.cypress,
            ),
          );
        },
        connectorBuilder: (_, index, __) => SolidLineConnector(
          color: _segmentConnectorColor(jobs, now, index),
          thickness: 2,
        ),
      ),
    );
  }
}

/// Line between job [upperIndex] and [upperIndex + 1]; red if either side is overdue.
Color _segmentConnectorColor(
  List<JobSummary> jobs,
  DateTime now,
  int upperIndex,
) {
  if (jobs.isEmpty || upperIndex < 0 || upperIndex + 1 >= jobs.length) {
    return AppPallete.softjade;
  }
  final a = technicianTimelineKindFor(jobs[upperIndex], now);
  final b = technicianTimelineKindFor(jobs[upperIndex + 1], now);
  if (a == TechnicianJobTimelineKind.overdue ||
      b == TechnicianJobTimelineKind.overdue) {
    return AppPallete.error;
  }
  return AppPallete.softjade;
}

class _TimelineJobCard extends StatelessWidget {
  const _TimelineJobCard({
    required this.job,
    required this.now,
    required this.onTap,
  });

  final JobSummary job;
  final DateTime now;
  final VoidCallback onTap;

  static const Color _accent = AppPallete.cypress;
  static final Color _inactiveBg = AppPallete.softjade.withValues(alpha: 0.2);

  @override
  Widget build(BuildContext context) {
    final timeFmt = DateFormat.jm();
    final startLocal = job.scheduledStart.toLocal();
    final muted = AppPallete.greyColor;
    final kind = technicianTimelineKindFor(job, now);
    final isHighlighted = technicianTimelineCardHighlighted(kind);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isHighlighted ? _accent : _inactiveBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isHighlighted
                  ? _accent
                  : AppPallete.fieldpulseGrey.withValues(alpha: 0.6),
              width: 1,
            ),
            boxShadow: isHighlighted
                ? [
                    BoxShadow(
                      color: _accent.withValues(alpha: 0.35),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      job.customerName,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: isHighlighted ? Colors.white : AppPallete.black,
                      ),
                    ),
                  ),
                  Text(
                    timeFmt.format(startLocal),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isHighlighted
                          ? Colors.white.withValues(alpha: 0.92)
                          : muted,
                    ),
                  ),
                ],
              ),
              if (job.address.isNotEmpty || job.description.isNotEmpty) ...[
                spaceH6,
                Text(
                  job.description.isNotEmpty ? job.description : job.address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    height: 1.35,
                    color: isHighlighted
                        ? Colors.white.withValues(alpha: 0.9)
                        : muted,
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

/// Circular checkbox on the rail: unchecked (pending), red checked (outdated), green checked (done).
class _TimelineCheckbox extends StatelessWidget {
  const _TimelineCheckbox({
    required this.kind,
    required this.accent,
  });

  final TechnicianJobTimelineKind kind;
  final Color accent;

  static const Color _green = Color(0xFF16A34A);
  static const Color _red = Color(0xFFDC2626);

  static const double _outer = 14;
  static const double _border = 2;

  @override
  Widget build(BuildContext context) {
    switch (kind) {
      case TechnicianJobTimelineKind.completed:
        return Container(
          width: _outer,
          height: _outer,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: _green,
          ),
          alignment: Alignment.center,
          child: const Icon(Icons.check_rounded, size: 9, color: Colors.white),
        );
      case TechnicianJobTimelineKind.overdue:
        return Container(
          width: _outer,
          height: _outer,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: _red,
          ),
          alignment: Alignment.center,
          child: const Icon(Icons.check_rounded, size: 9, color: Colors.white),
        );
      case TechnicianJobTimelineKind.active:
        return Container(
          width: _outer,
          height: _outer,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: accent, width: _border),
          ),
        );
      case TechnicianJobTimelineKind.upcoming:
        return Container(
          width: _outer,
          height: _outer,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: accent.withValues(alpha: 0.55),
              width: _border,
            ),
          ),
        );
      case TechnicianJobTimelineKind.cancelled:
        return Container(
          width: _outer,
          height: _outer,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppPallete.greyColor.withValues(alpha: 0.65),
              width: _border,
            ),
          ),
        );
    }
  }
}
