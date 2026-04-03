from django.contrib import admin

from apps.invitations.models import Invitation


@admin.register(Invitation)
class InvitationAdmin(admin.ModelAdmin):
    list_display = (
        'email',
        'invited_by',
        'created_at',
        'expires_at',
        'accepted_at',
    )
    list_filter = ('accepted_at',)
    search_fields = ('email', 'token')
    readonly_fields = ('token', 'created_at')
