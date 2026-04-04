from django.contrib.auth import get_user_model
from rest_framework import serializers

User = get_user_model()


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
            'roles',
        ]

    def get_roles(self, obj):
        return list(obj.groups.order_by('name').values_list('name', flat=True))


class TechnicianOverviewSerializer(TechnicianListSerializer):
    """Technician row + assigned job counts by status (manager dashboard)."""

    pending_job_count = serializers.IntegerField(read_only=True)
    in_progress_job_count = serializers.IntegerField(read_only=True)
    completed_job_count = serializers.IntegerField(read_only=True)

    class Meta(TechnicianListSerializer.Meta):
        fields = TechnicianListSerializer.Meta.fields + [
            'pending_job_count',
            'in_progress_job_count',
            'completed_job_count',
        ]
