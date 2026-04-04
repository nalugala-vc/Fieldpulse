/// How the jobs list chooses which scheduled jobs to load from the API.
enum JobListScope {
  /// Single calendar day (uses [ManagerJobsController.selectedDay]).
  day,

  /// Custom inclusive date range ([rangeStart]–[rangeEnd]).
  range,

  /// Full calendar month containing [selectedDay].
  month,

  /// Full calendar year of [selectedDay].
  year,
}

extension JobListScopeLabel on JobListScope {
  String get shortLabel {
    switch (this) {
      case JobListScope.day:
        return 'Day';
      case JobListScope.range:
        return 'Range';
      case JobListScope.month:
        return 'Month';
      case JobListScope.year:
        return 'Year';
    }
  }
}
