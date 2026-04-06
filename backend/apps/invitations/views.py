from datetime import timedelta

from django.contrib.auth import get_user_model
from django.contrib.auth.models import Group
from django.utils import timezone
from rest_framework import status
from rest_framework.generics import ListCreateAPIView
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.invitations.models import Invitation
from apps.invitations.serializers import (
    InvitationAcceptSerializer,
    InvitationCreateSerializer,
    InvitationCreatedSerializer,
    InvitationListSerializer,
    InvitationVerifyQuerySerializer,
)
from apps.users.permissions import IsManager
from apps.users.roles import TECHNICIAN_GROUP

# Temporary password issued to every new technician account.
# The technician should change this on first login via Profile → Change Password.
_TEMP_PASSWORD = '123456'


class InvitationListCreateView(ListCreateAPIView):
    """
    GET: invitations sent by the current manager.
    POST: Create a technician account immediately and return the temporary
          credentials so the manager can hand them to the technician.
          The technician can change the password via Profile → Change Password.
    """

    permission_classes = [IsAuthenticated, IsManager]

    def get_queryset(self):
        return Invitation.objects.filter(invited_by=self.request.user)

    def get_serializer_class(self):
        if self.request.method == 'POST':
            return InvitationCreateSerializer
        return InvitationListSerializer

    def perform_create(self, serializer):
        email = serializer.validated_data['email']
        Invitation.objects.filter(email=email, accepted_at__isnull=True).delete()
        expires_at = timezone.now() + timedelta(days=7)
        serializer.save(invited_by=self.request.user, expires_at=expires_at)

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        self.perform_create(serializer)
        instance = serializer.instance

        # Auto-create the technician account so they can log in straight away
        # without needing to go through an accept-link flow.
        UserModel = get_user_model()
        if UserModel.objects.filter(email=instance.email).exists():
            # A previous failed request already created the user — clean up the
            # dangling invitation and tell the manager clearly.
            instance.delete()
            return Response(
                {'detail': f'An account for {instance.email} already exists. '
                           'Ask the technician to log in with their existing credentials.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        user = UserModel.objects.create_user(
            email=instance.email,
            password=_TEMP_PASSWORD,
            first_name=instance.first_name or '',
            last_name=instance.last_name or '',
        )
        user.groups.add(Group.objects.get(name=TECHNICIAN_GROUP))

        # Mark the invitation as immediately accepted.
        instance.accepted_at = timezone.now()
        instance.save(update_fields=['accepted_at'])

        data = InvitationCreatedSerializer(instance).data
        # Return the temporary password once so the manager can share it.
        data['temp_password'] = _TEMP_PASSWORD
        return Response(data, status=status.HTTP_201_CREATED)


class InvitationVerifyView(APIView):
    """Public: check token and return email / name hints for the accept form."""

    permission_classes = [AllowAny]

    def get(self, request):
        q = InvitationVerifyQuerySerializer(data=request.query_params)
        q.is_valid(raise_exception=True)
        token = q.validated_data['token']
        try:
            inv = Invitation.objects.get(token=token, accepted_at__isnull=True)
        except Invitation.DoesNotExist:
            return Response(
                {'valid': False, 'detail': 'Invalid or already used invitation.'},
                status=status.HTTP_404_NOT_FOUND,
            )
        if inv.expires_at <= timezone.now():
            return Response(
                {'valid': False, 'detail': 'This invitation has expired.'},
                status=status.HTTP_410_GONE,
            )
        return Response(
            {
                'valid': True,
                'email': inv.email,
                'first_name': inv.first_name,
                'last_name': inv.last_name,
                'expires_at': inv.expires_at,
            }
        )


class InvitationAcceptView(APIView):
    """Public: create technician account from a valid invitation token."""

    permission_classes = [AllowAny]

    def post(self, request):
        serializer = InvitationAcceptSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        inv = serializer.validated_data['invitation']
        password = serializer.validated_data['password']

        UserModel = get_user_model()
        if UserModel.objects.filter(email=inv.email).exists():
            return Response(
                {'detail': 'An account with this email already exists.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        user = UserModel.objects.create_user(
            email=inv.email,
            password=password,
            first_name=inv.first_name,
            last_name=inv.last_name,
        )
        tech = Group.objects.get(name=TECHNICIAN_GROUP)
        user.groups.add(tech)
        inv.accepted_at = timezone.now()
        inv.save(update_fields=['accepted_at'])
        return Response(
            {'detail': 'Account created. You can sign in.'},
            status=status.HTTP_201_CREATED,
        )
