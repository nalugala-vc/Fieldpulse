from django.db import transaction
from django.db.models import Prefetch
from django.shortcuts import get_object_or_404
from django.utils import timezone
from django.utils.dateparse import parse_date
from rest_framework import status
from rest_framework.generics import ListCreateAPIView, RetrieveUpdateAPIView
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.checklists.models import ChecklistResponse, MediaUpload
from apps.core.conflict import Conflict
from apps.core.pagination import JobCursorPagination
from apps.jobs.models import Job
from apps.jobs.serializers import (
    ChecklistResponseDetailSerializer,
    ChecklistResponseUpsertSerializer,
    ChecklistSchemaSerializer,
    JobAssignSerializer,
    JobCreateSerializer,
    JobDetailSerializer,
    JobListSerializer,
    JobUpdateSerializer,
)
from apps.users.permissions import (
    CanAccessJobList,
    IsAssignedTechnicianForJob,
    IsManager,
    IsManagerOrAssignedTechnician,
)


def _job_detail_queryset():
    return (
        Job.objects.select_related(
            'assigned_technician',
            'checklist_schema',
            'checklist_response',
        )
        .prefetch_related(
            Prefetch(
                'checklist_response__media_uploads',
                queryset=MediaUpload.objects.order_by('field_key', 'id'),
            ),
        )
    )


class JobListCreateView(ListCreateAPIView):
    """
    GET — managers: any filters; technicians: only if `assigned_technician_id`
    (or `technician`) equals their user id. Cursor pagination.
    POST — create job (manager only).
    """

    pagination_class = JobCursorPagination

    def get_permissions(self):
        if self.request.method == 'POST':
            return [IsAuthenticated(), IsManager()]
        return [IsAuthenticated(), CanAccessJobList()]

    def get_queryset(self):
        qs = (
            Job.objects.select_related(
                'assigned_technician',
                'checklist_schema',
            )
            .all()
            .order_by('-scheduled_start', '-id')
        )

        params = self.request.query_params
        st = params.get('status')
        if st:
            qs = qs.filter(status=st.strip())

        tech = params.get('technician') or params.get('assigned_technician_id')
        if tech:
            try:
                qs = qs.filter(assigned_technician_id=int(tech))
            except (TypeError, ValueError):
                pass

        scheduled_date = params.get('scheduled_date') or params.get('date')
        if scheduled_date:
            parsed = parse_date(scheduled_date.strip())
            if parsed is not None:
                qs = qs.filter(scheduled_start__date=parsed)

        scheduled_from = params.get('scheduled_from')
        scheduled_to = params.get('scheduled_to')
        if scheduled_from and scheduled_to:
            # Intersecting window: include jobs that touch this range (e.g. local
            # calendar day) even if scheduled_start falls on the previous day.
            qs = qs.filter(
                scheduled_start__lte=scheduled_to,
                scheduled_end__gte=scheduled_from,
            )
        else:
            if scheduled_from:
                qs = qs.filter(scheduled_start__gte=scheduled_from)
            if scheduled_to:
                qs = qs.filter(scheduled_start__lte=scheduled_to)

        return qs

    def get_serializer_class(self):
        if self.request.method == 'POST':
            return JobCreateSerializer
        return JobListSerializer

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        job = serializer.save()
        detail = JobDetailSerializer(_job_detail_queryset().get(pk=job.pk))
        headers = self.get_success_headers(detail.data)
        return Response(detail.data, status=status.HTTP_201_CREATED, headers=headers)


class JobDetailView(RetrieveUpdateAPIView):
    """GET — manager or assigned technician. PUT/PATCH — manager only, pending only."""

    def get_permissions(self):
        if self.request.method in ('GET', 'HEAD', 'OPTIONS'):
            return [IsAuthenticated(), IsManagerOrAssignedTechnician()]
        return [IsAuthenticated(), IsManager()]

    def get_queryset(self):
        return _job_detail_queryset()

    def get_serializer_class(self):
        if self.request.method in ('PUT', 'PATCH'):
            return JobUpdateSerializer
        return JobDetailSerializer

    def update(self, request, *args, **kwargs):
        job = self.get_object()
        if job.status != Job.PENDING:
            raise Conflict('Jobs can only be edited while status is pending.')
        partial = kwargs.pop('partial', False)
        serializer = self.get_serializer(job, data=request.data, partial=partial)
        serializer.is_valid(raise_exception=True)
        self.perform_update(serializer)
        job.refresh_from_db()
        job = _job_detail_queryset().get(pk=job.pk)
        return Response(JobDetailSerializer(job).data)

    def perform_update(self, serializer):
        instance = serializer.save()
        Job.objects.filter(pk=instance.pk).update(
            server_version=instance.server_version + 1
        )


class JobStartView(APIView):
    """
    POST — assigned technician marks the job in progress (pending → in_progress).

    Idempotent: if already in progress, returns current detail. Managers see status
    on job list/detail without polling checklist.
    """

    permission_classes = [IsAuthenticated, IsAssignedTechnicianForJob]

    def post(self, request, pk):
        with transaction.atomic():
            job = get_object_or_404(Job.objects.select_for_update(), pk=pk)
            self.check_object_permissions(request, job)
            if job.status == Job.COMPLETED:
                raise Conflict('Job is already completed.')
            if job.status == Job.CANCELLED:
                raise Conflict('Job is cancelled.')
            if job.status == Job.PENDING:
                job.status = Job.IN_PROGRESS
                job.server_version += 1
                job.save(update_fields=['status', 'server_version', 'updated_at'])
            elif job.status != Job.IN_PROGRESS:
                raise Conflict('Cannot start this job.')

        job = _job_detail_queryset().get(pk=job.pk)
        return Response(JobDetailSerializer(job).data)


