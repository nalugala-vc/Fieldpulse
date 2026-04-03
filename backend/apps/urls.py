from django.urls import path, include

urlpatterns = [
    path('auth/', include('apps.authentication.urls')),
    path(
        'invitations/',
        include(('apps.invitations.urls', 'invitations'), namespace='invitations'),
    ),
    path('jobs/', include('apps.jobs.urls')),
    path('checklists/', include('apps.checklists.urls')),
    path('notifications/', include('apps.notifications.urls')),
]
