import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/routes/app_routes.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/managers/jobs/controllers/manager_jobs_controller.dart';
import 'package:fieldpulse/features/managers/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/features/managers/jobs/data/manager_catalog_repository.dart';
import 'package:fieldpulse/features/managers/jobs/views/create_job_sheet.dart';
import 'package:fieldpulse/features/managers/jobs/widgets/job_list_card.dart';
import 'package:fieldpulse/features/managers/jobs/widgets/job_search_bar.dart';
import 'package:fieldpulse/features/managers/jobs/widgets/job_status_filter_chips.dart';
import 'package:fieldpulse/features/managers/jobs/widgets/jobs_calendar_header.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:heroicons/heroicons.dart';
import 'package:intl/intl.dart';

class ManagerJobsPage extends StatelessWidget {
  const ManagerJobsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<ManagerJobsController>(
      builder: (controller) {
        return Scaffold(
          backgroundColor: AppPallete.scaffoldBg,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openCreate(context, controller),
            backgroundColor: AppPallete.cypress,
            foregroundColor: AppPallete.cloudwhite,
            icon: const HeroIcon(HeroIcons.plus, size: 22),
            label: Text(
              'New job',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
            ),
          ),
          body: RefreshIndicator(
            color: AppPallete.cypress,
            onRefresh: () async {
              await controller.loadJobsForSelectedDay();
              await controller.refreshJobMarkersForMonth(controller.focusedDay);
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: JobsCalendarHeader(
                    focusedDay: controller.focusedDay,
                    selectedDay: controller.selectedDay,
                    daysWithJobs: controller.daysWithJobs,
                    onDaySelected: controller.onDaySelected,
                    onPageChanged: controller.onPageChanged,
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat.yMMMEd().format(controller.selectedDay),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppPallete.cypress,
                          ),
                        ),
                        if (controller.listError != null) ...[
                          spaceH8,
                          Text(
                            controller.listError!,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              color: AppPallete.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: JobSearchBar(
                    controller: controller.searchController,
                    onChanged: controller.onSearchChanged,
                  ),
                ),
                SliverToBoxAdapter(
                  child: JobStatusFilterChips(
                    selected: controller.statusFilter,
                    onSelect: controller.setStatusFilter,
                  ),
                ),
                if (controller.isLoading.value)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: CircularProgressIndicator(color: AppPallete.cypress),
                    ),
                  )
                else if (controller.visibleJobs.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Text(
                        'No jobs for this day.',
                        style: GoogleFonts.plusJakartaSans(
                          color: AppPallete.greyColor,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final job = controller.visibleJobs[index];
                          return JobListCard(
                            job: job,
                            onTap: () => context.pushNamed(
                              AppRouteNames.managerJobDetail,
                              pathParameters: {'jobId': '${job.id}'},
                            ),
                          );
                        },
                        childCount: controller.visibleJobs.length,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openCreate(
    BuildContext context,
    ManagerJobsController controller,
  ) async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPallete.scaffoldBg,
      builder: (ctx) => CreateJobSheet(
        jobsRepository: getIt<JobsRepository>(),
        catalogRepository: getIt<ManagerCatalogRepository>(),
      ),
    );
    if (created == true && context.mounted) {
      AppToast.success(context, 'Job created');
      await controller.loadJobsForSelectedDay();
      await controller.refreshJobMarkersForMonth(controller.focusedDay);
    }
  }
}
