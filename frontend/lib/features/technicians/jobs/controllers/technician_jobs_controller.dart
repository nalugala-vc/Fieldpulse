import 'dart:async';

import 'package:fieldpulse/core/controller/base_controller.dart';
import 'package:fieldpulse/core/offline/job_cache_repository.dart';
import 'package:fieldpulse/core/session/session_store.dart';
import 'package:fieldpulse/core/jobs/contracts/job_filter_host.dart';
import 'package:fieldpulse/core/jobs/contracts/job_list_period_selection_host.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/jobs/models/job_filter_option.dart';
import 'package:fieldpulse/core/jobs/models/job_list_group_header.dart';
import 'package:fieldpulse/core/jobs/models/job_list_scope.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Technician jobs list / timeline — MVVM controller (mirrors manager jobs, scoped to signed-in user).
class TechnicianJobsController extends BaseController
    implements JobListPeriodSelectionHost, JobFilterHost {
  TechnicianJobsController({
    required JobsRepository jobsRepository,
    required SessionStore sessionStore,
    JobCacheRepository? cacheRepository,
  })  : _jobsRepository = jobsRepository,
        _sessionStore = sessionStore,
        _cacheRepository = cacheRepository;

  final JobsRepository _jobsRepository;
  final SessionStore _sessionStore;
  final JobCacheRepository? _cacheRepository;

  /// True when the last job-list load was served from local cache (offline).
  bool isShowingCachedData = false;

  String? listError;

  int? get _assignedTechnicianId => _sessionStore.currentUser?.id;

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

  @override
  DateTime selectedDay = DateTime.now();

  @override
  JobListScope jobListScope = JobListScope.day;

  @override
  DateTime rangeEnd = TechnicianJobsController._dateOnly(DateTime.now());

  @override
  DateTime rangeStart =
      TechnicianJobsController._dateOnly(DateTime.now()).subtract(const Duration(days: 6));

  @override
  bool showAllJobFilters = true;

  @override
  final Set<JobFilterOption> activeJobFilters = {};

  final searchController = TextEditingController();

  List<JobSummary> _allLoadedJobs = [];
  List<JobSummary> visibleJobs = [];

  final Set<DateTime> daysWithJobs = {};

  // ── Cursor pagination state (multi-day range views only) ──────────────────
  /// The DRF "next" URL for the currently loaded range. `null` = no more pages.
  String? _nextCursor;

  /// Stored so [loadMore] can issue the same query with the next cursor.
  String _lastFromIso = '';
  String _lastToIso = '';

  bool get hasMore => _nextCursor != null;

  bool isLoadingMore = false;

  static DateTime _dateOnly(DateTime d) =>
      DateTime(d.year, d.month, d.day);

  /// Single-day **today** uses the timeline layout; other days use the manager-style grouped list.
  bool get showTimelineForSelectedDay {
    if (jobListScope != JobListScope.day) return false;
    return _dateOnly(selectedDay) == _dateOnly(DateTime.now());
  }

  List<JobSummary> get timelineOrderedJobs {
    final list = List<JobSummary>.of(visibleJobs)
      ..sort((a, b) => a.scheduledStart.compareTo(b.scheduledStart));
    return list;
  }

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
    final tid = _assignedTechnicianId;
    if (tid == null) return;

    final first = DateTime(month.year, month.month, 1);
    final last = DateTime(month.year, month.month + 1, 0);
    final from = DateFormat("yyyy-MM-dd'T'00:00:00").format(first);
    final to = DateFormat("yyyy-MM-dd'T'23:59:59").format(last);
    final result = await _jobsRepository.listJobsInRange(
      scheduledFromIso: from,
      scheduledToIso: to,
      assignedTechnicianId: tid,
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

    final tid = _assignedTechnicianId;
    if (tid == null) {
      listError = 'Not signed in.';
      _allLoadedJobs = [];
      visibleJobs = [];
      setBusy(false);
      update();
      return;
    }

    if (jobListScope == JobListScope.day) {
      final startDay = _dateOnly(selectedDay);
      // Compute ISO bounds for cache keys.
      final startLocal = DateTime(startDay.year, startDay.month, startDay.day);
      final endLocal = DateTime(
          startDay.year, startDay.month, startDay.day, 23, 59, 59, 999);
      final fromIso = startLocal.toUtc().toIso8601String();
      final toIso = endLocal.toUtc().toIso8601String();

      final result = await _jobsRepository.listJobsForLocalCalendarDay(
        dateOnlyLocal: startDay,
        assignedTechnicianId: tid,
      );
      await result.fold(
        (f) async {
          // Network failed — try local cache.
          final cached = await _cacheRepository?.getCachedJobList(
            technicianId: tid,
            fromIso: fromIso,
            toIso: toIso,
          );
          if (cached != null && cached.isNotEmpty) {
            listError = null;
            isShowingCachedData = true;
            _allLoadedJobs = cached;
            _recomputeVisibleJobs();
          } else {
            isShowingCachedData = false;
            listError = f.message;
            _allLoadedJobs = [];
            visibleJobs = [];
          }
        },
        (list) async {
          listError = null;
          isShowingCachedData = false;
          _allLoadedJobs = list;
          _recomputeVisibleJobs();
          // Persist summaries + pre-warm detail cache for offline use.
          unawaited(_cacheRepository?.cacheJobList(
            technicianId: tid,
            fromIso: fromIso,
            toIso: toIso,
            jobs: list,
          ));
          unawaited(_prewarmDetailCache(list));
        },
      );
    } else {
      final bounds = _scheduledIsoBoundsForMultiDayScope();
      _lastFromIso = bounds.$1;
      _lastToIso = bounds.$2;
      _nextCursor = null; // reset before fresh load

      final result = await _jobsRepository.listJobsPage(
        scheduledFromIso: bounds.$1,
        scheduledToIso: bounds.$2,
        assignedTechnicianId: tid,
      );
      await result.fold(
        (f) async {
          final cached = await _cacheRepository?.getCachedJobList(
            technicianId: tid,
            fromIso: bounds.$1,
            toIso: bounds.$2,
          );
          if (cached != null && cached.isNotEmpty) {
            listError = null;
            isShowingCachedData = true;
            _allLoadedJobs = cached;
            _recomputeVisibleJobs();
          } else {
            isShowingCachedData = false;
            listError = f.message;
            _allLoadedJobs = [];
            visibleJobs = [];
          }
        },
        (page) async {
          listError = null;
          isShowingCachedData = false;
          _nextCursor = page.nextCursor;
          _allLoadedJobs = List.of(page.jobs); // copy — addAll must not alias
          final list = _allLoadedJobs;
          _recomputeVisibleJobs();
          unawaited(_cacheRepository?.cacheJobList(
            technicianId: tid,
            fromIso: bounds.$1,
            toIso: bounds.$2,
            jobs: list,
          ));
          unawaited(_prewarmDetailCache(list));
        },
      );
    }

    setBusy(false);
    update();
  }

  /// Background-fetches full [JobDetail] for each job in [jobs] and stores it
  /// in the local cache so they are available while offline.  Runs silently
  /// and will not throw; at most 20 jobs are pre-warmed per batch.
  Future<void> _prewarmDetailCache(List<JobSummary> jobs) async {
    final cache = _cacheRepository;
    if (cache == null) return;
    for (final job in jobs.take(20)) {
      try {
        // Skip if already cached (avoid redundant round-trips).
        final existing = await cache.getCachedJobDetail(job.id);
        if (existing != null) continue;
        final res = await _jobsRepository.getJob(job.id);
        res.fold((_) {}, (detail) => cache.cacheJobDetail(detail));
        // Small back-off to avoid hammering the API.
        await Future<void>.delayed(const Duration(milliseconds: 150));
      } catch (_) {
        // Non-fatal — just skip this job.
      }
    }
  }

  /// Appends the next cursor page to [visibleJobs].
  ///
  /// Only relevant for multi-day range views. No-op for the single-day
  /// timeline or when there are no more pages.
  Future<void> loadMore() async {
    if (isLoadingMore || !hasMore || jobListScope == JobListScope.day) return;
    isLoadingMore = true;
    update();

    final tid = _assignedTechnicianId;
    if (tid == null) {
      isLoadingMore = false;
      update();
      return;
    }

    final result = await _jobsRepository.listJobsPage(
      scheduledFromIso: _lastFromIso,
      scheduledToIso: _lastToIso,
      assignedTechnicianId: tid,
      nextUrl: _nextCursor,
    );

    result.fold(
      (_) {}, // silent — keep existing list; user can pull-to-refresh on error
      (page) {
        _nextCursor = page.nextCursor;
        _allLoadedJobs.addAll(List.of(page.jobs)); // defensive copy
        _recomputeVisibleJobs();
      },
    );

    isLoadingMore = false;
    update();
  }

  Future<void> loadJobsForSelectedDay() => reloadJobList();

  @override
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

  void onDaySelected(DateTime selected) {
    selectedDay = _dateOnly(selected);
    jobListScope = JobListScope.day;
    unawaited(reloadJobList());
    unawaited(refreshJobMarkersForMonth(selectedDay));
    update();
  }

  @override
  void setJobFiltersAll() {
    showAllJobFilters = true;
    activeJobFilters.clear();
    _recomputeVisibleJobs();
  }

  @override
  void exitAllFiltersMode() {
    showAllJobFilters = false;
    activeJobFilters
      ..clear()
      ..addAll(JobFilterOption.values);
    _recomputeVisibleJobs();
  }

  @override
  void addJobFilter(JobFilterOption o) {
    if (showAllJobFilters) return;
    activeJobFilters.add(o);
    _recomputeVisibleJobs();
  }

  @override
  void removeJobFilter(JobFilterOption o) {
    if (showAllJobFilters || activeJobFilters.length <= 1) return;
    activeJobFilters.remove(o);
    _recomputeVisibleJobs();
  }

  void onSearchChanged() => _recomputeVisibleJobs();

  String get emptyJobsHint {
    if (_assignedTechnicianId == null) {
      return 'Sign in to see your jobs.';
    }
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
