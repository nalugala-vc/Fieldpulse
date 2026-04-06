from django.contrib.auth.models import Group
from django.core.management.base import BaseCommand

from apps.users.models import User
from apps.users.roles import MANAGER_GROUP, TECHNICIAN_GROUP

DEFAULT_MANAGER_EMAIL = 'manager@fieldpulse.demo'
DEFAULT_MANAGER_PASSWORD = 'Demo@1234'

DEFAULT_TECHNICIAN_EMAIL = 'technician@fieldpulse.demo'
DEFAULT_TECHNICIAN_PASSWORD = 'Demo@1234'


class Command(BaseCommand):
    help = (
        'Creates Manager and Technician groups and seeds demo accounts. '
        'Safe to run multiple times.\n\n'
        f'  Manager:     {DEFAULT_MANAGER_EMAIL} / {DEFAULT_MANAGER_PASSWORD}\n'
        f'  Technician:  {DEFAULT_TECHNICIAN_EMAIL} / {DEFAULT_TECHNICIAN_PASSWORD}'
    )

    def add_arguments(self, parser):
        parser.add_argument(
            '--email',
            default=DEFAULT_MANAGER_EMAIL,
            help='Manager user email (default: manager@fieldpulse.demo)',
        )
        parser.add_argument(
            '--password',
            default=DEFAULT_MANAGER_PASSWORD,
            help='Manager user password (default: Demo@1234)',
        )
        parser.add_argument(
            '--reset-password',
            action='store_true',
            help='Set password even if the user already exists',
        )

    def handle(self, *args, **options):
        email = options['email'].strip().lower()
        password = options['password']
        reset_password = options['reset_password']

        manager_group, _ = Group.objects.get_or_create(name=MANAGER_GROUP)
        Group.objects.get_or_create(name=TECHNICIAN_GROUP)

        user, created = User.objects.get_or_create(
            email=email,
            defaults={
                'first_name': 'Alex',
                'last_name': 'Manager',
                'is_staff': True,
                'is_active': True,
            },
        )

        if created or reset_password:
            user.set_password(password)
            user.save(update_fields=['password'])
            self.stdout.write(
                self.style.SUCCESS(
                    f"{'Created' if created else 'Updated password for'} manager: {email}"
                )
            )
        else:
            self.stdout.write(f'Manager user already exists: {email} (password unchanged)')

        user.groups.add(manager_group)
        self.stdout.write(
            self.style.SUCCESS(
                f'Role groups ready: {MANAGER_GROUP}, {TECHNICIAN_GROUP}. '
                f'{email} is in {MANAGER_GROUP}.'
            )
        )

        self._ensure_technician_demo(reset_password)

    def _ensure_technician_demo(self, reset_password: bool = False):
        tech_group = Group.objects.get(name=TECHNICIAN_GROUP)
        demo_user, created = User.objects.get_or_create(
            email=DEFAULT_TECHNICIAN_EMAIL,
            defaults={
                'first_name': 'Jordan',
                'last_name': 'Technician',
                'is_active': True,
            },
        )
        if created or reset_password:
            demo_user.set_password(DEFAULT_TECHNICIAN_PASSWORD)
            demo_user.save(update_fields=['password'])
        demo_user.groups.set([tech_group])
        self.stdout.write(
            self.style.SUCCESS(
                f"{'Created' if created else 'Updated'} technician: {DEFAULT_TECHNICIAN_EMAIL}"
            )
        )
        self.stdout.write('')
        self.stdout.write(self.style.SUCCESS('─' * 50))
        self.stdout.write(self.style.SUCCESS('Demo accounts ready:'))
        self.stdout.write(
            f'  Manager     → {DEFAULT_MANAGER_EMAIL} / {DEFAULT_MANAGER_PASSWORD}'
        )
        self.stdout.write(
            f'  Technician  → {DEFAULT_TECHNICIAN_EMAIL} / {DEFAULT_TECHNICIAN_PASSWORD}'
        )
        self.stdout.write(self.style.SUCCESS('─' * 50))
