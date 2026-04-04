/// Client-side job list filters (status + overdue). API loads all statuses.
enum JobFilterOption {
  pending,
  inProgress,
  completed,
  outdated,
}

extension JobFilterOptionUi on JobFilterOption {
  String get label {
    switch (this) {
      case JobFilterOption.pending:
        return 'Pending';
      case JobFilterOption.inProgress:
        return 'In progress';
      case JobFilterOption.completed:
        return 'Completed';
      case JobFilterOption.outdated:
        return 'Outdated';
    }
  }
}
