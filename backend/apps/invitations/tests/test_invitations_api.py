from django.contrib.auth.models import Group
from django.urls import reverse
from rest_framework import status
from rest_framework.test import APITestCase
from rest_framework_simplejwt.tokens import RefreshToken

from apps.invitations.models import Invitation
from apps.users.models import User
from apps.users.roles import MANAGER_GROUP, TECHNICIAN_GROUP


class InvitationAPITests(APITestCase):
    def setUp(self):
        Group.objects.get_or_create(name=MANAGER_GROUP)
        Group.objects.get_or_create(name=TECHNICIAN_GROUP)

        self.manager = User.objects.create_user(
            email='mgr@example.com',
            password='pass12345',
        )
        self.manager.groups.add(Group.objects.get(name=MANAGER_GROUP))

        self.tech = User.objects.create_user(
            email='existing@example.com',
            password='pass12345',
        )

        self.list_url = reverse('invitations:list_create')
        self.verify_url = reverse('invitations:verify')
        self.accept_url = reverse('invitations:accept')

    def _auth(self, user):
        token = RefreshToken.for_user(user)
        self.client.credentials(
            HTTP_AUTHORIZATION=f'Bearer {token.access_token}',
        )

    def test_manager_can_create_invitation(self):
        self._auth(self.manager)
        response = self.client.post(
            self.list_url,
            {
                'email': 'newtech@example.com',
                'first_name': 'Taylor',
                'last_name': 'Field',
            },
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertIn('token', response.data)
        self.assertEqual(response.data['email'], 'newtech@example.com')
        self.assertTrue(
            Invitation.objects.filter(email='newtech@example.com').exists()
        )

    def test_non_manager_cannot_create(self):
        self._auth(self.tech)
        response = self.client.post(
            self.list_url,
            {'email': 'x@example.com'},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_403_FORBIDDEN)

    def test_create_rejects_existing_user_email(self):
        self._auth(self.manager)
        response = self.client.post(
            self.list_url,
            {'email': 'existing@example.com'},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)

    def test_verify_and_accept(self):
        self._auth(self.manager)
        create = self.client.post(
            self.list_url,
            {
                'email': 'acceptme@example.com',
                'first_name': 'Alex',
                'last_name': 'Roofer',
            },
            format='json',
        )
        token = str(create.data['token'])
        self.client.credentials()

        v = self.client.get(f'{self.verify_url}?token={token}')
        self.assertEqual(v.status_code, status.HTTP_200_OK)
        self.assertTrue(v.data['valid'])
        self.assertEqual(v.data['email'], 'acceptme@example.com')

        acc = self.client.post(
            self.accept_url,
            {
                'token': token,
                'password': 'Secret123!',
                'password_confirm': 'Secret123!',
            },
            format='json',
        )
        self.assertEqual(acc.status_code, status.HTTP_201_CREATED)
        user = User.objects.get(email='acceptme@example.com')
        self.assertTrue(user.is_technician)
        self.assertFalse(user.is_manager)

        v2 = self.client.get(f'{self.verify_url}?token={token}')
        self.assertEqual(v2.status_code, status.HTTP_404_NOT_FOUND)
