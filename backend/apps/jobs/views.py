from django.db import transaction
from django.shortcuts import get_object_or_404
from django.utils.dateparse import parse_date
from rest_framework import status
from rest_framework.generics import ListCreateAPIView, RetrieveUpdateAPIView
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.core.conflict import Conflict
from apps.core.pagination import JobCursorPagination
from apps.jobs.models import Job
from apps.jobs.serializers import (
    JobAssignSerializer,
    JobCreateSerializer,
    JobDetailSerializer,
    JobListSerializer,
    JobUpdateSerializer,
)
from apps.users.permissions import IsManager


class JobListCreateView(ListCreateAPIView):
    """
    GET — manager's jobs (cursor pagination, filters).
    POST — create job (assigned_technician_id, checklist_schema_id required).
    """

    permission_classes = [IsAuthenticated, IsManager]
    pagination_class = JobCursorPagination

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
        if scheduled_from:
            qs = qs.filter(scheduled_start__gte=scheduled_from)

        scheduled_to = params.get('scheduled_to')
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
        detail = JobDetailSerializer(
            Job.objects.select_related(
                'assigned_technician',
                'checklist_schema',
                'checklist_response',
            ).get(pk=job.pk)
        )
        headers = self.get_success_headers(detail.data)
        return Response(detail.data, status=status.HTTP_201_CREATED, headers=headers)


class JobDetailView(RetrieveUpdateAPIView):
    """GET full detail (incl. checklist response). PUT/PATCH only while pending."""

    permission_classes = [IsAuthenticated, IsManager]
    queryset = (
        Job.objects.select_related(
            'assigned_technician',
            'checklist_schema',
            'checklist_response',
        ).all()
    )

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
        job = (
            Job.objects.select_related(
                'assigned_technician',
                'checklist_schema',
                'checklist_response',
            ).get(pk=job.pk)
        )
        return Response(JobDetailSerializer(job).data)

    def perform_update(self, serializer):
        instance = serializer.save()
        Job.objects.filter(pk=instance.pk).update(
            server_version=instance.server_version + 1
        )


class JobAssignView(APIView):
    """POST — reassign job to another technician."""

    permission_classes = [IsAuthenticated, IsManager]

    def post(self, request, pk):
        with transaction.atomic():
            job = get_object_or_404(Job.objects.select_for_update(), pk=pk)

            if job.status == Job.COMPLETED:
                raise Conflict('Cannot reassign a completed job.')

            ser = JobAssignSerializer(data=request.data)
            ser.is_valid(raise_exception=True)
            tech = ser.validated_data['assigned_technician_id']
            job.assigned_technician = tech
            job.server_version += 1
            job.save(update_fields=['assigned_technician', 'server_version', 'updated_at'])

        job = (
            Job.objects.select_related(
                'assigned_technician',
                'checklist_schema',
                'checklist_response',
            ).get(pk=job.pk)
        )
        return Response(JobDetailSerializer(job).data)
