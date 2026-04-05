"""Ensure MinIO/S3 upload bucket exists (dev-friendly; idempotent)."""

import logging

import boto3
from botocore.exceptions import ClientError
from django.conf import settings

logger = logging.getLogger(__name__)

_ensured = False


def ensure_default_upload_bucket() -> None:
    """
    Create AWS_STORAGE_BUCKET_NAME on the configured S3 endpoint if missing.

    Called before checklist uploads so local/docker setups work even when
    minio-init has not run yet or the app is started without Compose ordering.
    """
    global _ensured
    if _ensured:
        return

    bucket = getattr(settings, 'AWS_STORAGE_BUCKET_NAME', None) or ''
    endpoint = getattr(settings, 'AWS_S3_ENDPOINT_URL', None) or ''
    if not bucket or not endpoint:
        _ensured = True
        return

    client = boto3.client(
        's3',
        endpoint_url=endpoint,
        aws_access_key_id=settings.AWS_ACCESS_KEY_ID,
        aws_secret_access_key=settings.AWS_SECRET_ACCESS_KEY,
        use_ssl=getattr(settings, 'AWS_S3_USE_SSL', False),
    )

    try:
        client.head_bucket(Bucket=bucket)
    except ClientError as e:
        code = e.response.get('Error', {}).get('Code', '')
        # Missing bucket or MinIO denying head until it exists
        if code in ('404', 'NoSuchBucket', '403'):
            try:
                client.create_bucket(Bucket=bucket)
                logger.info('Created S3/MinIO bucket %r', bucket)
            except ClientError as create_err:
                c2 = create_err.response.get('Error', {}).get('Code', '')
                if c2 not in ('BucketAlreadyOwnedByYou', 'BucketAlreadyExists'):
                    logger.exception(
                        'Failed to create bucket %r: %s', bucket, create_err
                    )
                    raise
        else:
            logger.warning('head_bucket %r: %s', bucket, e)

    _ensured = True
