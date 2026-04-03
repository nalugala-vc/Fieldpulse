class Endpoints {
  static const login = '/api/auth/login/';
  static const refresh = '/api/auth/token/refresh/';
  static const logout = '/api/auth/logout/';
  static const jobs = '/api/jobs/';
  static const technicians = '/api/users/technicians/';
  static const checklistSchemas = '/api/checklists/schemas/';

  static String jobDetail(int id) => '/api/jobs/$id/';
  static String jobAssign(int id) => '/api/jobs/$id/assign/';
}
