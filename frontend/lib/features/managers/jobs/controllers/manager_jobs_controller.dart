import 'dart:async';

import 'package:fieldpulse/core/controller/base_controller.dart';
import 'package:fieldpulse/features/managers/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/features/managers/jobs/models/job_models.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ManagerJobsController extends BaseController {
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
    unawaited(loadJobsForSelectedDay());
    unawaited(refreshJobMarkersForMonth(selectedDay));
  }

  DateTime selectedDay = DateTime.now();

  String? statusFilter;

  final searchController = TextEditingController();

  List<JobSummary> _allForDay = [];
  List<JobSummary> visibleJobs = [];

  final Set<DateTime> daysWithJobs = {};

  /// Headers (String) and jobs (JobSummary) for grouped list UI.
  List<Object> get groupedJobEntries {
    const order = ['pending', 'in_progress', 'completed'];
    const labels = <String, String>{
      'pending': 'Pending',
      'in_progress': 'In progress',
      'completed': 'Completed',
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
      out.add(labels[s]!);
      out.addAll(list);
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
      status: statusFilter,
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

  Future<void> loadJobsForSelectedDay() async {
    setBusy(true);
    update();
    final startDay = DateTime(
      selectedDay.year,
      selectedDay.month,
      selectedDay.day,
    );

    final result = await _jobsRepository.listJobsForDate(
      scheduledDateYyyyMmDd: DateFormat('yyyy-MM-dd').format(startDay),
      status: statusFilter,
    );

    result.fold(
      (f) {
        listError = f.message;
        _allForDay = [];
        visibleJobs = [];
      },
      (list) {
        listError = null;
        _allForDay = list;
        _applySearch();
      },
    );
    setBusy(false);
    update();
  }

  void onDaySelected(DateTime selected) {
    selectedDay = DateTime(selected.year, selected.month, selected.day);
    loadJobsForSelectedDay();
    unawaited(refreshJobMarkersForMonth(selectedDay));
  }

  void setStatusFilter(String? status) {
    statusFilter = status;
    unawaited(loadJobsForSelectedDay());
    unawaited(refreshJobMarkersForMonth(selectedDay));
  }

  void onSearchChanged() => _applySearch();

  void _applySearch() {
    final q = searchController.text.trim().toLowerCase();
    if (q.isEmpty) {
      visibleJobs = List.of(_allForDay);
    } else {
      visibleJobs = _allForDay.where((j) {
        return j.customerName.toLowerCase().contains(q) ||
            j.address.toLowerCase().contains(q) ||
            j.description.toLowerCase().contains(q);
      }).toList();
    }
    update();
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }
}
