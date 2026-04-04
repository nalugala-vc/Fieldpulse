import 'package:fieldpulse/core/jobs/models/job_filter_option.dart';

/// Contract for [JobFilterDropdown] (feature controllers implement this).
abstract interface class JobFilterHost {
  bool get showAllJobFilters;
  Set<JobFilterOption> get activeJobFilters;

  void setJobFiltersAll();
  void exitAllFiltersMode();
  void addJobFilter(JobFilterOption o);
  void removeJobFilter(JobFilterOption o);
  void update();
}
