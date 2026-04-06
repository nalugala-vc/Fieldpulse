from decimal import Decimal, InvalidOperation, ROUND_HALF_UP

from django.contrib.auth import get_user_model
from rest_framework import serializers

from apps.checklists.models import ChecklistResponse, ChecklistSchema, MediaUpload
from apps.core.storage_urls import client_facing_media_url
from apps.jobs.models import Job
from apps.users.roles import TECHNICIAN_GROUP

User = get_user_model()


def _technician_queryset():
    return (
        User.objects.filter(groups__name=TECHNICIAN_GROUP, is_active=True)
        .distinct()
    )


def _quantize_lat_lng(value):
    """Match Job.latitude/longitude DecimalField(max_digits=9, decimal_places=6)."""
    if value is None:
        return None
    try:
        d = Decimal(str(float(value)))
    except (InvalidOperation, ValueError, TypeError):
        raise serializers.ValidationError('Invalid coordinate.')
    return d.quantize(Decimal('0.000001'), rounding=ROUND_HALF_UP)


class ChecklistMediaSerializer(serializers.ModelSerializer):
    """Read-only URLs for manager review of submitted checklist."""

    url = serializers.SerializerMethodField()

    class Meta:
        model = MediaUpload
        fields = [
            'id',
            'field_key',
            'media_type',
            'url',
            'upload_status',
            'captured_at',
        ]

    def get_url(self, obj):
        # Prefer regenerating a fresh presigned URL from the stored file so that
        # the host always matches the current MINIO_ENDPOINT — this fixes stale
        # `s3_url` records that were saved with a different host (e.g. localhost
        # vs. the LAN IP needed by physical devices).
        if obj.file and obj.file.name:
            try:
                return client_facing_media_url(obj.file.url)
            except Exception:
                pass
        return client_facing_media_url(obj.s3_url or '')


class ChecklistResponseDetailSerializer(serializers.ModelSerializer):
    media_uploads = ChecklistMediaSerializer(many=True, read_only=True)

    class Meta:
        model = ChecklistResponse
        fields = [
            'id',
            'technician',
            'field_values',
            'status',
            'submitted_at',
            'synced_at',
            'created_at',
            'updated_at',
            'media_uploads',
        ]


class ChecklistResponseUpsertSerializer(serializers.ModelSerializer):
    """Technician POST /jobs/{id}/checklist — save draft or submit."""

    class Meta:
        model = ChecklistResponse
        fields = ['field_values', 'status']

    def validate_status(self, value):
        if value not in (ChecklistResponse.DRAFT, ChecklistResponse.SUBMITTED):
            raise serializers.ValidationError('status must be "draft" or "submitted".')
        return value

    def validate_field_values(self, value):
        if not isinstance(value, dict):
            raise serializers.ValidationError('field_values must be a JSON object.')
        return value


class ChecklistSchemaSerializer(serializers.ModelSerializer):
    class Meta:
        model = ChecklistSchema
        fields = ['id', 'job_type', 'version', 'fields', 'created_at']


class JobListSerializer(serializers.ModelSerializer):
    assigned_technician_name = serializers.SerializerMethodField()

    class Meta:
        model = Job
        fields = [
            'id',
            'customer_name',
            'customer_phone',
            'address',
            'latitude',
            'longitude',
            'description',
            'notes',
            'scheduled_start',
            'scheduled_end',
            'status',
            'assigned_technician_id',
            'assigned_technician_name',
            'checklist_schema_id',
            'server_version',
            'created_at',
            'updated_at',
        ]

    def get_assigned_technician_name(self, obj):
        tech = obj.assigned_technician
        if tech is None:
            return ''
        name = f'{tech.first_name or ""} {tech.last_name or ""}'.strip()
        return name or (tech.email or '')


class JobCreateSerializer(serializers.ModelSerializer):
    assigned_technician_id = serializers.PrimaryKeyRelatedField(
        queryset=_technician_queryset(),
        source='assigned_technician',
    )
    checklist_schema_id = serializers.PrimaryKeyRelatedField(
        queryset=ChecklistSchema.objects.all(),
        source='checklist_schema',
    )

    class Meta:
        model = Job
        fields = [
            'customer_name',
            'customer_phone',
            'address',
            'latitude',
            'longitude',
            'description',
            'notes',
            'scheduled_start',
            'scheduled_end',
            'assigned_technician_id',
            'checklist_schema_id',
        ]

    def validate_latitude(self, value):
        return _quantize_lat_lng(value)

    def validate_longitude(self, value):
        return _quantize_lat_lng(value)

    def create(self, validated_data):
        validated_data['status'] = Job.PENDING
        return Job.objects.create(**validated_data)


class JobUpdateSerializer(serializers.ModelSerializer):
    assigned_technician_id = serializers.PrimaryKeyRelatedField(
        queryset=_technician_queryset(),
        source='assigned_technician',
        required=False,
        allow_null=True,
    )
    checklist_schema_id = serializers.PrimaryKeyRelatedField(
        queryset=ChecklistSchema.objects.all(),
        source='checklist_schema',
        required=False,
        allow_null=True,
    )

    class Meta:
        model = Job
        fields = [
            'customer_name',
            'customer_phone',
            'address',
            'latitude',
            'longitude',
            'description',
            'notes',
            'scheduled_start',
            'scheduled_end',
            'assigned_technician_id',
            'checklist_schema_id',
        ]

    def validate_latitude(self, value):
        return _quantize_lat_lng(value)

    def validate_longitude(self, value):
        return _quantize_lat_lng(value)


class JobDetailSerializer(serializers.ModelSerializer):
    checklist_schema = ChecklistSchemaSerializer(read_only=True, allow_null=True)
    checklist_response = serializers.SerializerMethodField()

    class Meta:
        model = Job
        fields = [
            'id',
            'customer_name',
            'customer_phone',
            'address',
            'latitude',
            'longitude',
            'description',
            'notes',
            'scheduled_start',
            'scheduled_end',
            'status',
            'assigned_technician_id',
            'checklist_schema',
            'checklist_response',
            'server_version',
            'created_at',
            'updated_at',
        ]

    def get_checklist_response(self, obj):
        try:
            cr = obj.checklist_response
        except ChecklistResponse.DoesNotExist:
            return None
        return ChecklistResponseDetailSerializer(cr).data


class JobStartSerializer(serializers.Serializer):
    """Technician POST /jobs/{id}/start/ — current device coordinates (pending only)."""

    latitude = serializers.FloatField()
    longitude = serializers.FloatField()
    site_latitude = serializers.FloatField(required=False, allow_null=True)
    site_longitude = serializers.FloatField(required=False, allow_null=True)

    def validate(self, attrs):
        la = attrs.get('site_latitude')
        lo = attrs.get('site_longitude')
        if (la is None) != (lo is None):
            raise serializers.ValidationError(
                'site_latitude and site_longitude must both be sent together.',
            )
        return attrs


class JobAssignSerializer(serializers.Serializer):
    assigned_technician_id = serializers.PrimaryKeyRelatedField(
        queryset=_technician_queryset(),
    )
