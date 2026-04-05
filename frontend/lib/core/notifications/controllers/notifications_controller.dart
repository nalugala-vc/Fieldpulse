import 'package:fieldpulse/core/notifications/data/notifications_repository.dart';
import 'package:fieldpulse/core/notifications/models/notification_model.dart';
import 'package:get/get.dart';

class NotificationsController extends GetxController {
  NotificationsController(this._repo);

  final NotificationsRepository _repo;

  final notifications = <AppNotification>[].obs;
  final unreadCount = 0.obs;
  final isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    isLoading.value = true;
    try {
      final results = await _repo.listNotifications();
      notifications.value = results;
      unreadCount.value = results.where((n) => n.isUnread).length;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> markRead(int id) async {
    await _repo.markRead(id);
    final idx = notifications.indexWhere((n) => n.id == id);
    if (idx != -1 && notifications[idx].isUnread) {
      notifications[idx] = notifications[idx].copyWithRead();
      notifications.refresh();
      if (unreadCount.value > 0) unreadCount.value--;
    }
  }

  Future<void> markAllRead() async {
    await _repo.markAllRead();
    notifications.value =
        notifications.map((n) => n.isUnread ? n.copyWithRead() : n).toList();
    unreadCount.value = 0;
  }

  /// Refresh unread count only (cheap — called on foreground FCM message).
  Future<void> refreshUnreadCount() async {
    final count = await _repo.getUnreadCount();
    unreadCount.value = count;
  }
}
