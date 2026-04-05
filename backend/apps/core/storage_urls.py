"""Rewrite internal S3/MinIO URLs to a LAN/public base for mobile clients."""

from urllib.parse import urlparse, urlunparse

from django.conf import settings


def client_facing_media_url(url: str) -> str:
    """
    If PUBLIC_STORAGE_BASE_URL is set, replace the scheme/host/port of [url] with
    that base so phones can reach MinIO (or a proxy) on your LAN.

    Example: http://minio:9000/bucket/key → http://192.168.1.10:9000/bucket/key
    """
    raw = (url or '').strip()
    base = getattr(settings, 'PUBLIC_STORAGE_BASE_URL', None) or ''
    base = base.strip().rstrip('/')
    if not base or not raw:
        return raw
    if '://' not in base:
        base = f'http://{base}'
    pu = urlparse(raw)
    if not pu.scheme or not pu.netloc:
        return raw
    bu = urlparse(base)
    if not bu.scheme or not bu.netloc:
        return raw
    return urlunparse(
        (bu.scheme, bu.netloc, pu.path, pu.params, pu.query, pu.fragment),
    )
