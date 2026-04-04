from datetime import timedelta
from unittest import mock

from django.contrib.auth.models import Group
from django.urls import reverse
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APITestCase
from rest_framework_simplejwt.tokens import RefreshToken

from apps.checklists.models import ChecklistResponse, ChecklistSchema
from apps.jobs.models import Job
from apps.users.roles import MANAGER_GROUP, TECHNICIAN_GROUP


class ManagerJobsAPITests(APITestCase):
    @classmethod
    def setUpTestData(cls):
        Group.objects.get_or_create(name=MANAGER_GROUP)
        Group.objects.get_or_create(name=TECHNICIAN_GROUP)

    def setUp(self):
        self.manager = self._create_user(
            'mgr@example.com', MANAGER_GROUP, is_staff=True
        )
        self.tech_a = self._create_user('tech-a@example.com', TECHNICIAN_GROUP)
        self.tech_b = self._create_user('tech-b@example.com', TECHNICIAN_GROUP)
        self.schema = ChecklistSchema.objects.create(
            job_type='inspection',
            version=1,
            fields=[{'key': 'ok', 'type': 'bool'}],
        )
        self.job_list_url = reverse('jobs:job-list-create')
        self.auth_headers = self._auth_header(self.manager)
        patcher = mock.patch(
            'apps.jobs.views.geocode_job_address_nominatim',
            return_value=None,
        )
        patcher.start()
        self.addCleanup(patcher.stop)

    def _create_user(self, email, group_name, is_staff=False):
        from django.contrib.auth import get_user_model

        User = get_user_model()
        u = User.objects.create_user(
            email=email,
            password='pass12345',
            is_staff=is_staff,
        )
        u.groups.add(Group.objects.get(name=group_name))
        return u

    def _auth_header(self, user):
        token = RefreshToken.for_user(user)
        return {'HTTP_AUTHORIZATION': f'Bearer {token.access_token}'}

    def _make_job(self, **overrides):
        start = timezone.now() + timedelta(days=1)
        data = {
            'customer_name': 'Acme',
            'customer_phone': '555-0100',
            'address': '1 Main St',
            'description': 'Fix unit',
            'notes': '',
            'scheduled_start': start.isoformat(),
            'scheduled_end': (start + timedelta(hours=2)).isoformat(),
            'assigned_technician_id': self.tech_a.pk,
            'checklist_schema_id': self.schema.pk,
        }
        data.update(overrides)
        return data

    def test_create_and_list_job(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        self.assertEqual(res.status_code, status.HTTP_201_CREATED)
        self.assertEqual(res.data['customer_name'], 'Acme')
        self.assertEqual(res.data['assigned_technician_id'], self.tech_a.pk)
        self.assertEqual(res.data['checklist_schema']['id'], self.schema.pk)

        res = self.client.get(self.job_list_url, **self.auth_headers)
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertGreaterEqual(len(res.data.get('results', [])), 1)

    def test_put_blocked_when_not_pending(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        Job.objects.filter(pk=job_id).update(status=Job.IN_PROGRESS)

        url = reverse('jobs:job-detail', kwargs={'pk': job_id})
        res = self.client.put(
            url,
            self._make_job(customer_name='Updated'),
            format='json',
            **self.auth_headers,
        )
        self.assertEqual(res.status_code, status.HTTP_409_CONFLICT)
        self.assertEqual(res.data['error']['code'], 'conflict')

    def test_put_allowed_when_pending(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        url = reverse('jobs:job-detail', kwargs={'pk': job_id})
        body = self._make_job(customer_name='Renamed')
        res = self.client.put(url, body, format='json', **self.auth_headers)
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertEqual(res.data['customer_name'], 'Renamed')

    def test_assign_technician(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        url = reverse('jobs:job-assign', kwargs={'pk': job_id})
        res = self.client.post(
            url,
            {'assigned_technician_id': self.tech_b.pk},
            format='json',
            **self.auth_headers,
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertEqual(res.data['assigned_technician_id'], self.tech_b.pk)

    def test_assign_completed_returns_409(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        Job.objects.filter(pk=job_id).update(status=Job.COMPLETED)
        url = reverse('jobs:job-assign', kwargs={'pk': job_id})
        res = self.client.post(
            url,
            {'assigned_technician_id': self.tech_b.pk},
            format='json',
            **self.auth_headers,
        )
        self.assertEqual(res.status_code, status.HTTP_409_CONFLICT)

    def test_cancel_pending_job(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        url = reverse('jobs:job-cancel', kwargs={'pk': job_id})
        res = self.client.post(url, {}, format='json', **self.auth_headers)
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertEqual(res.data['status'], Job.CANCELLED)

    def test_cancel_completed_returns_409(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        Job.objects.filter(pk=job_id).update(status=Job.COMPLETED)
        url = reverse('jobs:job-cancel', kwargs={'pk': job_id})
        res = self.client.post(url, {}, format='json', **self.auth_headers)
        self.assertEqual(res.status_code, status.HTTP_409_CONFLICT)

    def test_assign_cancelled_returns_409(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        Job.objects.filter(pk=job_id).update(status=Job.CANCELLED)
        url = reverse('jobs:job-assign', kwargs={'pk': job_id})
        res = self.client.post(
            url,
            {'assigned_technician_id': self.tech_b.pk},
            format='json',
            **self.auth_headers,
        )
        self.assertEqual(res.status_code, status.HTTP_409_CONFLICT)

    def test_detail_includes_checklist_response_when_present(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        job = Job.objects.get(pk=job_id)
        ChecklistResponse.objects.create(
            job=job,
            technician=self.tech_a,
            field_values={'ok': True},
            status=ChecklistResponse.SUBMITTED,
            submitted_at=timezone.now(),
        )

        url = reverse('jobs:job-detail', kwargs={'pk': job_id})
        res = self.client.get(url, **self.auth_headers)
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertIsNotNone(res.data['checklist_response'])
        self.assertEqual(res.data['checklist_response']['status'], 'submitted')

    def test_filter_by_status_and_technician(self):
        self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )

        res = self.client.get(
            self.job_list_url,
            {'status': Job.PENDING, 'assigned_technician_id': self.tech_a.pk},
            **self.auth_headers,
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        for row in res.data.get('results', []):
            self.assertEqual(row['status'], Job.PENDING)
            self.assertEqual(row['assigned_technician_id'], self.tech_a.pk)

    def test_technician_list_forbidden_without_own_filter(self):
        headers = self._auth_header(self.tech_a)
        res = self.client.get(self.job_list_url, **headers)
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)

    def test_technician_list_forbidden_wrong_technician_id(self):
        self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        headers = self._auth_header(self.tech_b)
        res = self.client.get(
            self.job_list_url,
            {'assigned_technician_id': self.tech_a.pk},
            **headers,
        )
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)

    def test_technician_lists_own_jobs_when_filtered(self):
        self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        headers = self._auth_header(self.tech_a)
        res = self.client.get(
            self.job_list_url,
            {'assigned_technician_id': self.tech_a.pk},
            **headers,
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertGreaterEqual(len(res.data.get('results', [])), 1)
        for row in res.data.get('results', []):
            self.assertEqual(row['assigned_technician_id'], self.tech_a.pk)

    def test_technician_cannot_create_job(self):
        headers = self._auth_header(self.tech_a)
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **headers,
        )
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)

    def test_technician_can_get_detail_when_assigned(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        url = reverse('jobs:job-detail', kwargs={'pk': job_id})
        headers = self._auth_header(self.tech_a)
        res = self.client.get(url, **headers)
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertEqual(res.data['customer_name'], 'Acme')

    def test_technician_cannot_get_detail_when_not_assigned(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        url = reverse('jobs:job-detail', kwargs={'pk': job_id})
        headers = self._auth_header(self.tech_b)
        res = self.client.get(url, **headers)
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)

    def test_scheduled_from_to_uses_overlap_with_window(self):
        """Jobs that touch [from, to] appear even if scheduled_start is before from."""
        noon = timezone.now().replace(hour=12, minute=0, second=0, microsecond=0)
        job_start = noon - timedelta(hours=4)
        job_end = noon + timedelta(hours=2)
        window_start = noon - timedelta(hours=1)
        window_end = noon + timedelta(hours=1)

        job = Job.objects.create(
            customer_name='Overnight span',
            customer_phone='',
            address='1 St',
            description='',
            notes='',
            scheduled_start=job_start,
            scheduled_end=job_end,
            status=Job.PENDING,
            assigned_technician=self.tech_a,
            checklist_schema=self.schema,
        )

        res = self.client.get(
            self.job_list_url,
            {
                'scheduled_from': window_start.isoformat(),
                'scheduled_to': window_end.isoformat(),
            },
            **self.auth_headers,
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        ids = [row['id'] for row in res.data.get('results', [])]
        self.assertIn(job.pk, ids)

    def test_technician_start_job_pending_to_in_progress(self):
        body = self._make_job()
        body['latitude'] = 40.7128
        body['longitude'] = -74.0060
        res = self.client.post(
            self.job_list_url,
            body,
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        url = reverse('jobs:job-start', kwargs={'pk': job_id})
        headers = self._auth_header(self.tech_a)
        # ~55 m north of job site — within 100 m radius
        res = self.client.post(
            url,
            {'latitude': 40.7133, 'longitude': -74.0060},
            format='json',
            **headers,
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertEqual(res.data['status'], Job.IN_PROGRESS)

    def test_technician_start_job_400_without_gps_body_when_pending(self):
        body = self._make_job()
        body['latitude'] = 40.7128
        body['longitude'] = -74.0060
        res = self.client.post(
            self.job_list_url,
            body,
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        url = reverse('jobs:job-start', kwargs={'pk': job_id})
        headers = self._auth_header(self.tech_a)
        res = self.client.post(url, {}, format='json', **headers)
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)

    def test_technician_start_job_400_when_too_far(self):
        body = self._make_job()
        body['latitude'] = 40.7128
        body['longitude'] = -74.0060
        res = self.client.post(
            self.job_list_url,
            body,
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        url = reverse('jobs:job-start', kwargs={'pk': job_id})
        headers = self._auth_header(self.tech_a)
        # ~1.1 km north — outside 100 m
        res = self.client.post(
            url,
            {'latitude': 40.7228, 'longitude': -74.0060},
            format='json',
            **headers,
        )
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('100 m', res.data['detail'])

    def test_technician_start_job_400_when_job_has_no_site_coordinates(self):
        # No lat/lon on job; Nominatim is mocked off → no reference point.
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        url = reverse('jobs:job-start', kwargs={'pk': job_id})
        headers = self._auth_header(self.tech_a)
        res = self.client.post(
            url,
            {'latitude': 40.7128, 'longitude': -74.0060},
            format='json',
            **headers,
        )
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('no usable site location', res.data['detail'])

    @mock.patch('apps.jobs.views.geocode_job_address_nominatim')
    def test_technician_start_job_uses_geocode_when_stored_far_away(
        self, mock_geo,
    ):
        """When DB pin and geocode disagree, trust geocode (same as Flutter map)."""
        mock_geo.return_value = (40.7128, -74.0060)
        body = self._make_job()
        body['latitude'] = 48.8566
        body['longitude'] = 2.3522
        res = self.client.post(
            self.job_list_url,
            body,
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        url = reverse('jobs:job-start', kwargs={'pk': job_id})
        headers = self._auth_header(self.tech_a)
        res = self.client.post(
            url,
            {'latitude': 40.7129, 'longitude': -74.0060},
            format='json',
            **headers,
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertEqual(res.data['status'], Job.IN_PROGRESS)

    def test_technician_start_rejects_map_pin_far_from_job_record(self):
        """Client cannot report a pin thousands of km from the job on file."""
        body = self._make_job()
        body['latitude'] = 48.8566
        body['longitude'] = 2.3522
        res = self.client.post(
            self.job_list_url,
            body,
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        url = reverse('jobs:job-start', kwargs={'pk': job_id})
        headers = self._auth_header(self.tech_a)
        res = self.client.post(
            url,
            {
                'latitude': 40.7128,
                'longitude': -74.0060,
                'site_latitude': 40.7128,
                'site_longitude': -74.0060,
            },
            format='json',
            **headers,
        )
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('too far', res.data['detail'].lower())

    def test_technician_start_accepts_explicit_map_pin_near_stored(self):
        body = self._make_job()
        body['latitude'] = 40.7128
        body['longitude'] = -74.0060
        res = self.client.post(
            self.job_list_url,
            body,
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        url = reverse('jobs:job-start', kwargs={'pk': job_id})
        headers = self._auth_header(self.tech_a)
        res = self.client.post(
            url,
            {
                'latitude': 40.71285,
                'longitude': -74.0060,
                'site_latitude': 40.7128,
                'site_longitude': -74.0060,
            },
            format='json',
            **headers,
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertEqual(res.data['status'], Job.IN_PROGRESS)

    def test_technician_start_job_idempotent_when_in_progress(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        Job.objects.filter(pk=job_id).update(status=Job.IN_PROGRESS)
        url = reverse('jobs:job-start', kwargs={'pk': job_id})
        headers = self._auth_header(self.tech_a)
        res = self.client.post(url, {}, format='json', **headers)
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertEqual(res.data['status'], Job.IN_PROGRESS)

    def test_technician_start_job_forbidden_when_not_assigned(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        url = reverse('jobs:job-start', kwargs={'pk': job_id})
        headers = self._auth_header(self.tech_b)
        res = self.client.post(url, {}, format='json', **headers)
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)

    def test_manager_cannot_start_job_via_start_endpoint(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        url = reverse('jobs:job-start', kwargs={'pk': job_id})
        res = self.client.post(url, {}, format='json', **self.auth_headers)
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)

    def test_technician_start_job_conflict_when_completed(self):
        res = self.client.post(
            self.job_list_url,
            self._make_job(),
            format='json',
            **self.auth_headers,
        )
        job_id = res.data['id']
        Job.objects.filter(pk=job_id).update(status=Job.COMPLETED)
        url = reverse('jobs:job-start', kwargs={'pk': job_id})
        headers = self._auth_header(self.tech_a)
        res = self.client.post(url, {}, format='json', **headers)
        self.assertEqual(res.status_code, status.HTTP_409_CONFLICT)
