from django.urls import path

from apps.checklists import views

app_name = 'checklists'

urlpatterns = [
    path(
        'schemas/',
        views.ChecklistSchemaListCreateView.as_view(),
        name='schema-list-create',
    ),
    path(
        'schemas/<int:pk>/',
        views.ChecklistSchemaNewVersionView.as_view(),
        name='schema-new-version',
    ),
]
