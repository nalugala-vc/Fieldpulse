import 'package:fieldpulse/core/jobs/models/job_models.dart';

/// Rail dot + lead “checkbox” styling for the technician day timeline.
enum TechnicianJobTimelineKind {
  /// Before scheduled start (still pending).
  upcoming,

  /// In progress, or pending and current time is inside [start, end).
  active,

  /// Pending / in progress but the scheduled window has ended (not completed).
  overdue,

  completed,
  cancelled,
}

/// Blue card highlight only for the job that is in progress or in its time window.
bool technicianTimelineCardHighlighted(TechnicianJobTimelineKind kind) {
  return kind == TechnicianJobTimelineKind.active;
}

TechnicianJobTimelineKind technicianTimelineKindFor(JobSummary job, DateTime now) {
  if (job.status == 'completed') {
    return TechnicianJobTimelineKind.completed;
  }
  if (job.status == 'cancelled') {
    return TechnicianJobTimelineKind.cancelled;
  }

  final start = job.scheduledStart.toLocal();
  final end = job.scheduledEnd.toLocal();

  if (job.status == 'in_progress') {
    return TechnicianJobTimelineKind.active;
  }

  if (now.isBefore(start)) {
    return TechnicianJobTimelineKind.upcoming;
  }

  // Pending: past end → overdue; inside window → active.
  if (!now.isBefore(end)) {
    return TechnicianJobTimelineKind.overdue;
  }
  return TechnicianJobTimelineKind.active;
}