class JobCancelView(APIView):
    """POST — set job to cancelled (manager only). Pending or in progress only."""

    permission_classes = [IsAuthenticated, IsManager]

    def post(self, request, pk):
        with transaction.atomic():
            job = get_object_or_404(Job.objects.select_for_update(), pk=pk)
            if job.status in (Job.COMPLETED, Job.CANCELLED):
                raise Conflict('This job cannot be cancelled.')
            job.status = Job.CANCELLED
            job.server_version += 1
            job.save(update_fields=['status', 'server_version', 'updated_at'])
        job = _job_detail_queryset().get(pk=job.pk)
        return Response(JobDetailSerializer(job).data)


class JobChecklistSchemaView(APIView):
    """GET /jobs/{id}/schema — schema attached to the job (manager or assigned technician)."""

    permission_classes = [IsAuthenticated, IsManagerOrAssignedTechnician]

    def get(self, request, pk):
        job = get_object_or_404(
            Job.objects.select_related('checklist_schema'),
            pk=pk,
        )
        self.check_object_permissions(request, self, job)
        if job.checklist_schema_id is None:
            return Response(
                {'detail': 'Job has no checklist schema.'},
                status=status.HTTP_404_NOT_FOUND,
            )
        return Response(ChecklistSchemaSerializer(job.checklist_schema).data)


class JobChecklistView(APIView):
    """
    GET /jobs/{id}/checklist — draft or submitted response (or null).
    POST /jobs/{id}/checklist — technician saves draft or submits (technician only).
    """

    def get_permissions(self):
        if self.request.method == 'GET':
            return [IsAuthenticated(), IsManagerOrAssignedTechnician()]
        return [IsAuthenticated(), IsAssignedTechnicianForJob()]

    def get(self, request, pk):
        job = get_object_or_404(_job_detail_queryset(), pk=pk)
        self.check_object_permissions(request, self, job)
        try:
            cr = job.checklist_response
        except ChecklistResponse.DoesNotExist:
            return Response(None)
        return Response(ChecklistResponseDetailSerializer(cr).data)

    def post(self, request, pk):
        job = get_object_or_404(
            Job.objects.select_related('checklist_schema'),
            pk=pk,
        )
        self.check_object_permissions(request, self, job)
        if job.checklist_schema_id is None:
            return Response(
                {'detail': 'Job has no checklist schema.'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        if job.status == Job.COMPLETED:
            raise Conflict('Job is already completed.')
        if job.status == Job.CANCELLED:
            raise Conflict('Job is cancelled.')

        ser = ChecklistResponseUpsertSerializer(data=request.data)
        ser.is_valid(raise_exception=True)
        status_val = ser.validated_data['status']
        field_values = ser.validated_data['field_values']

        defaults = {
            'technician': request.user,
            'field_values': field_values,
            'status': status_val,
        }
        if status_val == ChecklistResponse.SUBMITTED:
            defaults['submitted_at'] = timezone.now()

        cr, created = ChecklistResponse.objects.get_or_create(job=job, defaults=defaults)
        if not created:
            if cr.technician_id != request.user.id:
                return Response(
                    {'detail': 'Checklist was created by another technician.'},
                    status=status.HTTP_403_FORBIDDEN,
                )
            if cr.status == ChecklistResponse.SUBMITTED:
                if status_val == ChecklistResponse.SUBMITTED:
                    return Response(ChecklistResponseDetailSerializer(cr).data)
                raise Conflict('Checklist is already submitted.')
            cr.field_values = field_values
            cr.status = status_val
            update_fields = ['field_values', 'status', 'updated_at']
            if status_val == ChecklistResponse.SUBMITTED:
                cr.submitted_at = timezone.now()
                update_fields.append('submitted_at')
            cr.save(update_fields=update_fields)

        if status_val == ChecklistResponse.SUBMITTED:
            Job.objects.filter(pk=job.pk).exclude(
                status__in=(Job.COMPLETED, Job.CANCELLED),
            ).update(status=Job.COMPLETED)

        cr = ChecklistResponse.objects.prefetch_related(
            Prefetch(
                'media_uploads',
                queryset=MediaUpload.objects.order_by('field_key', 'id'),
            ),
        ).get(pk=cr.pk)
        return Response(ChecklistResponseDetailSerializer(cr).data)


class JobAssignView(APIView):
    """POST — reassign job to another technician."""

    permission_classes = [IsAuthenticated, IsManager]

    def post(self, request, pk):
        with transaction.atomic():
            job = get_object_or_404(Job.objects.select_for_update(), pk=pk)

            if job.status in (Job.COMPLETED, Job.CANCELLED):
                raise Conflict('Cannot reassign a completed or cancelled job.')

            ser = JobAssignSerializer(data=request.data)
            ser.is_valid(raise_exception=True)
            tech = ser.validated_data['assigned_technician_id']
            job.assigned_technician = tech
            job.server_version += 1
            job.save(
                update_fields=['assigned_technician', 'server_version', 'updated_at'],
            )

        job = _job_detail_queryset().get(pk=job.pk)
        return Response(JobDetailSerializer(job).data)
