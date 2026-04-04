from django.urls import path

from apps.jobs import views

app_name = 'jobs'

urlpatterns = [
    path('', views.JobListCreateView.as_view(), name='job-list-create'),
    path('<int:pk>/schema/', views.JobChecklistSchemaView.as_view(), name='job-schema'),
    path('<int:pk>/checklist/', views.JobChecklistView.as_view(), name='job-checklist'),
    path('<int:pk>/assign/', views.JobAssignView.as_view(), name='job-assign'),
    path('<int:pk>/start/', views.JobStartView.as_view(), name='job-start'),
    path('<int:pk>/cancel/', views.JobCancelView.as_view(), name='job-cancel'),
    path('<int:pk>/', views.JobDetailView.as_view(), name='job-detail'),
]
