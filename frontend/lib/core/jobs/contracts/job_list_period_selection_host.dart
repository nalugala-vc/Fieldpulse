import 'package:fieldpulse/core/jobs/models/job_list_scope.dart';

/// Contract for [JobPeriodPickerSheet] (feature controllers implement this).
abstract interface class JobListPeriodSelectionHost {
  JobListScope get jobListScope;
  DateTime get selectedDay;
  DateTime get rangeStart;
  DateTime get rangeEnd;

  void applyJobPeriodSelection({
    required JobListScope scope,
    DateTime? anchorDay,
    DateTime? from,
    DateTime? to,
  });
}
