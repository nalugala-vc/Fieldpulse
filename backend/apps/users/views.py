from django.contrib.auth import get_user_model
from django.db.models import Count, Q
from django.shortcuts import get_object_or_404
from rest_framework import status
from rest_framework.generics import ListAPIView
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.core.pagination import TechnicianCursorPagination
from apps.jobs.models import Job
from apps.users.permissions import IsManager
from apps.users.roles import TECHNICIAN_GROUP
from apps.users.serializers import (
    CurrentUserSerializer,
    CurrentUserUpdateSerializer,
    TechnicianListSerializer,
    TechnicianOverviewSerializer,
    TechnicianUpdateSerializer,
)

User = get_user_model()


class CurrentUserView(APIView):
    """GET/PATCH — own profile (any authenticated user)."""

    permission_classes = [IsAuthenticated]

    def get(self, request):
        return Response(CurrentUserSerializer(request.user).data)

    def patch(self, request):
        serializer = CurrentUserUpdateSerializer(
            request.user,
            data=request.data,
            partial=True,
        )
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response(CurrentUserSerializer(request.user).data)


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
                cancelled_job_count=Count(
                    'assigned_jobs',
                    filter=Q(assigned_jobs__status=Job.CANCELLED),
                ),
            )
            .order_by('first_name', 'last_name', 'email')
        )


class TechnicianDetailUpdateView(APIView):
    """PATCH — update name and phone for a technician (manager only)."""

    permission_classes = [IsAuthenticated, IsManager]

    def patch(self, request, pk):
        user = get_object_or_404(User, pk=pk)
        if not user.is_technician:
            return Response(
                {'detail': 'User is not a technician.'},
                status=status.HTTP_404_NOT_FOUND,
            )
        serializer = TechnicianUpdateSerializer(
            user,
            data=request.data,
            partial=True,
        )
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response(TechnicianListSerializer(user).data)


class TechnicianSuspendView(APIView):
    """POST — set technician inactive (cannot log in; hidden from new job assignment)."""

    permission_classes = [IsAuthenticated, IsManager]

    def post(self, request, pk):
        user = get_object_or_404(User, pk=pk)
        if not user.is_technician:
            return Response(
                {'detail': 'User is not a technician.'},
                status=status.HTTP_404_NOT_FOUND,
            )
        if user.id == request.user.id:
            return Response(
                {'detail': 'You cannot suspend your own account.'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        user.is_active = False
        user.save(update_fields=['is_active'])
        return Response(TechnicianListSerializer(user).data)


class TechnicianActivateView(APIView):
    """POST — re-enable a suspended technician."""

    permission_classes = [IsAuthenticated, IsManager]

    def post(self, request, pk):
        user = get_object_or_404(User, pk=pk)
        if not user.is_technician:
            return Response(
                {'detail': 'User is not a technician.'},
                status=status.HTTP_404_NOT_FOUND,
            )
        user.is_active = True
        user.save(update_fields=['is_active'])
        return Response(TechnicianListSerializer(user).data)
