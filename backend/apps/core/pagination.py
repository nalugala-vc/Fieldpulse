from rest_framework.pagination import CursorPagination as BaseCursorPagination


class CursorPagination(BaseCursorPagination):
    """Default cursor pagination (stable on primary key). Views can override."""

    page_size = 20
    ordering = '-id'
    cursor_query_param = 'cursor'
    page_size_query_param = 'page_size'
    max_page_size = 100


class JobCursorPagination(CursorPagination):
    """Manager job list: newest scheduled work first, then id for stable cursors."""

    ordering = ('-scheduled_start', '-id')


class TechnicianCursorPagination(CursorPagination):
    """Technician directory: alphabetical by email."""

    ordering = ('email', 'id')
