from django.contrib.auth import get_user_model
from django.urls import reverse
from rest_framework import status
from rest_framework.test import APITestCase
from rest_framework_simplejwt.tokens import RefreshToken

User = get_user_model()


class LoginAPITests(APITestCase):
    def setUp(self):
        self.url = reverse('authentication:login')
        self.user = User.objects.create_user(
            email='tech@example.com',
            password='SecurePass123!',
        )

    def test_login_success_returns_tokens_and_user(self):
        response = self.client.post(
            self.url,
            {'email': 'tech@example.com', 'password': 'SecurePass123!'},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)

    def test_login_email_is_case_insensitive(self):
        response = self.client.post(
            self.url,
            {'email': '  Tech@EXAMPLE.com ', 'password': 'SecurePass123!'},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['user']['email'], 'tech@example.com')
        self.assertIn('access', response.data)
        self.assertIn('refresh', response.data)
        self.assertIn('user', response.data)
        self.assertEqual(response.data['user']['email'], 'tech@example.com')
        self.assertEqual(response.data['user']['id'], self.user.pk)
        self.assertEqual(response.data['user']['roles'], [])

    def test_login_invalid_password(self):
        response = self.client.post(
            self.url,
            {'email': 'tech@example.com', 'password': 'wrong'},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)
        self.assertEqual(response.data['error']['code'], 'unauthorized')

    def test_login_unknown_email(self):
        response = self.client.post(
            self.url,
            {'email': 'nobody@example.com', 'password': 'x'},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)

    def test_login_inactive_user(self):
        self.user.is_active = False
        self.user.save(update_fields=['is_active'])
        response = self.client.post(
            self.url,
            {'email': 'tech@example.com', 'password': 'SecurePass123!'},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)


class RefreshAPITests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            email='refresh@example.com',
            password='SecurePass123!',
        )
        self.refresh_url = reverse('authentication:token_refresh')
        self.login_url = reverse('authentication:login')

    def test_refresh_returns_new_access(self):
        login = self.client.post(
            self.login_url,
            {'email': 'refresh@example.com', 'password': 'SecurePass123!'},
            format='json',
        )
        refresh = login.data['refresh']
        response = self.client.post(
            self.refresh_url,
            {'refresh': refresh},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertIn('access', response.data)
        self.assertIn('refresh', response.data)

    def test_refresh_with_invalid_token(self):
        response = self.client.post(
            self.refresh_url,
            {'refresh': 'not-a-jwt'},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)


class LogoutAPITests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            email='logout@example.com',
            password='SecurePass123!',
        )
        self.logout_url = reverse('authentication:logout')
        self.refresh_url = reverse('authentication:token_refresh')
        self.login_url = reverse('authentication:login')

    def test_logout_blacklists_refresh_token(self):
        login = self.client.post(
            self.login_url,
            {'email': 'logout@example.com', 'password': 'SecurePass123!'},
            format='json',
        )
        refresh = login.data['refresh']
        out = self.client.post(
            self.logout_url,
            {'refresh': refresh},
            format='json',
        )
        self.assertEqual(out.status_code, status.HTTP_200_OK)

        retry = self.client.post(
            self.refresh_url,
            {'refresh': refresh},
            format='json',
        )
        self.assertEqual(retry.status_code, status.HTTP_401_UNAUTHORIZED)

    def test_logout_old_refresh_invalid_after_rotation(self):
        """With ROTATE_REFRESH_TOKENS, the first refresh replaces the chain; original refresh is invalid."""
        login = self.client.post(
            self.login_url,
            {'email': 'logout@example.com', 'password': 'SecurePass123!'},
            format='json',
        )
        original_refresh = login.data['refresh']
        first_refresh = self.client.post(
            self.refresh_url,
            {'refresh': original_refresh},
            format='json',
        )
        self.assertEqual(first_refresh.status_code, status.HTTP_200_OK)
        second = self.client.post(
            self.refresh_url,
            {'refresh': original_refresh},
            format='json',
        )
        self.assertEqual(second.status_code, status.HTTP_401_UNAUTHORIZED)


class PasswordChangeAPITests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            email='pwd@example.com',
            password='OldPass123',
        )
        token = RefreshToken.for_user(self.user)
        self.headers = {'HTTP_AUTHORIZATION': f'Bearer {token.access_token}'}
        self.url = reverse('authentication:password-change')

    def test_change_password_success(self):
        res = self.client.post(
            self.url,
            {
                'old_password': 'OldPass123',
                'new_password': 'NewPass456',
                'new_password_confirm': 'NewPass456',
            },
            format='json',
            **self.headers,
        )
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password('NewPass456'))

    def test_change_password_wrong_old(self):
        res = self.client.post(
            self.url,
            {
                'old_password': 'wrong',
                'new_password': 'NewPass456',
                'new_password_confirm': 'NewPass456',
            },
            format='json',
            **self.headers,
        )
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
