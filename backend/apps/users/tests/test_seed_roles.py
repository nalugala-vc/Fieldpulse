from django.contrib.auth.models import Group
from django.core.management import call_command
from django.test import TestCase

from apps.users.models import User
from apps.users.roles import MANAGER_GROUP, TECHNICIAN_GROUP


class SeedRolesCommandTests(TestCase):
    def test_creates_groups_and_manager(self):
        call_command('seed_roles', verbosity=0)

        self.assertTrue(Group.objects.filter(name=MANAGER_GROUP).exists())
        self.assertTrue(Group.objects.filter(name=TECHNICIAN_GROUP).exists())

        user = User.objects.get(email='venessa@prodg.studio')
        self.assertTrue(user.is_manager)
        self.assertFalse(user.is_technician)
        self.assertTrue(user.check_password('Romulemia@01'))
        self.assertTrue(user.is_staff)

    def test_idempotent(self):
        call_command('seed_roles', verbosity=0)
        call_command('seed_roles', verbosity=0)
        self.assertEqual(User.objects.filter(email='venessa@prodg.studio').count(), 1)
