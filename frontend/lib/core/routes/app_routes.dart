/// Path segments used with [GoRouter] and deep links (`fieldpulse://auth/...`).
abstract final class AppRoutePaths {
  static const root = '/';
  static const signIn = '/auth/sign-in';
  static const managerHome = '/home/manager';
  static const managerNotifications = '/home/manager/notifications';
  static const technicianHome = '/home/technician';
  static const technicianNotifications = '/home/technician/notifications';

  static String technicianJobNavigate(int jobId) =>
      '$technicianHome/job-navigate/$jobId';

  static String technicianJob(int jobId) => '$technicianHome/job/$jobId';
}

abstract final class AppRouteNames {
  static const signIn = 'signIn';
  static const managerHome = 'managerHome';
  static const managerJobDetail = 'managerJobDetail';
  static const managerNotifications = 'managerNotifications';
  static const managerSchemaNew = 'managerSchemaNew';
  static const managerSchemaEdit = 'managerSchemaEdit';
  static const technicianHome = 'technicianHome';
  static const technicianJobDetail = 'technicianJobDetail';
  static const technicianJobNavigate = 'technicianJobNavigate';
  static const technicianNotifications = 'technicianNotifications';
}
