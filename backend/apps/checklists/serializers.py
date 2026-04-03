from rest_framework import serializers

from apps.checklists.models import ChecklistSchema


class ChecklistSchemaListSerializer(serializers.ModelSerializer):
    class Meta:
        model = ChecklistSchema
        fields = ['id', 'job_type', 'version', 'fields', 'created_at']
