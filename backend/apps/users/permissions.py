from rest_framework.permissions import BasePermission


class IsManager(BasePermission):
    """Only authenticated users in the Manager group."""

    def has_permission(self, request, view):
        user = request.user
        return bool(
            user and user.is_authenticated and getattr(user, 'is_manager', False)
        )


class IsManagerOrAssignedTechnician(BasePermission):
    """Manager, or the technician assigned to this job (object-level)."""

    def has_object_permission(self, request, view, obj):
        user = request.user
        if not user.is_authenticated:
            return False
        if getattr(user, 'is_manager', False):
            return True
        return (
            getattr(user, 'is_technician', False)
            and obj.assigned_technician_id == user.id
        )


class CanAccessJobList(BasePermission):
    """
    Job list GET: managers see all (with filters); technicians only when
    `assigned_technician_id` or `technician` query param equals their user id.
    """

    def has_permission(self, request, view):
        user = request.user
        if not user.is_authenticated:
            return False
        if getattr(user, 'is_manager', False):
            return True
        if request.method != 'GET':
            return False
        if not getattr(user, 'is_technician', False):
            return False
        tech = request.query_params.get('technician') or request.query_params.get(
            'assigned_technician_id'
        )
        if tech is None:
            return False
        try:
            return int(tech) == user.id
        except (TypeError, ValueError):
            return False


class IsAssignedTechnicianForJob(BasePermission):
    """The technician assigned to this job (object-level)."""

    def has_object_permission(self, request, view, obj):
        user = request.user
        return (
            user.is_authenticated
            and getattr(user, 'is_technician', False)
            and obj.assigned_technician_id == user.id
        )
