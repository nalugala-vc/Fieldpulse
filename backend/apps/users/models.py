from django.contrib.auth.models import AbstractUser, BaseUserManager
from django.db import models

from apps.users.roles import MANAGER_GROUP, TECHNICIAN_GROUP


class UserManager(BaseUserManager):
    use_in_migrations = True

    def _create_user(self, email, password, **extra_fields):
        if not email:
            raise ValueError('Users must have an email address')
        email = self.normalize_email(email)
        user = self.model(email=email, **extra_fields)
        user.set_password(password)
        user.save(using=self._db)
        return user

    def create_user(self, email, password=None, **extra_fields):
        extra_fields.setdefault('is_staff', False)
        extra_fields.setdefault('is_superuser', False)
        return self._create_user(email, password, **extra_fields)

    def create_superuser(self, email, password=None, **extra_fields):
        extra_fields.setdefault('is_staff', True)
        extra_fields.setdefault('is_superuser', True)
        if extra_fields.get('is_staff') is not True:
            raise ValueError('Superuser must have is_staff=True.')
        if extra_fields.get('is_superuser') is not True:
            raise ValueError('Superuser must have is_superuser=True.')
        return self._create_user(email, password, **extra_fields)


class User(AbstractUser):
    username = None
    email = models.EmailField('email address', unique=True)

    phone_number = models.CharField(max_length=20, blank=True)
    push_token = models.TextField(blank=True)
    push_token_platform = models.CharField(
        max_length=10,
        blank=True,
        choices=[('ios', 'iOS'), ('android', 'Android')],
    )

    objects = UserManager()

    USERNAME_FIELD = 'email'
    REQUIRED_FIELDS = []

    class Meta:
        db_table = 'users_user'

    def __str__(self):
        return self.email

    def has_role_group(self, group_name: str) -> bool:
        return self.groups.filter(name=group_name).exists()

    @property
    def is_manager(self) -> bool:
        return self.has_role_group(MANAGER_GROUP)

    @property
    def is_technician(self) -> bool:
        return self.has_role_group(TECHNICIAN_GROUP)
