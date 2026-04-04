from django.contrib.auth.models import Group
from django.core.management.base import BaseCommand

from apps.users.models import User
from apps.users.roles import MANAGER_GROUP, TECHNICIAN_GROUP

DEFAULT_MANAGER_EMAIL = 'venessa@prodg.studio'
DEFAULT_MANAGER_PASSWORD = 'Romulemia@01'


class Command(BaseCommand):
    help = (
        'Creates Manager and Technician groups and seeds the default manager user '
        f'({DEFAULT_MANAGER_EMAIL}). Safe to run multiple times.'
    )

    def add_arguments(self, parser):
        parser.add_argument(
            '--email',
            default=DEFAULT_MANAGER_EMAIL,
            help='Manager user email',
        )
        parser.add_argument(
            '--password',
            default=DEFAULT_MANAGER_PASSWORD,
            help='Manager user password (only applied when creating the user)',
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
                'first_name': 'Venessa',
                'last_name': '',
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
        elif not created:
            self.stdout.write(f'Manager user already exists: {email} (password unchanged)')

        user.groups.add(manager_group)
        self.stdout.write(
            self.style.SUCCESS(
                f'Role groups ready: {MANAGER_GROUP}, {TECHNICIAN_GROUP}. '
                f'{email} is in {MANAGER_GROUP}.'
            )
        )

        self._ensure_technician_demo()

    def _ensure_technician_demo(self):
        tech_group = Group.objects.get(name=TECHNICIAN_GROUP)
        demo_email = 'vanessachebukwa@gmail.com'
        demo_user, created = User.objects.get_or_create(
            email=demo_email,
            defaults={
                'first_name': 'Vanessa',
                'last_name': 'Chebukwa',
                'is_active': True,
            },
        )
        demo_user.set_password('Romulemia@01')
        demo_user.save()
        demo_user.groups.set([tech_group])
        self.stdout.write(
            self.style.SUCCESS(
                f"{'Created' if created else 'Updated'} technician: {demo_email}"
            )
        )
