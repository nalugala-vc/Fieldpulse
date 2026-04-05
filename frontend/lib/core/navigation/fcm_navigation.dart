/// Pending targets from FCM / local notification taps (consumed by main shells).
abstract final class FcmNavigation {
  FcmNavigation._();

  static int? pendingConversationId;
  static int? pendingJobId;
  static String? pendingJobRole; // 'manager' | 'technician'
}
