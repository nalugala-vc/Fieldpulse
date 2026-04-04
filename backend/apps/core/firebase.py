"""
Firebase Admin SDK initialisation and FCM push notification helpers.

Usage:
    from apps.core.firebase import send_push_notification

    send_push_notification(
        token="device-fcm-token",
        title="New Job Assigned",
        body="You have been assigned: HVAC Tune-up at 14 Ngong Ave",
        data={"type": "job_assigned", "job_id": "42"},
    )
"""

import logging
from functools import lru_cache
from pathlib import Path

logger = logging.getLogger(__name__)


@lru_cache(maxsize=1)
def _get_firebase_app():
    """Initialise Firebase Admin SDK once and cache the app instance."""
    import firebase_admin
    from firebase_admin import credentials
    from django.conf import settings

    service_account_path = Path(settings.FIREBASE_SERVICE_ACCOUNT_PATH)

    if not service_account_path.exists():
        logger.warning(
            "Firebase service account file not found at %s. "
            "Push notifications will not be sent.",
            service_account_path,
        )
        return None

    if not firebase_admin._apps:
        cred = credentials.Certificate(str(service_account_path))
        firebase_admin.initialize_app(cred)

    return firebase_admin.get_app()


def send_push_notification(
    token: str,
    title: str,
    body: str,
    data: dict | None = None,
) -> bool:
    """
    Send a push notification to a single device token via FCM.

    Returns True on success, False on failure.
    """
    app = _get_firebase_app()
    if app is None:
        return False

    from firebase_admin import messaging

    message = messaging.Message(
        notification=messaging.Notification(title=title, body=body),
        data={str(k): str(v) for k, v in (data or {}).items()},
        token=token,
        android=messaging.AndroidConfig(
            priority='high',
            notification=messaging.AndroidNotification(
                title=title,
                body=body,
                sound='default',
            ),
        ),
        apns=messaging.APNSConfig(
            payload=messaging.APNSPayload(
                aps=messaging.Aps(
                    alert=messaging.ApsAlert(title=title, body=body),
                    sound='default',
                    badge=1,
                    content_available=True,
                ),
            ),
        ),
    )

    try:
        response = messaging.send(message)
        logger.info("FCM message sent successfully: %s", response)
        return True
    except Exception as exc:
        logger.error("FCM send failed for token %s: %s", token[:20], exc)
        return False


def send_push_to_user(user, title: str, body: str, data: dict | None = None) -> bool:
    """
    Send a push notification to a user based on their stored push token.
    Silently skips if the user has no registered token.
    """
    from apps.notifications.models import PushToken

    try:
        push_token = PushToken.objects.get(user=user)
        return send_push_notification(
            token=push_token.token,
            title=title,
            body=body,
            data=data,
        )
    except PushToken.DoesNotExist:
        logger.debug("No push token for user %s — skipping notification.", user.id)
        return False
