"""Settings for `manage.py test --settings=config.settings.test` (no Postgres/Redis required)."""

from .base import *  # noqa: F403, F401

DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.sqlite3',
        'NAME': ':memory:',
    }
}

CACHES = {
    'default': {
        'BACKEND': 'django.core.cache.backends.locmem.LocMemCache',
        'LOCATION': 'fieldpulse-test',
    }
}

EMAIL_BACKEND = 'django.core.mail.backends.locmem.EmailBackend'

PASSWORD_HASHERS = [
    'django.contrib.auth.hashers.MD5PasswordHasher',
]

# django_ratelimit requires a shared cache; LocMem fails system checks.
SILENCED_SYSTEM_CHECKS = ['django_ratelimit.E003']
