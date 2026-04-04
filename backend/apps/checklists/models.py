from django.conf import settings
from django.db import models


class ChecklistSchema(models.Model):
    job_type = models.CharField(max_length=100)
    version = models.PositiveIntegerField(default=1)
    fields = models.JSONField(default=list)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('job_type', 'version')

    def __str__(self):
        return f"{self.job_type} v{self.version}"


class ChecklistResponse(models.Model):
    DRAFT = 'draft'
    SUBMITTED = 'submitted'
    STATUS_CHOICES = [
        (DRAFT, 'Draft'),
        (SUBMITTED, 'Submitted'),
    ]

    job = models.OneToOneField(
        'jobs.Job',
        on_delete=models.CASCADE,
        related_name='checklist_response',
    )
    technician = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='checklist_responses',
    )
    field_values = models.JSONField(default=dict)
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default=DRAFT)
    submitted_at = models.DateTimeField(null=True, blank=True)
    synced_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"Checklist for Job #{self.job_id} ({self.status})"


class MediaUpload(models.Model):
    PHOTO = 'photo'
    SIGNATURE = 'signature'
    TYPE_CHOICES = [
        (PHOTO, 'Photo'),
        (SIGNATURE, 'Signature'),
    ]
    PENDING = 'pending'
    UPLOADED = 'uploaded'
    FAILED = 'failed'
    UPLOAD_STATUS_CHOICES = [
        (PENDING, 'Pending'),
        (UPLOADED, 'Uploaded'),
        (FAILED, 'Failed'),
    ]

    checklist_response = models.ForeignKey(
        ChecklistResponse,
        on_delete=models.CASCADE,
        related_name='media_uploads',
    )
    field_key = models.CharField(max_length=100)
    media_type = models.CharField(max_length=20, choices=TYPE_CHOICES)
    file = models.FileField(upload_to='uploads/%Y/%m/%d/')
    s3_url = models.URLField(blank=True, max_length=2000)
    latitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    longitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    captured_at = models.DateTimeField(null=True, blank=True)
    upload_status = models.CharField(max_length=20, choices=UPLOAD_STATUS_CHOICES, default=PENDING)
    upload_attempts = models.PositiveIntegerField(default=0)
    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return f"{self.media_type} — Job #{self.checklist_response.job_id}"
