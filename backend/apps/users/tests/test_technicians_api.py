from django.contrib.auth.models import Group
from django.urls import reverse
from rest_framework import status
from rest_framework.test import APITestCase
from rest_framework_simplejwt.tokens import RefreshToken

from apps.jobs.models import Job
from apps.checklists.models import ChecklistSchema
from apps.users.roles import MANAGER_GROUP, TECHNICIAN_GROUP


class TechniciansListAPITests(APITestCase):
    @classmethod
    def setUpTestData(cls):
        Group.objects.get_or_create(name=MANAGER_GROUP)
        Group.objects.get_or_create(name=TECHNICIAN_GROUP)

    def setUp(self):
        from django.contrib.auth import get_user_model

        User = get_user_model()
        self.manager = User.objects.create_user(
            email='mgr@example.com',
            password='pass12345',
            is_staff=True,
        )
        self.manager.groups.add(Group.objects.get(name=MANAGER_GROUP))
        self.tech = User.objects.create_user(
            email='tech@example.com',
            password='pass12345',
        )
        self.tech.groups.add(Group.objects.get(name=TECHNICIAN_GROUP))

        self.url = reverse('users:technician-list')
        token = RefreshToken.for_user(self.manager)
        self.manager_headers = {
            'HTTP_AUTHORIZATION': f'Bearer {token.access_token}',
        }
        token_t = RefreshToken.for_user(self.tech)
        self.tech_headers = {'HTTP_AUTHORIZATION': f'Bearer {token_t.access_token}'}

    def test_manager_lists_technicians(self):
        res = self.client.get(self.url, **self.manager_headers)
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        emails = {row['email'] for row in res.data.get('results', [])}
        self.assertIn('tech@example.com', emails)

    def test_technician_forbidden(self):
        res = self.client.get(self.url, **self.tech_headers)
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)

    def test_manager_technician_overview_counts(self):
        from datetime import timedelta

        from django.utils import timezone

        schema = ChecklistSchema.objects.create(job_type='svc', version=1, fields=[])
        start = timezone.now()
        Job.objects.create(
            customer_name='A',
            address='1 St',
            description='d',
            scheduled_start=start,
            scheduled_end=start + timedelta(hours=1),
            status=Job.PENDING,
            assigned_technician=self.tech,
            checklist_schema=schema,
        )
        Job.objects.create(
            customer_name='B',
            address='2 St',
            description='d',
            scheduled_start=start + timedelta(days=1),
            scheduled_end=start + timedelta(days=1, hours=1),
            status=Job.COMPLETED,
            assigned_technician=self.tech,
            checklist_schema=schema,
        )
        url = reverse('users:technician-overview')
        res = self.client.get(url, **self.manager_headers)
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        row = next(r for r in res.data if r['email'] == 'tech@example.com')
        self.assertEqual(row['pending_job_count'], 1)
        self.assertEqual(row['completed_job_count'], 1)
        self.assertEqual(row['in_progress_job_count'], 0)
