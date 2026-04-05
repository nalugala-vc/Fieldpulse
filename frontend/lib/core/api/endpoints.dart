class Endpoints {
  static const login = '/api/auth/login/';
  static const refresh = '/api/auth/token/refresh/';
  static const logout = '/api/auth/logout/';
  static const passwordChange = '/api/auth/password/change/';
  static const currentUser = '/api/users/me/';
  static const jobs = '/api/jobs/';
  static const technicians = '/api/users/technicians/';
  static const techniciansOverview = '/api/users/technicians/overview/';
  static const invitations = '/api/invitations/';

  static String technicianDetail(int id) => '/api/users/technicians/$id/';

  static String technicianSuspend(int id) =>
      '/api/users/technicians/$id/suspend/';

  static String technicianActivate(int id) =>
      '/api/users/technicians/$id/activate/';
  static const checklistSchemas = '/api/checklists/schemas/';

  static String checklistSchemaDetail(int id) => '/api/checklists/schemas/$id/';

  static String jobDetail(int id) => '/api/jobs/$id/';
  static String jobAssign(int id) => '/api/jobs/$id/assign/';

  static String jobStart(int id) => '/api/jobs/$id/start/';

  static String jobCancel(int id) => '/api/jobs/$id/cancel/';
  static String jobSchema(int jobId) => '/api/jobs/$jobId/schema/';
  static String jobChecklist(int jobId) => '/api/jobs/$jobId/checklist/';

  static const uploadsPhoto = '/api/uploads/photo/';
  static const uploadsSignature = '/api/uploads/signature/';

  // Notifications
  static const pushToken = '/api/notifications/push-token/';
  static const pushTokenDelete = '/api/notifications/push-token/delete/';
  static const notifications = '/api/notifications/';
  static const notificationsUnreadCount = '/api/notifications/unread-count/';
  static const notificationsReadAll = '/api/notifications/read-all/';
  static String notificationRead(int id) => '/api/notifications/$id/read/';

  // Chat
  static const chatDirectory = '/api/chat/directory/';
  static const conversations = '/api/chat/conversations/';
  static String conversationMessages(int id) =>
      '/api/chat/conversations/$id/messages/';
}
