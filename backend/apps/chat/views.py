from rest_framework import generics, permissions, status
from rest_framework.response import Response

from .models import Conversation, Message
from .serializers import ConversationSerializer, MessageSerializer


class ConversationListCreateView(generics.ListCreateAPIView):
    serializer_class = ConversationSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        return (
            Conversation.objects
            .filter(participants=self.request.user)
            .prefetch_related('participants', 'messages')
            .order_by('-updated_at')
        )

    def perform_create(self, serializer):
        serializer.save()


class MessageListCreateView(generics.ListCreateAPIView):
    serializer_class = MessageSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_conversation(self):
        conv = Conversation.objects.filter(
            id=self.kwargs['conversation_id'],
            participants=self.request.user,
        ).first()
        if conv is None:
            from rest_framework.exceptions import NotFound
            raise NotFound("Conversation not found.")
        return conv

    def get_queryset(self):
        conv = self.get_conversation()
        # Mark all messages in this conversation as read by current user
        unread = conv.messages.exclude(read_by=self.request.user)
        for msg in unread:
            msg.read_by.add(self.request.user)
        return conv.messages.select_related('sender').all()

    def create(self, request, *args, **kwargs):
        conv = self.get_conversation()
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        message = serializer.save(
            conversation=conv,
            sender=request.user,
        )
        # Touch the conversation's updated_at so it bubbles to the top
        conv.save(update_fields=['updated_at'])

        # Dispatch FCM push to other participants (fire-and-forget via Celery)
        try:
            from apps.notifications.tasks import push_new_message
            other_ids = list(
                conv.participants.exclude(id=request.user.id)
                .values_list('id', flat=True)
            )
            push_new_message.delay(
                sender_name=request.user.get_full_name() or request.user.email,
                content=message.content[:120],
                conversation_id=conv.id,
                recipient_ids=other_ids,
            )
        except Exception:
            pass  # Celery / FCM errors must never break the HTTP response

        headers = self.get_success_headers(serializer.data)
        return Response(
            serializer.data,
            status=status.HTTP_201_CREATED,
            headers=headers,
        )
