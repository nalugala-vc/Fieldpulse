from django.urls import path

from . import views

urlpatterns = [
    path('push-token/', views.RegisterPushTokenView.as_view(), name='push-token-register'),
    path('push-token/delete/', views.DeletePushTokenView.as_view(), name='push-token-delete'),
]
