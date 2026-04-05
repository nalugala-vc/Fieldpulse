"""
Celery tasks for push notifications.

In development, CELERY_TASK_ALWAYS_EAGER=True makes these run synchronously
so no Celery worker is required. In production, a worker must be running.
"""

from celery import shared_task


def _create_notif(user_id, notif_type, title, body, data):
    """Persist an in-app Notification record."""
    from .models import Notification
    Notification.objects.create(
        user_id=user_id,
        type=notif_type,
        title=title,
        body=body,
        data=data,
    )


def _send_push_to_user(user_id, title, body, data):
    """Send FCM push if the user has a registered token."""
    from .fcm import send_push
    from .models import PushToken
    token_obj = PushToken.objects.filter(user_id=user_id).first()
    if token_obj:
        send_push(token=token_obj.token, title=title, body=body, data=data)


@shared_task(bind=True, max_retries=3, default_retry_delay=30)
def push_new_message(self, *, sender_name: str, content: str,
                     conversation_id: int, recipient_ids: list[int]):
    """Send FCM push + persist notification for new chat messages."""
    try:
        from .fcm import send_push_multicast
        from .models import Notification, PushToken

        tokens = list(
            PushToken.objects.filter(user_id__in=recipient_ids)
            .values_list('token', flat=True)
        )
        data = {'type': 'new_message', 'conversation_id': str(conversation_id)}
        if tokens:
            send_push_multicast(
                tokens=tokens,
                title=sender_name,
                body=content,
                data=data,
            )
        for uid in recipient_ids:
            _create_notif(
                uid, Notification.NEW_MESSAGE,
                sender_name, content, data,
            )
    except Exception as exc:
        raise self.retry(exc=exc)


@shared_task(bind=True, max_retries=3, default_retry_delay=30)
def push_job_assigned(self, *, technician_id: int, job_id: int,
                      customer_name: str, scheduled_start: str):
    """Notify a technician when a job is assigned to them."""
    try:
        from .models import Notification
        title = 'New Job Assigned'
        body = f'{customer_name} · {scheduled_start}'
        data = {'type': Notification.JOB_ASSIGNED, 'job_id': str(job_id)}
        _create_notif(technician_id, Notification.JOB_ASSIGNED, title, body, data)
        _send_push_to_user(technician_id, title, body, data)
    except Exception as exc:
        raise self.retry(exc=exc)


@shared_task(bind=True, max_retries=3, default_retry_delay=30)
def push_job_started(self, *, technician_name: str, job_id: int,
                     customer_name: str, manager_ids: list[int]):
    """Notify all managers when a technician starts a job."""
    try:
        from .models import Notification
        title = 'Job Started'
        body = f'{technician_name} has started the job at {customer_name}'
        data = {'type': Notification.JOB_STARTED, 'job_id': str(job_id)}
        for manager_id in manager_ids:
            _create_notif(manager_id, Notification.JOB_STARTED, title, body, data)
            _send_push_to_user(manager_id, title, body, data)
    except Exception as exc:
        raise self.retry(exc=exc)


@shared_task(bind=True, max_retries=3, default_retry_delay=30)
def push_job_completed(self, *, technician_name: str, job_id: int,
                       customer_name: str, manager_ids: list[int]):
    """Notify all managers when a technician completes a job."""
    try:
        from .models import Notification
        title = 'Job Completed'
        body = f'{technician_name} has completed the job at {customer_name}'
        data = {'type': Notification.JOB_COMPLETED, 'job_id': str(job_id)}
        for manager_id in manager_ids:
            _create_notif(manager_id, Notification.JOB_COMPLETED, title, body, data)
            _send_push_to_user(manager_id, title, body, data)
    except Exception as exc:
        raise self.retry(exc=exc)


@shared_task(bind=True, max_retries=3, default_retry_delay=30)
def push_job_edited(self, *, technician_id: int, job_id: int,
                    customer_name: str):
    """Notify a technician when their assigned job is edited by a manager."""
    try:
        from .models import Notification
        title = 'Job Updated'
        body = f'Your job at {customer_name} has been updated'
        data = {'type': Notification.JOB_EDITED, 'job_id': str(job_id)}
        _create_notif(technician_id, Notification.JOB_EDITED, title, body, data)
        _send_push_to_user(technician_id, title, body, data)
    except Exception as exc:
        raise self.retry(exc=exc)
