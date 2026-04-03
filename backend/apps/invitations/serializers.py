from django.contrib.auth import get_user_model
from django.utils import timezone
from rest_framework import serializers

from apps.invitations.models import Invitation

User = get_user_model()


class InvitationCreateSerializer(serializers.ModelSerializer):
    class Meta:
        model = Invitation
        fields = ('email', 'first_name', 'last_name')

    def validate_email(self, value):
        email = value.strip().lower()
        if User.objects.filter(email=email).exists():
            raise serializers.ValidationError(
                'An account with this email already exists.'
            )
        return email


class InvitationListSerializer(serializers.ModelSerializer):
    is_pending = serializers.ReadOnlyField()

    class Meta:
        model = Invitation
        fields = (
            'id',
            'email',
            'first_name',
            'last_name',
            'created_at',
            'expires_at',
            'accepted_at',
            'is_pending',
        )
        read_only_fields = fields


class InvitationCreatedSerializer(serializers.ModelSerializer):
    """Returned once after create — includes token for invite link."""

    token = serializers.UUIDField(read_only=True)

    class Meta:
        model = Invitation
        fields = (
            'id',
            'email',
            'first_name',
            'last_name',
            'token',
            'expires_at',
            'created_at',
        )
        read_only_fields = fields


class InvitationVerifyQuerySerializer(serializers.Serializer):
    token = serializers.UUIDField()


class InvitationAcceptSerializer(serializers.Serializer):
    token = serializers.UUIDField()
    password = serializers.CharField(write_only=True, min_length=8, max_length=128)
    password_confirm = serializers.CharField(
        write_only=True, min_length=8, max_length=128
    )

    def validate(self, attrs):
        if attrs['password'] != attrs['password_confirm']:
            raise serializers.ValidationError(
                {'password_confirm': 'Passwords do not match.'}
            )
        try:
            inv = Invitation.objects.get(
                token=attrs['token'], accepted_at__isnull=True
            )
        except Invitation.DoesNotExist:
            raise serializers.ValidationError(
                {'token': 'Invalid or already used invitation.'}
            )
        if inv.expires_at <= timezone.now():
            raise serializers.ValidationError(
                {'token': 'This invitation has expired.'}
            )
        attrs['invitation'] = inv
        return attrs
