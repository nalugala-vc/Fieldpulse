import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/routes/app_routes.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/managers/jobs/controllers/manager_jobs_controller.dart';
import 'package:fieldpulse/features/managers/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/features/managers/jobs/data/manager_catalog_repository.dart';
import 'package:fieldpulse/features/managers/jobs/models/job_models.dart';
import 'package:fieldpulse/features/managers/jobs/views/create_job_sheet.dart';
import 'package:fieldpulse/features/managers/jobs/widgets/job_list_card.dart';
import 'package:fieldpulse/features/managers/jobs/widgets/job_search_bar.dart';
import 'package:fieldpulse/features/managers/jobs/models/job_list_group_header.dart';
import 'package:fieldpulse/features/managers/jobs/widgets/job_filter_dropdown.dart';
import 'package:fieldpulse/features/managers/jobs/widgets/job_period_picker_sheet.dart';
import 'package:fieldpulse/features/managers/jobs/widgets/jobs_calendar_header.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:heroicons/heroicons.dart';

class ManagerJobsPage extends StatelessWidget {
  const ManagerJobsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<ManagerJobsController>(
      builder: (controller) {
        final locale = Localizations.localeOf(context).toString();
        return Scaffold(
          backgroundColor: AppPallete.scaffoldBg,
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'manager_jobs_fab',
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onPressed: () => _openCreate(context, controller),
            backgroundColor: AppPallete.softjade,
            foregroundColor: AppPallete.cypress,
            icon: HeroIcon(
              HeroIcons.plus,
              size: 22,
              color: AppPallete.cypress,
            ),
            label: Text(
              'New job',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                color: AppPallete.cypress,
              ),
            ),
          ),
          body: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: AppPallete.cypress,
              onRefresh: () async {
                await controller.reloadJobList();
                await controller.refreshJobMarkersForMonth(controller.selectedDay);
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: JobsCalendarHeader(
                      selectedDay: controller.selectedDay,
                      primaryLine: controller.jobsDateHeaderLine1(locale),
                      secondaryLine: controller.jobsDateHeaderLine2(locale),
                      daysWithJobs: controller.daysWithJobs,
                      onDateSelected: controller.onDaySelected,
                      onPrimaryLineTap: () =>
                          JobPeriodPickerSheet.show(context, controller),
                      onNotificationsTap: () => context.push(
                        AppRoutePaths.managerNotifications,
                      ),
                    ),
                  ),
                  if (controller.listError != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Text(
                          controller.listError!,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            color: AppPallete.error,
                          ),
                        ),
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: JobSearchBar(
                              controller: controller.searchController,
                              onChanged: controller.onSearchChanged,
                              padding: EdgeInsets.zero,
                            ),
                          ),
                          const SizedBox(width: 8),
                          JobFilterDropdown(controller: controller),
                        ],
                      ),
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
                          controller.emptyJobsHint,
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
                            final entries = controller.groupedJobEntries;
                            final e = entries[index];
                            if (e is JobListGroupHeader) {
                              return Padding(
                                padding: EdgeInsets.only(
                                  top: index == 0 ? 0 : 16,
                                  bottom: 8,
                                ),
                                child: Text(
                                  e.label,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: e.isDateSection ? 14 : 13,
                                    fontWeight: FontWeight.w700,
                                    color: e.isDateSection
                                        ? AppPallete.cypress
                                        : AppPallete.greyColor,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              );
                            }
                            final job = e as JobSummary;
                            return JobListCard(
                              job: job,
                              onTap: () => context.pushNamed(
                                AppRouteNames.managerJobDetail,
                                pathParameters: {'jobId': '${job.id}'},
                              ),
                            );
                          },
                          childCount: controller.groupedJobEntries.length,
                        ),
                      ),
                    ),
                ],
              ),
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
      await controller.reloadJobList();
      await controller.refreshJobMarkersForMonth(controller.selectedDay);
    }
  }
}
