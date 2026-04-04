from django.urls import path, include

urlpatterns = [
    path('auth/', include('apps.authentication.urls')),
    path(
        'invitations/',
        include(('apps.invitations.urls', 'invitations'), namespace='invitations'),
    ),
    path('users/', include(('apps.users.urls', 'users'), namespace='users')),
    path('jobs/', include(('apps.jobs.urls', 'jobs'), namespace='jobs')),
    path(
        'checklists/',
        include(('apps.checklists.urls', 'checklists'), namespace='checklists'),
    ),
    path(
        'uploads/',
        include(('apps.checklists.upload_urls', 'uploads'), namespace='uploads'),
    ),
    path('notifications/', include('apps.notifications.urls')),
    path('chat/', include(('apps.chat.urls', 'chat'), namespace='chat')),
]
