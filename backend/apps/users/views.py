from django.contrib.auth import get_user_model
from rest_framework.generics import ListAPIView
from rest_framework.permissions import IsAuthenticated

from apps.core.pagination import TechnicianCursorPagination
from apps.users.permissions import IsManager
from apps.users.roles import TECHNICIAN_GROUP
from apps.users.serializers import TechnicianListSerializer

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
