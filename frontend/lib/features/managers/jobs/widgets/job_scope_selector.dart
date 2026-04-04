import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/features/managers/jobs/controllers/manager_jobs_controller.dart';
import 'package:fieldpulse/features/managers/jobs/models/job_list_scope.dart';
import 'package:fieldpulse/features/managers/jobs/widgets/job_date_range_sheet.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class JobScopeSelector extends StatelessWidget {
  const JobScopeSelector({super.key, required this.controller});

  final ManagerJobsController controller;

  static DateTime _only(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  Widget build(BuildContext context) {
    final loc = Localizations.localeOf(context).toString();
    final short = DateFormat.MMMd(loc);
    final rangeLabel =
        '${short.format(controller.rangeStart)} – ${short.format(controller.rangeEnd)}';
    final c = controller;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final scope in JobListScope.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        scope.shortLabel,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: c.jobListScope == scope
                              ? AppPallete.cypress
                              : AppPallete.greyColor,
                        ),
                      ),
                      selected: c.jobListScope == scope,
                      onSelected: (selected) {
                        if (selected) c.setJobListScope(scope);
                      },
                      selectedColor: AppPallete.softjade,
                      backgroundColor: AppPallete.scaffoldBg,
                      side: BorderSide(
                        color: c.jobListScope == scope
                            ? AppPallete.softjade
                            : AppPallete.fieldpulseGrey,
                      ),
                      showCheckmark: false,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                  ),
              ],
            ),
          ),
          if (c.jobListScope == JobListScope.range) ...[
            const SizedBox(height: 8),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () async {
                  final picked = await JobDateRangeSheet.show(
                    context,
                    initialStart: c.rangeStart,
                    initialEnd: c.rangeEnd,
                  );
                  if (picked != null && context.mounted) {
                    c.applyDateRange(_only(picked.start), _only(picked.end));
                  }
                },
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.date_range_outlined,
                        size: 20,
                        color: AppPallete.cypress.withValues(alpha: 0.85),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          rangeLabel,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppPallete.cypress,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: AppPallete.greyColor,
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
