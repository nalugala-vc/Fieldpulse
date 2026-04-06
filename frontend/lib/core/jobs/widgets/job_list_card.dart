import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

bool jobSummaryIsOverdue(JobSummary job) {
  if (job.status == 'completed' || job.status == 'cancelled') return false;
  return job.scheduledEnd.isBefore(DateTime.now());
}

class JobListCard extends StatelessWidget {
  const JobListCard({
    super.key,
    required this.job,
    required this.onTap,
  });

  final JobSummary job;
  final VoidCallback onTap;

  String get _statusLabel {
    switch (job.status) {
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

  Color get _statusColor {
    switch (job.status) {
      case 'in_progress':
        return AppPallete.cypress;
      case 'completed':
        return AppPallete.greyColor;
      case 'cancelled':
        return AppPallete.error;
      default:
        return AppPallete.softjade;
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeFmt = DateFormat.jm();
    final overdue = jobSummaryIsOverdue(job);
    return RepaintBoundary(
      child: Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: AppPallete.cloudwhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: overdue ? AppPallete.error : AppPallete.fieldpulseGrey,
          width: overdue ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      job.customerName,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppPallete.cypress,
                      ),
                    ),
                  ),
                  if (overdue) ...[
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppPallete.error.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Overdue',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppPallete.error,
                        ),
                      ),
                    ),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _statusColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _statusLabel,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppPallete.cypress,
                      ),
                    ),
                  ),
                ],
              ),
              spaceH6,
              Text(
                '${timeFmt.format(job.scheduledStart.toLocal())} – ${timeFmt.format(job.scheduledEnd.toLocal())}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: AppPallete.greyColor,
                ),
              ),
              spaceH4,
              Text(
                job.address,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  height: 1.35,
                  color: AppPallete.black,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
