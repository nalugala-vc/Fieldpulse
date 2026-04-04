"""Enqueue push notifications for job lifecycle events."""

from django.utils import timezone


def schedule_job_assigned_push(job) -> None:
    """
    Notify the assigned technician that they have a new job.

    Requires a running Celery worker (e.g. `docker compose up celery`) so the
    task is consumed. If the technician has not registered an FCM device token,
    nothing is sent.
    """
    tech_id = job.assigned_technician_id
    if not tech_id:
        return

    from apps.notifications.tasks import push_job_assigned

    start = timezone.localtime(job.scheduled_start)
    scheduled = start.strftime('%b %d, %Y · %I:%M %p')

    push_job_assigned.delay(
        technician_id=tech_id,
        job_id=job.id,
        customer_name=(job.customer_name or '')[:120],
        scheduled_start=scheduled,
    )
