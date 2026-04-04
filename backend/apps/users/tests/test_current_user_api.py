from django.contrib.auth.models import Group
from django.urls import reverse
from rest_framework import status
from rest_framework.test import APITestCase
from rest_framework_simplejwt.tokens import RefreshToken

from apps.users.roles import MANAGER_GROUP


class CurrentUserAPITests(APITestCase):
    @classmethod
    def setUpTestData(cls):
        Group.objects.get_or_create(name=MANAGER_GROUP)

    def setUp(self):
        from django.contrib.auth import get_user_model

        User = get_user_model()
        self.user = User.objects.create_user(
            email='self@example.com',
            password='oldpass12',
            first_name='Sam',
            last_name='User',
        )
        self.user.groups.add(Group.objects.get(name=MANAGER_GROUP))
        token = RefreshToken.for_user(self.user)
        self.headers = {'HTTP_AUTHORIZATION': f'Bearer {token.access_token}'}

    def test_get_me(self):
        url = reverse('users:current-user')
        res = self.client.get(url, **self.headers)
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertEqual(res.data['email'], 'self@example.com')
        self.assertIn('Manager', res.data['roles'])

    def test_patch_me_name_and_email(self):
        url = reverse('users:current-user')
        res = self.client.patch(
            url,
            {
                'first_name': 'Samuel',
                'last_name': 'Updated',
                'email': 'newself@example.com',
            },
            format='json',
            **self.headers,
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertEqual(res.data['email'], 'newself@example.com')
        self.user.refresh_from_db()
        self.assertEqual(self.user.first_name, 'Samuel')

    def test_patch_me_rejects_duplicate_email(self):
        from django.contrib.auth import get_user_model

        User = get_user_model()
        User.objects.create_user(email='taken@example.com', password='x')
        url = reverse('users:current-user')
        res = self.client.patch(
            url,
            {'email': 'taken@example.com'},
            format='json',
            **self.headers,
        )
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
