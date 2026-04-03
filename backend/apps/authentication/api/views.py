from rest_framework_simplejwt.views import (
    TokenBlacklistView,
    TokenObtainPairView,
    TokenRefreshView,
)

from apps.authentication.api.serializers import EmailTokenObtainPairSerializer


class LoginView(TokenObtainPairView):
    """POST email + password → access, refresh, user."""

    serializer_class = EmailTokenObtainPairSerializer


class RefreshView(TokenRefreshView):
    """POST refresh → new access (and rotated refresh when configured)."""


class LogoutView(TokenBlacklistView):
    """POST refresh → blacklist outstanding token (server-side session end)."""
