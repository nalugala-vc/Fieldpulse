from django.urls import path

from apps.invitations import views

app_name = 'invitations'

urlpatterns = [
    path('', views.InvitationListCreateView.as_view(), name='list_create'),
    path('verify/', views.InvitationVerifyView.as_view(), name='verify'),
    path('accept/', views.InvitationAcceptView.as_view(), name='accept'),
]
