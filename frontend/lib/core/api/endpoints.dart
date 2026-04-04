class Endpoints {
  static const login = '/api/auth/login/';
  static const refresh = '/api/auth/token/refresh/';
  static const logout = '/api/auth/logout/';
  static const jobs = '/api/jobs/';
  static const technicians = '/api/users/technicians/';
  static const techniciansOverview = '/api/users/technicians/overview/';
  static const checklistSchemas = '/api/checklists/schemas/';

  static String checklistSchemaDetail(int id) => '/api/checklists/schemas/$id/';

  static String jobDetail(int id) => '/api/jobs/$id/';
  static String jobAssign(int id) => '/api/jobs/$id/assign/';
  static String jobSchema(int jobId) => '/api/jobs/$jobId/schema/';
  static String jobChecklist(int jobId) => '/api/jobs/$jobId/checklist/';

  static const uploadsPhoto = '/api/uploads/photo/';
  static const uploadsSignature = '/api/uploads/signature/';
}
