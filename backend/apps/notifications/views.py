from django.utils import timezone
from rest_framework import permissions, serializers, status
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import Notification, PushToken


# ── Push token management ──────────────────────────────────────────────────

class RegisterPushTokenView(APIView):
    """
    POST /api/notifications/push-token/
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
    """DELETE /api/notifications/push-token/ — remove token on logout."""
    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request):
        PushToken.objects.filter(user=request.user).delete()
        return Response(status=status.HTTP_204_NO_CONTENT)


# ── Notification inbox ─────────────────────────────────────────────────────

class _NotificationSerializer(serializers.ModelSerializer):
    class Meta:
        model = Notification
        fields = ['id', 'type', 'title', 'body', 'data', 'read_at', 'created_at']


class NotificationListView(APIView):
    """
    GET /api/notifications/
    Returns the 50 most recent notifications for the current user.
    Supports ?unread_only=true to filter unread.
    """
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        qs = Notification.objects.filter(user=request.user)
        if request.query_params.get('unread_only') == 'true':
            qs = qs.filter(read_at__isnull=True)
        notifications = qs[:50]
        return Response(_NotificationSerializer(notifications, many=True).data)


class MarkNotificationReadView(APIView):
    """POST /api/notifications/{id}/read/ — mark a single notification as read."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, pk):
        updated = Notification.objects.filter(
            pk=pk, user=request.user, read_at__isnull=True
        ).update(read_at=timezone.now())
        if updated == 0:
            # Already read or not found — still return 200
            pass
        return Response({'status': 'ok'})


class MarkAllNotificationsReadView(APIView):
    """POST /api/notifications/read-all/ — mark all unread as read."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        Notification.objects.filter(
            user=request.user, read_at__isnull=True
        ).update(read_at=timezone.now())
        return Response({'status': 'ok'})


class UnreadCountView(APIView):
    """GET /api/notifications/unread-count/"""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        count = Notification.objects.filter(
            user=request.user, read_at__isnull=True
        ).count()
        return Response({'count': count})
