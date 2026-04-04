from django.conf import settings
from django.db import models


class Conversation(models.Model):
    """
    A conversation thread between two or more users.

    For a direct message (DM) the ``participants`` will always be exactly two
    users.  Group conversations are supported by adding more participants.
    """
    participants = models.ManyToManyField(
        settings.AUTH_USER_MODEL,
        related_name='conversations',
    )
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-updated_at']

    def __str__(self):
        names = ', '.join(
            u.get_full_name() or u.email
            for u in self.participants.all()[:3]
        )
        return f"Conversation({names})"

    @property
    def last_message(self):
        return self.messages.order_by('-created_at').first()


class Message(models.Model):
    conversation = models.ForeignKey(
        Conversation,
        on_delete=models.CASCADE,
        related_name='messages',
    )
    sender = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='sent_messages',
    )
    content = models.TextField()
    created_at = models.DateTimeField(auto_now_add=True)

    # Tracks which participants have seen this message.
    read_by = models.ManyToManyField(
        settings.AUTH_USER_MODEL,
        related_name='read_messages',
        blank=True,
    )

    class Meta:
        ordering = ['created_at']

    def __str__(self):
        return f"Message({self.sender_id} → {self.conversation_id})"
