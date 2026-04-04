"""
Celery tasks for push notifications.
"""

from celery import shared_task


@shared_task(bind=True, max_retries=3, default_retry_delay=30)
def push_new_message(self, *, sender_name: str, content: str,
                     conversation_id: int, recipient_ids: list[int]):
    """
    Send an FCM push notification to all recipients of a new chat message.
    Silently skips users who haven't registered a push token.
    """
    try:
        from django.contrib.auth import get_user_model
        from .fcm import send_push_multicast
        from .models import PushToken

        tokens = list(
            PushToken.objects.filter(user_id__in=recipient_ids)
            .values_list('token', flat=True)
        )
        if tokens:
            send_push_multicast(
                tokens=tokens,
                title=sender_name,
                body=content,
                data={
                    'type': 'new_message',
                    'conversation_id': conversation_id,
                },
            )
    except Exception as exc:
        raise self.retry(exc=exc)


@shared_task(bind=True, max_retries=3, default_retry_delay=30)
def push_job_assigned(self, *, technician_id: int, job_id: int,
                      customer_name: str, scheduled_start: str):
    """
    Notify a technician when a job is assigned to them.
    """
    try:
        from .fcm import send_push
        from .models import PushToken

        token_obj = PushToken.objects.filter(user_id=technician_id).first()
        if token_obj:
            send_push(
                token=token_obj.token,
                title='New job assigned',
                body=f'{customer_name} · {scheduled_start}',
                data={'type': 'job_assigned', 'job_id': job_id},
            )
    except Exception as exc:
        raise self.retry(exc=exc)
