from django.contrib.auth.models import AbstractUser
from django.db import models


class User(AbstractUser):
    phone_number = models.CharField(max_length=20, blank=True)
    push_token = models.TextField(blank=True)
    push_token_platform = models.CharField(
        max_length=10,
        blank=True,
        choices=[('ios', 'iOS'), ('android', 'Android')],
    )

    class Meta:
        db_table = 'users_user'

    def __str__(self):
        return self.email or self.username
