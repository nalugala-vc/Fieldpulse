from django.urls import path

from apps.users import views

app_name = 'users'

urlpatterns = [
    path(
        'technicians/overview/',
        views.TechnicianOverviewView.as_view(),
        name='technician-overview',
    ),
    path('technicians/', views.TechnicianListView.as_view(), name='technician-list'),
]
