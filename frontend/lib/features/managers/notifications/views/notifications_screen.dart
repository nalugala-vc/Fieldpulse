import 'package:fieldpulse/core/navigation/fcm_navigation.dart';
import 'package:fieldpulse/core/notifications/controllers/notifications_controller.dart';
import 'package:fieldpulse/core/notifications/models/notification_model.dart';
import 'package:fieldpulse/core/routes/app_routes.dart';
import 'package:fieldpulse/core/session/session_store.dart';
import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:heroicons/heroicons.dart';
import 'package:timeago/timeago.dart' as timeago;

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    // Reload every time the screen is opened so the list is always fresh.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        Get.find<NotificationsController>().load();
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<NotificationsController>();
    return Scaffold(
      backgroundColor: AppPallete.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppPallete.cloudwhite,
        elevation: 0,
        title: Text(
          'Notifications',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
        ),
        actions: [
          Obx(() {
            if (ctrl.unreadCount.value == 0) return const SizedBox.shrink();
            return TextButton(
              onPressed: ctrl.markAllRead,
              child: Text(
                'Mark all read',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: AppPallete.cypress,
                  fontWeight: FontWeight.w500,
                ),
              ),
            );
          }),
        ],
      ),
      body: Obx(() {
        if (ctrl.isLoading.value && ctrl.notifications.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (ctrl.notifications.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const HeroIcon(HeroIcons.bell, size: 48, color: AppPallete.fieldpulseGrey),
                const SizedBox(height: 16),
                Text(
                  'No notifications yet',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    color: AppPallete.greyColor,
                  ),
                ),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: ctrl.load,
          color: AppPallete.cypress,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: ctrl.notifications.length,
            separatorBuilder: (_, __) => Divider(
                  height: 1,
                  thickness: 1,
                  indent: 56,
                  endIndent: 16,
                  color: AppPallete.fieldpulseGrey.withValues(alpha: 0.38),
                ),
            itemBuilder: (context, i) {
              final notif = ctrl.notifications[i];
              return _NotificationTile(
                notification: notif,
                onTap: () => _onTap(context, notif, ctrl),
              );
            },
          ),
        );
      }),
    );
  }

  void _onTap(
      BuildContext context, AppNotification notif, NotificationsController ctrl) {
    ctrl.markRead(notif.id);
    final jobId = notif.jobId;
    final isManager = getIt<SessionStore>().currentUser?.isManager ?? false;

    switch (notif.type) {
      case 'job_assigned':
      case 'job_edited':
        if (jobId != null) {
          if (isManager) {
            context.pushNamed(
              AppRouteNames.managerJobDetail,
              pathParameters: {'jobId': jobId.toString()},
            );
          } else {
            context.push(AppRoutePaths.technicianJobNavigate(jobId));
          }
        }
        break;
      case 'job_started':
      case 'job_completed':
        if (jobId != null) {
          context.pushNamed(
            AppRouteNames.managerJobDetail,
            pathParameters: {'jobId': jobId.toString()},
          );
        }
        break;
      case 'new_message':
        final convId = notif.conversationId;
        if (convId != null) {
          FcmNavigation.pendingConversationId = convId;
          if (isManager) {
            context.go(
              AppRoutePaths.managerHome,
              extra: {'initialTab': 2},
            );
          } else {
            context.go(
              AppRoutePaths.technicianHome,
              extra: {'initialTab': 1},
            );
          }
        }
        break;
      default:
        break;
    }
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.notification,
    required this.onTap,
  });

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        color: notification.isUnread
            ? AppPallete.softjade.withValues(alpha: 0.12)
            : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _NotifIcon(type: notification.type),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          notification.title,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: notification.isUnread
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: AppPallete.black,
                          ),
                        ),
                      ),
                      if (notification.isUnread)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppPallete.cypress,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    notification.body,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      color: AppPallete.greyColor,
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    timeago.format(notification.createdAt),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      color: AppPallete.greyColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotifIcon extends StatelessWidget {
  const _NotifIcon({required this.type});

  final String type;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (type) {
      'job_assigned' => (HeroIcons.clipboardDocumentCheck, const Color(0xFF2563EB)),
      'job_started' => (HeroIcons.playCircle, const Color(0xFF16A34A)),
      'job_completed' => (HeroIcons.checkCircle, AppPallete.cypress),
      'job_edited' => (HeroIcons.pencilSquare, const Color(0xFFD97706)),
      'new_message' => (HeroIcons.chatBubbleLeftRight, const Color(0xFF7C3AED)),
      _ => (HeroIcons.bell, AppPallete.greyColor),
    };
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: HeroIcon(icon, size: 18, color: color),
      ),
    );
  }
}
