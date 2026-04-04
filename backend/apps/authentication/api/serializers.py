from django.contrib.auth import get_user_model
from rest_framework import serializers
from rest_framework_simplejwt.serializers import TokenObtainPairSerializer


class PasswordChangeSerializer(serializers.Serializer):
    old_password = serializers.CharField(write_only=True)
    new_password = serializers.CharField(write_only=True, min_length=8)
    new_password_confirm = serializers.CharField(write_only=True)

    def validate(self, attrs):
        if attrs['new_password'] != attrs['new_password_confirm']:
            raise serializers.ValidationError(
                {'new_password_confirm': 'The two password fields do not match.'},
            )
        return attrs


class EmailTokenObtainPairSerializer(TokenObtainPairSerializer):
    """JWT pair for email + password; adds a small `user` object for the client."""

    def validate(self, attrs):
        User = get_user_model()
        field = User.USERNAME_FIELD
        raw = attrs.get(field)
        if isinstance(raw, str):
            attrs[field] = raw.strip().lower()
        data = super().validate(attrs)
        user = self.user
        data['user'] = {
            'id': user.pk,
            'email': user.email,
            'first_name': user.first_name,
            'last_name': user.last_name,
            'roles': list(
                user.groups.order_by('name').values_list('name', flat=True)
            ),
        }
        return data
