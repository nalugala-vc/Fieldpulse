"""
Django Channels WebSocket consumer for real-time chat.

Connection URL: ws://<host>/ws/chat/<conversation_id>/
Authentication:  JWT token passed as ?token=<access_token> query param.

On connect the consumer:
  1. Authenticates the user via JWT.
  2. Checks the user is a participant of the conversation.
  3. Joins the channel group ``chat_<conversation_id>``.

On receive (text frame, JSON):
  {
    "type": "chat_message",
    "content": "<text>"
  }

The consumer saves the message to the DB, dispatches an FCM push to other
participants, then broadcasts the message to every connected client in the group:
  {
    "type": "chat_message",
    "message": { ...MessageSerializer fields... }
  }
"""

import json

from channels.db import database_sync_to_async
from channels.generic.websocket import AsyncWebsocketConsumer
from django.contrib.auth import get_user_model

User = get_user_model()


class ChatConsumer(AsyncWebsocketConsumer):
    async def connect(self):
        self.conversation_id = self.scope['url_route']['kwargs']['conversation_id']
        self.group_name = f'chat_{self.conversation_id}'

        # Authenticate
        user = await self._get_user()
        if user is None:
            await self.close(code=4001)
            return

        # Authorise
        if not await self._is_participant(user):
            await self.close(code=4003)
            return

        self.user = user

        await self.channel_layer.group_add(self.group_name, self.channel_name)
        await self.accept()

    async def disconnect(self, code):
        if hasattr(self, 'group_name'):
            await self.channel_layer.group_discard(self.group_name, self.channel_name)

    async def receive(self, text_data=None, bytes_data=None):
        if not text_data:
            return
        try:
            data = json.loads(text_data)
        except json.JSONDecodeError:
            return

        if data.get('type') != 'chat_message':
            return

        content = (data.get('content') or '').strip()
        if not content:
            return

        message = await self._save_message(content)

        payload = {
            'type': 'chat_message',
            'message': {
                'id': message.id,
                'conversation': self.conversation_id,
                'sender_id': self.user.id,
                'sender_name': self.user.get_full_name() or self.user.email,
                'content': message.content,
                'created_at': message.created_at.isoformat(),
                'is_mine': False,  # will be overridden client-side
            },
        }
        await self.channel_layer.group_send(self.group_name, payload)

        # Fire FCM push asynchronously
        await self._push_notification(message)

    async def chat_message(self, event):
        """Called when a message is broadcast to the group."""
        msg = event['message']
        # Annotate whether this message belongs to the receiving user
        msg['is_mine'] = (msg['sender_id'] == self.user.id)
        await self.send(text_data=json.dumps({'type': 'chat_message', 'message': msg}))

    # ── Helpers ────────────────────────────────────────────────────────────────

    async def _get_user(self):
        """Extract user from JWT token in query string."""
        try:
            from rest_framework_simplejwt.tokens import AccessToken
            qs = dict(
                pair.split('=', 1)
                for pair in self.scope.get('query_string', b'').decode().split('&')
                if '=' in pair
            )
            token_str = qs.get('token', '')
            if not token_str:
                return None
            token = AccessToken(token_str)
            user_id = token.payload.get('user_id')
            return await database_sync_to_async(User.objects.get)(id=user_id)
        except Exception:
            return None

    @database_sync_to_async
    def _is_participant(self, user):
        from .models import Conversation
        return Conversation.objects.filter(
            id=self.conversation_id,
            participants=user,
        ).exists()

    @database_sync_to_async
    def _save_message(self, content):
        from .models import Conversation, Message
        conv = Conversation.objects.get(id=self.conversation_id)
        msg = Message.objects.create(
            conversation=conv,
            sender=self.user,
            content=content,
        )
        msg.read_by.add(self.user)
        conv.save(update_fields=['updated_at'])
        return msg

    @database_sync_to_async
    def _push_notification(self, message):
        try:
            from apps.notifications.tasks import push_new_message
            from .models import Conversation
            conv = Conversation.objects.get(id=self.conversation_id)
            recipient_ids = list(
                conv.participants.exclude(id=self.user.id)
                .values_list('id', flat=True)
            )
            push_new_message.delay(
                sender_name=self.user.get_full_name() or self.user.email,
                content=message.content[:120],
                conversation_id=self.conversation_id,
                recipient_ids=recipient_ids,
            )
        except Exception:
            pass
