"""Multipart uploads for checklist media (MinIO/S3 via default storage)."""

import uuid
from decimal import Decimal, InvalidOperation

from django.shortcuts import get_object_or_404
from django.utils import timezone
from django.utils.dateparse import parse_datetime
from rest_framework import status
from rest_framework.parsers import FormParser, MultiPartParser
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.checklists.models import ChecklistResponse, MediaUpload
from apps.jobs.models import Job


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
        mu.save()

        raw_url = mu.file.url
        if raw_url.startswith('http'):
            full_url = raw_url
        else:
            full_url = request.build_absolute_uri(raw_url)

        mu.s3_url = full_url[:2000]
        mu.save(update_fields=['s3_url'])

        return Response(
            {
                'id': mu.id,
                'url': full_url,
                'field_key': mu.field_key,
            },
            status=status.HTTP_201_CREATED,
        )


class PhotoUploadView(BaseJobMediaUploadView):
    media_type = MediaUpload.PHOTO


class SignatureUploadView(BaseJobMediaUploadView):
    media_type = MediaUpload.SIGNATURE
