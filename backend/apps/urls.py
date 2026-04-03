from django.urls import path, include

urlpatterns = [
    path('auth/', include('apps.users.urls')),
    path('jobs/', include('apps.jobs.urls')),
    path('checklists/', include('apps.checklists.urls')),
    path('notifications/', include('apps.notifications.urls')),
]
