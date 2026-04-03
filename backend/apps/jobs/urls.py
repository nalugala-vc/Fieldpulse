from django.urls import path

from apps.jobs import views

app_name = 'jobs'

urlpatterns = [
    path('', views.JobListCreateView.as_view(), name='job-list-create'),
    path('<int:pk>/', views.JobDetailView.as_view(), name='job-detail'),
    path('<int:pk>/assign/', views.JobAssignView.as_view(), name='job-assign'),
]
