from django.contrib.auth import get_user_model
from django.db.models import Q
from rest_framework import serializers

from apps.users.roles import MANAGER_GROUP, TECHNICIAN_GROUP

from .models import Conversation, Message

User = get_user_model()


class ParticipantSerializer(serializers.ModelSerializer):
    full_name = serializers.SerializerMethodField()

    class Meta:
        model = User
        fields = ['id', 'email', 'full_name']

    def get_full_name(self, obj):
        return obj.get_full_name() or obj.email


class ChatDirectorySerializer(serializers.ModelSerializer):
    """Active managers and technicians (for starting a new DM), excluding self."""

    full_name = serializers.SerializerMethodField()
    role = serializers.SerializerMethodField()
    roles = serializers.SerializerMethodField()

    class Meta:
        model = User
        fields = ['id', 'email', 'full_name', 'role', 'roles']

    def get_full_name(self, obj):
        return obj.get_full_name() or obj.email

    def _group_names(self, obj):
        return {g.name for g in obj.groups.all()}

    def get_roles(self, obj):
        names = self._group_names(obj)
        out = []
        if MANAGER_GROUP in names:
            out.append('manager')
        if TECHNICIAN_GROUP in names:
            out.append('technician')
        return out

    def get_role(self, obj):
        """Single label for display; managers who are also technicians show as manager first."""
        names = self._group_names(obj)
        if MANAGER_GROUP in names:
            return 'manager'
        if TECHNICIAN_GROUP in names:
            return 'technician'
        return ''


class MessageSerializer(serializers.ModelSerializer):
    sender_id = serializers.IntegerField(source='sender.id', read_only=True)
    sender_name = serializers.SerializerMethodField()
    is_mine = serializers.SerializerMethodField()

    class Meta:
        model = Message
        fields = [
            'id', 'conversation', 'sender_id', 'sender_name',
            'content', 'created_at', 'is_mine',
        ]
        read_only_fields = [
            'id', 'conversation', 'sender_id', 'sender_name',
            'created_at', 'is_mine',
        ]

    def get_sender_name(self, obj):
        return obj.sender.get_full_name() or obj.sender.email

    def get_is_mine(self, obj):
        request = self.context.get('request')
        if request and request.user.is_authenticated:
            return obj.sender_id == request.user.id
        return False


class ConversationSerializer(serializers.ModelSerializer):
    participants = ParticipantSerializer(many=True, read_only=True)
    participant_ids = serializers.ListField(
        child=serializers.IntegerField(),
        write_only=True,
    )
    last_message = serializers.SerializerMethodField()
    unread_count = serializers.SerializerMethodField()

    class Meta:
        model = Conversation
        fields = [
            'id', 'participants', 'participant_ids',
            'last_message', 'unread_count', 'created_at', 'updated_at',
        ]
        read_only_fields = ['id', 'created_at', 'updated_at']

    def get_last_message(self, obj):
        msg = obj.last_message
        if msg is None:
            return None
        return {
            'id': msg.id,
            'content': msg.content,
            'sender_id': msg.sender_id,
            'created_at': msg.created_at,
        }

    def get_unread_count(self, obj):
        request = self.context.get('request')
        if not request or not request.user.is_authenticated:
            return 0
        return obj.messages.exclude(read_by=request.user).exclude(
            sender=request.user
        ).count()

    def validate_participant_ids(self, value):
        """DMs are only allowed with active managers or technicians (including tech–tech)."""
        request = self.context.get('request')
        if request is None or not request.user.is_authenticated:
            return value
        ids = list(dict.fromkeys(value))
        if not ids:
            raise serializers.ValidationError('At least one participant is required.')
        if request.user.id in ids:
            raise serializers.ValidationError('Do not include yourself in participant_ids.')
        allowed = (
            User.objects.filter(pk__in=ids, is_active=True)
            .filter(
                Q(groups__name=MANAGER_GROUP) | Q(groups__name=TECHNICIAN_GROUP),
            )
            .distinct()
        )
        allowed_ids = set(allowed.values_list('id', flat=True))
        if allowed_ids != set(ids):
            raise serializers.ValidationError(
                'You can only message active managers or technicians.',
            )
        return ids

    def create(self, validated_data):
        participant_ids = validated_data.pop('participant_ids')
        request = self.context['request']

        # Always include the requesting user
        all_ids = list({request.user.id} | set(participant_ids))

        # Return existing DM conversation if one exists between exactly these users
        if len(all_ids) == 2:
            for c in Conversation.objects.filter(
                participants__id__in=all_ids
            ).distinct():
                ids_in_conv = set(c.participants.values_list('id', flat=True))
                if ids_in_conv == set(all_ids):
                    return c

        conv = Conversation.objects.create()
        conv.participants.set(all_ids)
        return conv
