from django.contrib.auth import get_user_model
from django.db.models import Count, Q
from rest_framework.generics import ListAPIView
from rest_framework.permissions import IsAuthenticated

from apps.core.pagination import TechnicianCursorPagination
from apps.jobs.models import Job
from apps.users.permissions import IsManager
from apps.users.roles import TECHNICIAN_GROUP
from apps.users.serializers import TechnicianListSerializer, TechnicianOverviewSerializer

User = get_user_model()


class TechnicianListView(ListAPIView):
    """
    GET — paginated list of technician accounts (Manager only).
    """

    permission_classes = [IsAuthenticated, IsManager]
    serializer_class = TechnicianListSerializer
    pagination_class = TechnicianCursorPagination

    def get_queryset(self):
        return User.objects.filter(groups__name=TECHNICIAN_GROUP).distinct()


class TechnicianOverviewView(ListAPIView):
    """
    GET — technicians with Pending / In Progress / Completed job counts (Manager only).
    """

    permission_classes = [IsAuthenticated, IsManager]
    serializer_class = TechnicianOverviewSerializer
    pagination_class = None

    def get_queryset(self):
        return (
            User.objects.filter(groups__name=TECHNICIAN_GROUP)
            .distinct()
            .annotate(
                pending_job_count=Count(
                    'assigned_jobs',
                    filter=Q(assigned_jobs__status=Job.PENDING),
                ),
                in_progress_job_count=Count(
                    'assigned_jobs',
                    filter=Q(assigned_jobs__status=Job.IN_PROGRESS),
                ),
                completed_job_count=Count(
                    'assigned_jobs',
                    filter=Q(assigned_jobs__status=Job.COMPLETED),
                ),
            )
            .order_by('first_name', 'last_name', 'email')
        )
