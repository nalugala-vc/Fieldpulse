from rest_framework import status
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.views import (
    TokenBlacklistView,
    TokenObtainPairView,
    TokenRefreshView,
)

from apps.authentication.api.serializers import (
    EmailTokenObtainPairSerializer,
    PasswordChangeSerializer,
)


class LoginView(TokenObtainPairView):
    """POST email + password → access, refresh, user."""

    serializer_class = EmailTokenObtainPairSerializer


class RefreshView(TokenRefreshView):
    """POST refresh → new access (and rotated refresh when configured)."""


class LogoutView(TokenBlacklistView):
    """POST refresh → blacklist outstanding token (server-side session end)."""


class PasswordChangeView(APIView):
    """POST — change password while authenticated (old + new + confirm)."""

    permission_classes = [IsAuthenticated]

    def post(self, request):
        serializer = PasswordChangeSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user = request.user
        if not user.check_password(serializer.validated_data['old_password']):
            return Response(
                {'detail': 'Current password is incorrect.'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        user.set_password(serializer.validated_data['new_password'])
        user.save(update_fields=['password'])
        return Response(
            {'detail': 'Password updated successfully.'},
            status=status.HTTP_200_OK,
        )
