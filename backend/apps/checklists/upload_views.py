"""Multipart uploads for checklist media (MinIO/S3 via default storage)."""

import logging
import uuid
from decimal import Decimal, InvalidOperation

from botocore.exceptions import ClientError
from django.shortcuts import get_object_or_404
from django.utils import timezone
from django.utils.dateparse import parse_datetime
from rest_framework import status
from rest_framework.parsers import FormParser, MultiPartParser
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.checklists.models import ChecklistResponse, MediaUpload
from apps.checklists.s3_utils import ensure_default_upload_bucket
from apps.core.storage_urls import client_facing_media_url
from apps.jobs.models import Job

logger = logging.getLogger(__name__)


def _parse_decimal(val):
    if val is None or val == '':
        return None
    try:
        return Decimal(str(val))
    except (InvalidOperation, ValueError, TypeError):
        return None


class BaseJobMediaUploadView(APIView):
    """POST multipart: file, job_id, field_key; optional latitude, longitude, captured_at."""

    permission_classes = [IsAuthenticated]
    parser_classes = [MultiPartParser, FormParser]
    media_type = MediaUpload.PHOTO

    def post(self, request):
        user = request.user
        if not user.is_authenticated or not getattr(user, 'is_technician', False):
            return Response({'detail': 'Forbidden.'}, status=status.HTTP_403_FORBIDDEN)

        job_id = request.data.get('job_id')
        field_key = request.data.get('field_key')
        upload_file = request.FILES.get('file')
        if job_id is None or not field_key or upload_file is None:
            return Response(
                {'detail': 'job_id, field_key, and file are required.'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        try:
            job_id = int(job_id)
        except (TypeError, ValueError):
            return Response({'detail': 'Invalid job_id.'}, status=status.HTTP_400_BAD_REQUEST)

        job = get_object_or_404(Job.objects.select_related('checklist_schema'), pk=job_id)
        if job.assigned_technician_id != user.id:
            return Response({'detail': 'Forbidden.'}, status=status.HTTP_403_FORBIDDEN)
        if job.checklist_schema_id is None:
            return Response(
                {'detail': 'Job has no checklist schema.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        cr, _ = ChecklistResponse.objects.get_or_create(
            job=job,
            defaults={
                'technician': user,
                'field_values': {},
                'status': ChecklistResponse.DRAFT,
            },
        )
        if cr.technician_id != user.id:
            return Response(
                {'detail': 'Checklist response belongs to another user.'},
                status=status.HTTP_403_FORBIDDEN,
            )
        if cr.status == ChecklistResponse.SUBMITTED:
            return Response(
                {'detail': 'Cannot upload after checklist is submitted.'},
                status=status.HTTP_409_CONFLICT,
            )

        ext = upload_file.name.split('.')[-1] if '.' in upload_file.name else 'bin'
        upload_file.name = f'{self.media_type}_{field_key}_{uuid.uuid4().hex[:12]}.{ext}'

        lat = _parse_decimal(request.data.get('latitude'))
        lon = _parse_decimal(request.data.get('longitude'))
        cap_raw = request.data.get('captured_at')
        cap = parse_datetime(str(cap_raw)) if cap_raw else None

        mu = MediaUpload(
            checklist_response=cr,
            field_key=str(field_key),
            media_type=self.media_type,
            file=upload_file,
            latitude=lat,
            longitude=lon,
            captured_at=cap or timezone.now(),
            upload_status=MediaUpload.UPLOADED,
        )
        try:
            ensure_default_upload_bucket()
            mu.save()
        except ClientError as e:
            logger.exception('S3/MinIO upload failed')
            code = e.response.get('Error', {}).get('Code', '')
            detail = (
                'File storage bucket is missing or misconfigured. '
                'Ensure MinIO is running and the bucket exists, then retry.'
            )
            if code == 'NoSuchBucket':
                detail = (
                    'Upload storage bucket does not exist yet. '
                    'Restart Docker so minio-init runs, or create the bucket in MinIO.'
                )
            return Response({'detail': detail}, status=status.HTTP_503_SERVICE_UNAVAILABLE)
        except Exception as e:
            logger.exception('Checklist media upload failed')
            err = str(e)
            if 'NoSuchBucket' in err:
                return Response(
                    {
                        'detail': (
                            'Upload storage bucket does not exist. '
                            'Restart Docker so minio-init runs, or create the bucket in MinIO.'
                        ),
                    },
                    status=status.HTTP_503_SERVICE_UNAVAILABLE,
                )
            return Response(
                {
                    'detail': (
                        'Could not upload the file. '
                        'Check MinIO is running and MINIO_* settings match your .env.'
                    ),
                },
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        raw_url = mu.file.url
        if raw_url.startswith('http'):
            full_url = raw_url
        else:
            full_url = request.build_absolute_uri(raw_url)

        # Store the presigned URL and return the client-facing version.
        mu.s3_url = full_url[:2000]
        mu.save(update_fields=['s3_url'])

        return Response(
            {
                'id': mu.id,
                # Always use mu.file.url so the URL reflects the current
                # MINIO_ENDPOINT — avoids stale-host problems on retry.
                'url': client_facing_media_url(mu.file.url),
                'field_key': mu.field_key,
            },
            status=status.HTTP_201_CREATED,
        )


class PhotoUploadView(BaseJobMediaUploadView):
    media_type = MediaUpload.PHOTO


class SignatureUploadView(BaseJobMediaUploadView):
    media_type = MediaUpload.SIGNATURE
