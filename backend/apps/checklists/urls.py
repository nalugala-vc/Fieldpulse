from django.urls import path

from apps.checklists import views

app_name = 'checklists'

urlpatterns = [
    path(
        'schemas/',
        views.ChecklistSchemaListView.as_view(),
        name='schema-list',
    ),
]
