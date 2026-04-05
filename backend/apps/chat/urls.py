from django.urls import path

from . import views

urlpatterns = [
    path('directory/', views.ChatDirectoryView.as_view(), name='chat-directory'),
    path('conversations/', views.ConversationListCreateView.as_view(), name='conversation-list'),
    path('conversations/<int:conversation_id>/messages/', views.MessageListCreateView.as_view(), name='message-list'),
]
