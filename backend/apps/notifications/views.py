from rest_framework import permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import PushToken


class RegisterPushTokenView(APIView):
    """
    POST /api/notifications/push-token/
    Body: { "token": "<FCM token>", "platform": "ios" | "android" }

    Upserts the device push token for the authenticated user.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        token = (request.data.get('token') or '').strip()
        platform = (request.data.get('platform') or '').strip().lower()

        if not token:
            return Response({'error': 'token is required'}, status=status.HTTP_400_BAD_REQUEST)
        if platform not in ('ios', 'android'):
            return Response(
                {'error': "platform must be 'ios' or 'android'"},
                status=status.HTTP_400_BAD_REQUEST,
            )

        PushToken.objects.update_or_create(
            user=request.user,
            defaults={'token': token, 'platform': platform},
        )
        return Response({'status': 'registered'}, status=status.HTTP_200_OK)


class DeletePushTokenView(APIView):
    """
    DELETE /api/notifications/push-token/
    Removes the push token for the authenticated user (on logout).
    """
    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request):
        PushToken.objects.filter(user=request.user).delete()
        return Response(status=status.HTTP_204_NO_CONTENT)
