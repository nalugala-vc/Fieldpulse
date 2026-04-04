from django.db.models import Max

from rest_framework import serializers

from apps.checklists.models import ChecklistSchema


class ChecklistSchemaListSerializer(serializers.ModelSerializer):
    class Meta:
        model = ChecklistSchema
        fields = ['id', 'job_type', 'version', 'fields', 'created_at']


class ChecklistSchemaCreateSerializer(serializers.ModelSerializer):
    """POST /schemas — next version for [job_type]."""

    class Meta:
        model = ChecklistSchema
        fields = ['id', 'job_type', 'version', 'fields', 'created_at']
        read_only_fields = ['id', 'version', 'created_at']
        # Model unique_together (job_type, version) would run before create() and
        # assume version=1 (model default), blocking "second schema for same job_type".
        # Version is set in create() from Max(version)+1 instead.
        validators = []

    def validate_fields(self, value):
        if not isinstance(value, list):
            raise serializers.ValidationError('fields must be a JSON array.')
        return value

    def create(self, validated_data):
        job_type = validated_data['job_type']
        max_v = (
            ChecklistSchema.objects.filter(job_type=job_type).aggregate(
                m=Max('version'),
            )['m']
        ) or 0
        validated_data['version'] = max_v + 1
        return super().create(validated_data)
