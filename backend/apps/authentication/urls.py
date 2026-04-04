from django.urls import path

from apps.authentication.api import views

app_name = 'authentication'

urlpatterns = [
    path('login/', views.LoginView.as_view(), name='login'),
    path('token/refresh/', views.RefreshView.as_view(), name='token_refresh'),
    path('logout/', views.LogoutView.as_view(), name='logout'),
    path(
        'password/change/',
        views.PasswordChangeView.as_view(),
        name='password-change',
    ),
]
