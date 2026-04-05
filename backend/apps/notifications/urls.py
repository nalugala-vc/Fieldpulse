from django.urls import path

from . import views

urlpatterns = [
    path('push-token/', views.RegisterPushTokenView.as_view(), name='push-token-register'),
    path('push-token/delete/', views.DeletePushTokenView.as_view(), name='push-token-delete'),
    path('', views.NotificationListView.as_view(), name='notification-list'),
    path('<int:pk>/read/', views.MarkNotificationReadView.as_view(), name='notification-read'),
    path('read-all/', views.MarkAllNotificationsReadView.as_view(), name='notification-read-all'),
    path('unread-count/', views.UnreadCountView.as_view(), name='notification-unread-count'),
]
