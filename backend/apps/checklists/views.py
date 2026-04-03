from rest_framework.generics import ListAPIView
from rest_framework.permissions import IsAuthenticated

from apps.checklists.models import ChecklistSchema
from apps.checklists.serializers import ChecklistSchemaListSerializer
from apps.users.permissions import IsManager


class ChecklistSchemaListView(ListAPIView):
    """GET — all checklist schemas (Manager only)."""

    permission_classes = [IsAuthenticated, IsManager]
    serializer_class = ChecklistSchemaListSerializer
    queryset = ChecklistSchema.objects.all().order_by('job_type', 'version')
    pagination_class = None
