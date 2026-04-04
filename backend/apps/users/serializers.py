from django.contrib.auth import get_user_model
from rest_framework import serializers

User = get_user_model()


class CurrentUserSerializer(serializers.ModelSerializer):
    """Authenticated user's profile (same shape as login `user` payload)."""

    roles = serializers.SerializerMethodField()

    class Meta:
        model = User
        fields = ['id', 'email', 'first_name', 'last_name', 'roles']

    def get_roles(self, obj):
        return list(obj.groups.order_by('name').values_list('name', flat=True))


class CurrentUserUpdateSerializer(serializers.ModelSerializer):
    class Meta:
        model = User
        fields = ['first_name', 'last_name', 'email']

    def validate_email(self, value):
        normalized = value.strip().lower()
        if User.objects.filter(email__iexact=normalized).exclude(pk=self.instance.pk).exists():
            raise serializers.ValidationError('This email is already in use.')
        return normalized


class TechnicianListSerializer(serializers.ModelSerializer):
    roles = serializers.SerializerMethodField()

    class Meta:
        model = User
        fields = [
            'id',
            'email',
            'first_name',
            'last_name',
            'phone_number',
            'is_active',
            'roles',
        ]

    def get_roles(self, obj):
        return list(obj.groups.order_by('name').values_list('name', flat=True))


class TechnicianUpdateSerializer(serializers.ModelSerializer):
    """Partial update of technician profile fields (manager only, via API view)."""

    class Meta:
        model = User
        fields = ['first_name', 'last_name', 'phone_number']


class TechnicianOverviewSerializer(TechnicianListSerializer):
    """Technician row + assigned job counts by status (manager dashboard)."""

    pending_job_count = serializers.IntegerField(read_only=True)
    in_progress_job_count = serializers.IntegerField(read_only=True)
    completed_job_count = serializers.IntegerField(read_only=True)
    cancelled_job_count = serializers.IntegerField(read_only=True)

    class Meta(TechnicianListSerializer.Meta):
        fields = TechnicianListSerializer.Meta.fields + [
            'pending_job_count',
            'in_progress_job_count',
            'completed_job_count',
            'cancelled_job_count',
        ]
