from django.db.models import Max
from django.db.models.deletion import ProtectedError
from django.shortcuts import get_object_or_404
from rest_framework import status
from rest_framework.generics import ListCreateAPIView
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.checklists.models import ChecklistSchema
from apps.checklists.serializers import (
    ChecklistSchemaCreateSerializer,
    ChecklistSchemaListSerializer,
)
from apps.users.permissions import IsManager


class ChecklistSchemaListCreateView(ListCreateAPIView):
    """GET — list schemas. POST — create next version for a job_type (manager only)."""

    permission_classes = [IsAuthenticated, IsManager]
    queryset = ChecklistSchema.objects.all().order_by('job_type', 'version')
    pagination_class = None

    def get_serializer_class(self):
        if self.request.method == 'POST':
            return ChecklistSchemaCreateSerializer
        return ChecklistSchemaListSerializer


class ChecklistSchemaNewVersionView(APIView):
    """
    PUT /schemas/{id} — fork a new version from an existing schema (does not mutate the row).
    Body: {"fields": [...]}
    """

    permission_classes = [IsAuthenticated, IsManager]

    def put(self, request, pk):
        old = get_object_or_404(ChecklistSchema, pk=pk)
        fields = request.data.get('fields')
        if not isinstance(fields, list):
            return Response(
                {'detail': 'fields must be a JSON array.'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        max_v = (
            ChecklistSchema.objects.filter(job_type=old.job_type).aggregate(
                m=Max('version'),
            )['m']
        ) or 0
        new = ChecklistSchema.objects.create(
            job_type=old.job_type,
            version=max_v + 1,
            fields=fields,
        )
        return Response(
            ChecklistSchemaListSerializer(new).data,
            status=status.HTTP_201_CREATED,
        )

    def delete(self, request, pk):
        """DELETE /schemas/{id}/ — remove schema if no job references it (manager only)."""
        schema = get_object_or_404(ChecklistSchema, pk=pk)
        try:
            schema.delete()
        except ProtectedError:
            return Response(
                {
                    'detail': (
                        'This schema is linked to one or more jobs and cannot be deleted. '
                        'Remove or reassign those jobs first.'
                    ),
                },
                status=status.HTTP_409_CONFLICT,
            )
        return Response(status=status.HTTP_204_NO_CONTENT)
