from django.contrib.auth import get_user_model
from rest_framework_simplejwt.serializers import TokenObtainPairSerializer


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
