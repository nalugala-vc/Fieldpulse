import 'package:fieldpulse/core/chat/data/chat_repository.dart';
import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/navigation/fcm_navigation.dart';
import 'package:fieldpulse/core/notifications/controllers/notifications_controller.dart';
import 'package:fieldpulse/core/notifications/data/notifications_repository.dart';
import 'package:fieldpulse/core/session/session_store.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/profile/views/user_profile_page.dart';
import 'package:fieldpulse/features/technicians/chats/controllers/technician_chats_controller.dart';
import 'package:fieldpulse/features/technicians/chats/views/technician_chats_page.dart';
import 'package:fieldpulse/features/technicians/jobs/controllers/technician_jobs_controller.dart';
import 'package:fieldpulse/features/technicians/jobs/views/technician_jobs_page.dart';
import 'package:fieldpulse/features/technicians/widgets/technician_bottom_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class TechnicianMainNavigation extends StatefulWidget {
  const TechnicianMainNavigation({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<TechnicianMainNavigation> createState() =>
      _TechnicianMainNavigationState();
}

class _TechnicianMainNavigationState extends State<TechnicianMainNavigation>
    with WidgetsBindingObserver {
  late int _index;

  List<Widget> get _pages => const [
        TechnicianJobsPage(),
        TechnicianChatsPage(),
        UserProfilePage(),
      ];

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      try {
        Get.find<NotificationsController>().refreshUnreadCount();
      } catch (_) {}
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _consumePendingChatNavigation();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _index = widget.initialTab.clamp(0, 2);
    Get.put(
      TechnicianJobsController(
        jobsRepository: getIt<JobsRepository>(),
        sessionStore: getIt<SessionStore>(),
      ),
      permanent: false,
    );
    Get.put(
      TechnicianChatsController(
        chatRepository: getIt<ChatRepository>(),
        sessionStore: getIt<SessionStore>(),
      ),
      permanent: false,
    );
    Get.put(
      NotificationsController(getIt<NotificationsRepository>()),
      permanent: false,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _consumePendingChatNavigation();
    });
  }

  void _consumePendingChatNavigation() {
    final id = FcmNavigation.pendingConversationId;
    if (id == null) return;
    FcmNavigation.pendingConversationId = null;
    if (_index != 1) {
      setState(() => _index = 1);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        final ctrl = Get.find<TechnicianChatsController>();
        await ctrl.openConversationById(context, id);
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Get.delete<TechnicianJobsController>(force: true);
    Get.delete<TechnicianChatsController>(force: true);
    Get.delete<NotificationsController>(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (FcmNavigation.pendingConversationId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _consumePendingChatNavigation();
      });
    }
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: _pages,
      ),
      bottomNavigationBar: TechnicianBottomNavBar(
        selectedIndex: _index,
        onSelect: (i) => setState(() => _index = i),
      ),
    );
  }
}
