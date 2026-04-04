from django.urls import path

from apps.users import views

app_name = 'users'

urlpatterns = [
    path('me/', views.CurrentUserView.as_view(), name='current-user'),
    path(
        'technicians/overview/',
        views.TechnicianOverviewView.as_view(),
        name='technician-overview',
    ),
    path(
        'technicians/<int:pk>/',
        views.TechnicianDetailUpdateView.as_view(),
        name='technician-detail',
    ),
    path(
        'technicians/<int:pk>/suspend/',
        views.TechnicianSuspendView.as_view(),
        name='technician-suspend',
    ),
    path(
        'technicians/<int:pk>/activate/',
        views.TechnicianActivateView.as_view(),
        name='technician-activate',
    ),
    path('technicians/', views.TechnicianListView.as_view(), name='technician-list'),
]
