from django.urls import path

from apps.checklists import upload_views

app_name = 'uploads'

urlpatterns = [
    path('photo/', upload_views.PhotoUploadView.as_view(), name='upload-photo'),
    path('signature/', upload_views.SignatureUploadView.as_view(), name='upload-signature'),
]
