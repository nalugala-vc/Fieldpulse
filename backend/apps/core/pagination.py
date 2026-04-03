from rest_framework.pagination import CursorPagination as BaseCursorPagination


class CursorPagination(BaseCursorPagination):
    page_size = 20
    ordering = '-scheduled_start'
    cursor_query_param = 'cursor'
    page_size_query_param = 'page_size'
    max_page_size = 100
