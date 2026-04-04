"""
Firebase Cloud Messaging helpers.

Reads credentials from one of two sources (checked in order):
  1. FIREBASE_CREDENTIALS_JSON env-var  – the full JSON key as a string.
  2. FIREBASE_CREDENTIALS_FILE env-var  – path to the JSON key file.

Set one of these in your .env / docker-compose environment.
"""

import json
import logging

from django.conf import settings

logger = logging.getLogger(__name__)

_app = None


def _get_app():
    global _app
    if _app is not None:
        return _app

    try:
        import firebase_admin
        from firebase_admin import credentials

        cred_json = getattr(settings, 'FIREBASE_CREDENTIALS_JSON', None)
        cred_file = getattr(settings, 'FIREBASE_CREDENTIALS_FILE', None)

        # Fallback: honour FIREBASE_SERVICE_ACCOUNT_PATH (shared with core/firebase.py)
        if not cred_file:
            cred_file = getattr(settings, 'FIREBASE_SERVICE_ACCOUNT_PATH', None)

        if cred_json:
            cred = credentials.Certificate(json.loads(cred_json))
        elif cred_file:
            cred = credentials.Certificate(cred_file)
        else:
            logger.warning(
                "Firebase credentials not configured – push notifications disabled."
            )
            return None

        _app = firebase_admin.initialize_app(cred)
    except Exception as exc:
        logger.error("Failed to initialise Firebase Admin SDK: %s", exc)
        _app = None

    return _app


def send_push(*, token: str, title: str, body: str, data: dict | None = None) -> bool:
    """
    Send a single FCM notification.  Returns True on success.
    """
    app = _get_app()
    if app is None:
        return False

    try:
        from firebase_admin import messaging

        message = messaging.Message(
            notification=messaging.Notification(title=title, body=body),
            data={k: str(v) for k, v in (data or {}).items()},
            token=token,
            android=messaging.AndroidConfig(priority='high'),
            apns=messaging.APNSConfig(
                payload=messaging.APNSPayload(
                    aps=messaging.Aps(sound='default', badge=1)
                )
            ),
        )
        messaging.send(message, app=app)
        return True
    except Exception as exc:
        logger.error("FCM send error: %s", exc)
        return False


def send_push_multicast(
    *, tokens: list[str], title: str, body: str, data: dict | None = None
) -> int:
    """
    Send to multiple tokens.  Returns the count of successful deliveries.
    """
    if not tokens:
        return 0
    app = _get_app()
    if app is None:
        return 0

    try:
        from firebase_admin import messaging

        message = messaging.MulticastMessage(
            notification=messaging.Notification(title=title, body=body),
            data={k: str(v) for k, v in (data or {}).items()},
            tokens=tokens,
            android=messaging.AndroidConfig(priority='high'),
            apns=messaging.APNSConfig(
                payload=messaging.APNSPayload(
                    aps=messaging.Aps(sound='default', badge=1)
                )
            ),
        )
        response = messaging.send_each_for_multicast(message, app=app)
        return response.success_count
    except Exception as exc:
        logger.error("FCM multicast error: %s", exc)
        return 0
