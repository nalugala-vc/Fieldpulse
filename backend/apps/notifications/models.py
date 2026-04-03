from django.conf import settings
from django.db import models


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
