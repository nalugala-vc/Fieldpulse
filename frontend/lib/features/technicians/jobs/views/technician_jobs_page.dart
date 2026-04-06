import 'package:fieldpulse/core/routes/app_routes.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/jobs/models/job_list_group_header.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:fieldpulse/core/jobs/widgets/job_filter_dropdown.dart';
import 'package:fieldpulse/core/jobs/widgets/job_list_card.dart';
import 'package:fieldpulse/core/jobs/widgets/job_period_picker_sheet.dart';
import 'package:fieldpulse/core/jobs/widgets/job_search_bar.dart';
import 'package:fieldpulse/core/jobs/widgets/jobs_calendar_header.dart';
import 'package:fieldpulse/features/technicians/jobs/controllers/technician_jobs_controller.dart';
import 'package:fieldpulse/features/technicians/jobs/widgets/technician_jobs_timeline.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

class TechnicianJobsPage extends StatefulWidget {
  const TechnicianJobsPage({super.key});

  @override
  State<TechnicianJobsPage> createState() => _TechnicianJobsPageState();
}

class _TechnicianJobsPageState extends State<TechnicianJobsPage> {
  DateTime _tickNow = DateTime.now();
  late final ScrollController _scrollController;

  void _openJob(BuildContext context, JobSummary job) {
    if (job.status == 'pending') {
      context.push(AppRoutePaths.technicianJobNavigate(job.id));
    } else {
      context.push(AppRoutePaths.technicianJob(job.id));
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScroll);
    _scheduleClock();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final pos = _scrollController.position;
    // Trigger load-more when within 300px of the bottom.
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      Get.find<TechnicianJobsController>().loadMore();
    }
  }

  void _scheduleClock() {
    Future<void>.delayed(const Duration(seconds: 30), () {
      if (!mounted) return;
      setState(() => _tickNow = DateTime.now());
      _scheduleClock();
    });
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<TechnicianJobsController>(
      builder: (controller) {
        final locale = Localizations.localeOf(context).toString();
        final timeline = controller.showTimelineForSelectedDay;

        return Scaffold(
          backgroundColor: AppPallete.scaffoldBg,
          body: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: AppPallete.cypress,
              onRefresh: () async {
                await controller.reloadJobList();
                await controller.refreshJobMarkersForMonth(
                  controller.selectedDay,
                );
              },
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: JobsCalendarHeader(
                      selectedDay: controller.selectedDay,
                      primaryLine: controller.jobsDateHeaderLine1(locale),
                      secondaryLine: controller.jobsDateHeaderLine2(locale),
                      daysWithJobs: controller.daysWithJobs,
                      onDateSelected: controller.onDaySelected,
                      onPrimaryLineTap:
                          () => JobPeriodPickerSheet.show(context, controller),
                      onNotificationsTap:
                          () => context.push(
                            AppRoutePaths.technicianNotifications,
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
                        child: CircularProgressIndicator(
                          color: AppPallete.cypress,
                        ),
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
                  else if (timeline)
                    SliverToBoxAdapter(
                      child: TechnicianJobsTimeline(
                        shrinkWrap: true,
                        jobs: controller.timelineOrderedJobs,
                        now: _tickNow,
                        onJobTap: (job) => _openJob(context, job),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate((context, index) {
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
                                  color:
                                      e.isDateSection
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
                            onTap: () => _openJob(context, job),
                          );
                        }, childCount: controller.groupedJobEntries.length),
                      ),
                    ),

                  // Load-more footer — spinner while fetching, padding when done.
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: controller.isLoadingMore ? 72 : 84,
                      child:
                          controller.isLoadingMore
                              ? const Center(
                                child: CircularProgressIndicator(
                                  color: AppPallete.cypress,
                                  strokeWidth: 2.5,
                                ),
                              )
                              : const SizedBox.shrink(),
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
}
