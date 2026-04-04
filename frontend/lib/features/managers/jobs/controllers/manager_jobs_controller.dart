import 'dart:async';

import 'package:fieldpulse/core/controller/base_controller.dart';
import 'package:fieldpulse/core/utils/failure/app_failure.dart';
import 'package:fieldpulse/core/jobs/contracts/job_filter_host.dart';
import 'package:fieldpulse/core/jobs/contracts/job_list_period_selection_host.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/jobs/models/job_filter_option.dart';
import 'package:fieldpulse/core/jobs/models/job_list_group_header.dart';
import 'package:fieldpulse/core/jobs/models/job_list_scope.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:flutter/material.dart';
import 'package:fpdart/fpdart.dart';
import 'package:intl/intl.dart';

class ManagerJobsController extends BaseController
    implements JobListPeriodSelectionHost, JobFilterHost {
  ManagerJobsController({
    required JobsRepository jobsRepository,
  }) : _jobsRepository = jobsRepository;

  final JobsRepository _jobsRepository;

  String? listError;

  @override
  void setBusy(bool value) {
    super.setBusy(value);
    update();
  }

  @override
  void onReady() {
    super.onReady();
    unawaited(reloadJobList());
    unawaited(refreshJobMarkersForMonth(selectedDay));
  }

  DateTime selectedDay = DateTime.now();

  JobListScope jobListScope = JobListScope.day;

  /// Default: last 7 days ending today (date-only). Field initializers run for every
  /// instance so this stays valid across hot reload (unlike `late` + ctor body).
  DateTime rangeEnd = ManagerJobsController._dateOnly(DateTime.now());

  DateTime rangeStart =
      ManagerJobsController._dateOnly(DateTime.now()).subtract(const Duration(days: 6));

  /// When true, every loaded job passes the status filter. Disables specific checkboxes in UI.
  bool showAllJobFilters = true;

  /// OR-matched when [showAllJobFilters] is false. At least one option stays on.
  final Set<JobFilterOption> activeJobFilters = {};

  final searchController = TextEditingController();

  List<JobSummary> _allLoadedJobs = [];
  List<JobSummary> visibleJobs = [];

  final Set<DateTime> daysWithJobs = {};

  static DateTime _dateOnly(DateTime d) =>
      DateTime(d.year, d.month, d.day);

  /// Headers and jobs for the list UI.
  List<Object> get groupedJobEntries {
    if (jobListScope == JobListScope.day) {
      const order = ['pending', 'in_progress', 'completed', 'cancelled'];
      const labels = <String, String>{
        'pending': 'Pending',
        'in_progress': 'In progress',
        'completed': 'Completed',
        'cancelled': 'Cancelled',
      };
      final grouped = {for (final s in order) s: <JobSummary>[]};
      for (final j in visibleJobs) {
        final k = grouped.containsKey(j.status) ? j.status : 'pending';
        grouped[k]!.add(j);
      }
      for (final list in grouped.values) {
        list.sort(
          (a, b) => a.scheduledStart.compareTo(b.scheduledStart),
        );
      }
      final out = <Object>[];
      for (final s in order) {
        final list = grouped[s]!;
        if (list.isEmpty) continue;
        out.add(JobListGroupHeader(labels[s]!));
        out.addAll(list);
      }
      return out;
    }

    final sorted = List<JobSummary>.of(visibleJobs)
      ..sort((a, b) => a.scheduledStart.compareTo(b.scheduledStart));
    final out = <Object>[];
    DateTime? lastHeaderDay;
    final headerFmt = DateFormat.yMMMEd();
    for (final j in sorted) {
      final local = j.scheduledStart.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      if (lastHeaderDay == null || day != lastHeaderDay) {
        lastHeaderDay = day;
        out.add(
          JobListGroupHeader(
            headerFmt.format(day),
            isDateSection: true,
          ),
        );
      }
      out.add(j);
    }
    return out;
  }

  Future<void> refreshJobMarkersForMonth(DateTime month) async {
    final first = DateTime(month.year, month.month, 1);
    final last = DateTime(month.year, month.month + 1, 0);
    final from = DateFormat("yyyy-MM-dd'T'00:00:00").format(first);
    final to = DateFormat("yyyy-MM-dd'T'23:59:59").format(last);
    final result = await _jobsRepository.listJobsInRange(
      scheduledFromIso: from,
      scheduledToIso: to,
    );
    result.fold((_) {}, (list) {
      daysWithJobs.removeWhere(
        (d) => d.year == month.year && d.month == month.month,
      );
      for (final j in list) {
        final local = j.scheduledStart.toLocal();
        daysWithJobs.add(DateTime(local.year, local.month, local.day));
      }
      update();
    });
  }

  (String, String) _scheduledIsoBoundsForMultiDayScope() {
    final fmt0 = DateFormat("yyyy-MM-dd'T'00:00:00");
    final fmt1 = DateFormat("yyyy-MM-dd'T'23:59:59");
    switch (jobListScope) {
      case JobListScope.range:
        return (fmt0.format(rangeStart), fmt1.format(rangeEnd));
      case JobListScope.month:
        final first = DateTime(selectedDay.year, selectedDay.month, 1);
        final last = DateTime(selectedDay.year, selectedDay.month + 1, 0);
        return (fmt0.format(first), fmt1.format(last));
      case JobListScope.year:
        final first = DateTime(selectedDay.year, 1, 1);
        final last = DateTime(selectedDay.year, 12, 31);
        return (fmt0.format(first), fmt1.format(last));
      case JobListScope.day:
        throw StateError('day scope uses listJobsForDate');
    }
  }

  Future<void> reloadJobList() async {
    setBusy(true);
    update();

    if (jobListScope == JobListScope.day) {
      final startDay = _dateOnly(selectedDay);
      final result = await _jobsRepository.listJobsForLocalCalendarDay(
        dateOnlyLocal: startDay,
      );
      result.fold(
        (f) {
          listError = f.message;
          _allLoadedJobs = [];
          visibleJobs = [];
        },
        (list) {
          listError = null;
          _allLoadedJobs = list;
          _recomputeVisibleJobs();
        },
      );
    } else {
      final bounds = _scheduledIsoBoundsForMultiDayScope();
      final result = await _jobsRepository.listJobsInRange(
        scheduledFromIso: bounds.$1,
        scheduledToIso: bounds.$2,
      );
      result.fold(
        (f) {
          listError = f.message;
          _allLoadedJobs = [];
          visibleJobs = [];
        },
        (list) {
          listError = null;
          _allLoadedJobs = list;
          _recomputeVisibleJobs();
        },
      );
    }

    setBusy(false);
    update();
  }

  /// Backwards-compatible name for pull-to-refresh and after create.
  Future<void> loadJobsForSelectedDay() => reloadJobList();

  /// Applies scope + anchor from the header period picker (day / range / month / year).
  void applyJobPeriodSelection({
    required JobListScope scope,
    DateTime? anchorDay,
    DateTime? from,
    DateTime? to,
  }) {
    jobListScope = scope;
    switch (scope) {
      case JobListScope.day:
        selectedDay = _dateOnly(anchorDay!);
        break;
      case JobListScope.range:
        var a = _dateOnly(from!);
        var b = _dateOnly(to!);
        if (b.isBefore(a)) {
          final t = a;
          a = b;
          b = t;
        }
        rangeStart = a;
        rangeEnd = b;
        selectedDay = b;
        break;
      case JobListScope.month:
        final d = anchorDay!;
        selectedDay = DateTime(d.year, d.month, 1);
        break;
      case JobListScope.year:
        final d = anchorDay!;
        selectedDay = DateTime(d.year, 1, 1);
        break;
    }
    unawaited(reloadJobList());
    unawaited(refreshJobMarkersForMonth(selectedDay));
    update();
  }

  /// Top line under the jobs header (full date, range, month name, or year).
  String jobsDateHeaderLine1(String locale) {
    final fmtLong = DateFormat.yMMMMd(locale);
    final fmtMed = DateFormat.yMMMd(locale);
    final fmtMonth = DateFormat.yMMMM(locale);
    switch (jobListScope) {
      case JobListScope.day:
        return fmtLong.format(_dateOnly(selectedDay));
      case JobListScope.range:
        return '${fmtMed.format(rangeStart)} – ${fmtMed.format(rangeEnd)}';
      case JobListScope.month:
        return fmtMonth.format(DateTime(selectedDay.year, selectedDay.month));
      case JobListScope.year:
        return '${selectedDay.year}';
    }
  }

  /// Second line: contextual label (Today, weekday, Date range, etc.).
  String jobsDateHeaderLine2(String locale) {
    final d = _dateOnly(selectedDay);
    final today = _dateOnly(DateTime.now());
    switch (jobListScope) {
      case JobListScope.day:
        if (d == today) return 'Today';
        return DateFormat.EEEE(locale).format(d);
      case JobListScope.range:
        return 'Date range';
      case JobListScope.month:
        final now = DateTime.now();
        if (d.year == now.year && d.month == now.month) return 'This month';
        return 'Month view';
      case JobListScope.year:
        if (d.year == today.year) return 'This year';
        return 'Year view';
    }
  }

  /// Tapping a day on the horizontal strip always switches to single-day view.
  void onDaySelected(DateTime selected) {
    selectedDay = _dateOnly(selected);
    jobListScope = JobListScope.day;
    unawaited(reloadJobList());
    unawaited(refreshJobMarkersForMonth(selectedDay));
    update();
  }

  void setJobFiltersAll() {
    showAllJobFilters = true;
    activeJobFilters.clear();
    _recomputeVisibleJobs();
  }

  /// Turning off "All" selects every specific filter so the list stays full until the user narrows.
  void exitAllFiltersMode() {
    showAllJobFilters = false;
    activeJobFilters
      ..clear()
      ..addAll(JobFilterOption.values);
    _recomputeVisibleJobs();
  }

  void addJobFilter(JobFilterOption o) {
    if (showAllJobFilters) return;
    activeJobFilters.add(o);
    _recomputeVisibleJobs();
  }

  void removeJobFilter(JobFilterOption o) {
    if (showAllJobFilters || activeJobFilters.length <= 1) return;
    activeJobFilters.remove(o);
    _recomputeVisibleJobs();
  }

  void onSearchChanged() => _recomputeVisibleJobs();

  String get emptyJobsHint {
    if (_allLoadedJobs.isEmpty) {
      switch (jobListScope) {
        case JobListScope.day:
          return 'No jobs on this day.';
        case JobListScope.range:
          return 'No jobs in this date range.';
        case JobListScope.month:
          return 'No jobs this month.';
        case JobListScope.year:
          return 'No jobs this year.';
      }
    }
    if (searchController.text.trim().isNotEmpty) {
      return 'No jobs match your search.';
    }
    if (!showAllJobFilters) {
      return 'No jobs match the selected filters.';
    }
    return 'No jobs in this view.';
  }

  static bool _jobIsOutdated(JobSummary j) {
    if (j.status == 'completed' || j.status == 'cancelled') return false;
    return j.scheduledEnd.toLocal().isBefore(DateTime.now());
  }

  bool _jobMatchesActiveFilters(JobSummary j) {
    if (showAllJobFilters) return true;
    for (final f in activeJobFilters) {
      switch (f) {
        case JobFilterOption.pending:
          if (j.status == 'pending') return true;
          break;
        case JobFilterOption.inProgress:
          if (j.status == 'in_progress') return true;
          break;
        case JobFilterOption.completed:
          if (j.status == 'completed') return true;
          break;
        case JobFilterOption.outdated:
          if (_jobIsOutdated(j)) return true;
          break;
        case JobFilterOption.cancelled:
          if (j.status == 'cancelled') return true;
          break;
      }
    }
    return false;
  }

  /// Cancels a pending or in-progress job, then reloads the list and calendar dots.
  Future<Either<AppFailure, Unit>> cancelJob(int jobId) async {
    final res = await _jobsRepository.cancelJob(jobId);
    if (res.isLeft()) return res;
    await reloadJobList();
    unawaited(refreshJobMarkersForMonth(selectedDay));
    return res;
  }

  void _recomputeVisibleJobs() {
    Iterable<JobSummary> list = _allLoadedJobs.where(_jobMatchesActiveFilters);
    final q = searchController.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((j) => _jobMatchesQuery(j, q));
    }
    visibleJobs = list.toList();
    update();
  }

  bool _jobMatchesQuery(JobSummary j, String q) {
    if (j.customerName.toLowerCase().contains(q)) return true;
    if (j.address.toLowerCase().contains(q)) return true;
    if (j.description.toLowerCase().contains(q)) return true;
    if (j.customerPhone.toLowerCase().contains(q)) return true;
    if ('${j.id}'.contains(q)) return true;
    final tech = (j.assignedTechnicianName ?? '').toLowerCase();
    if (tech.contains(q)) return true;
    return false;
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }
}
