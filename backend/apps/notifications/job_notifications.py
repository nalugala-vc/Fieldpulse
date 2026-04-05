"""Enqueue push notifications for job lifecycle events."""

from django.utils import timezone


def _all_manager_ids() -> list[int]:
    """Return IDs of all active users in the Manager group."""
    from django.contrib.auth import get_user_model
    from apps.users.roles import MANAGER_GROUP
    User = get_user_model()
    return list(
        User.objects.filter(groups__name=MANAGER_GROUP, is_active=True)
        .values_list('id', flat=True)
    )


def schedule_job_assigned_push(job) -> None:
    """Notify the assigned technician that they have a new job."""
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


def schedule_job_started_push(job) -> None:
    """Notify all managers when a technician starts a job."""
    manager_ids = _all_manager_ids()
    if not manager_ids:
        return
    tech = job.assigned_technician
    tech_name = (
        f'{tech.first_name} {tech.last_name}'.strip() or tech.email
        if tech else 'A technician'
    )
    from apps.notifications.tasks import push_job_started
    push_job_started.delay(
        technician_name=tech_name,
        job_id=job.id,
        customer_name=(job.customer_name or '')[:120],
        manager_ids=manager_ids,
    )


def schedule_job_completed_push(job, technician) -> None:
    """Notify all managers when a technician completes (submits checklist for) a job."""
    manager_ids = _all_manager_ids()
    if not manager_ids:
        return
    tech_name = (
        f'{technician.first_name} {technician.last_name}'.strip() or technician.email
    )
    from apps.notifications.tasks import push_job_completed
    push_job_completed.delay(
        technician_name=tech_name,
        job_id=job.id,
        customer_name=(job.customer_name or '')[:120],
        manager_ids=manager_ids,
    )


def schedule_job_edited_push(job) -> None:
    """Notify the assigned technician that their job was edited by a manager."""
    tech_id = job.assigned_technician_id
    if not tech_id:
        return
    from apps.notifications.tasks import push_job_edited
    push_job_edited.delay(
        technician_id=tech_id,
        job_id=job.id,
        customer_name=(job.customer_name or '')[:120],
    )
