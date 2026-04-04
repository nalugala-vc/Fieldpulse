from django.conf import settings
from django.db import models


class Notification(models.Model):
    JOB_ASSIGNED = 'job_assigned'
    JOB_STARTED = 'job_started'
    JOB_COMPLETED = 'job_completed'
    JOB_EDITED = 'job_edited'
    NEW_MESSAGE = 'new_message'

    TYPE_CHOICES = [
        (JOB_ASSIGNED, 'Job Assigned'),
        (JOB_STARTED, 'Job Started'),
        (JOB_COMPLETED, 'Job Completed'),
        (JOB_EDITED, 'Job Edited'),
        (NEW_MESSAGE, 'New Message'),
    ]

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='notifications',
    )
    type = models.CharField(max_length=30, choices=TYPE_CHOICES)
    title = models.CharField(max_length=200)
    body = models.CharField(max_length=500)
    data = models.JSONField(default=dict)
    read_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['user', '-created_at']),
            models.Index(fields=['user', 'read_at']),
        ]

    def __str__(self):
        return f"{self.user} — {self.type}"


class PushToken(models.Model):
    IOS = 'ios'
    ANDROID = 'android'
    PLATFORM_CHOICES = [
        (IOS, 'iOS'),
        (ANDROID, 'Android'),
    ]

    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name='device_push_token',
    )
    token = models.TextField()
    platform = models.CharField(max_length=10, choices=PLATFORM_CHOICES)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"{self.user} — {self.platform}"
