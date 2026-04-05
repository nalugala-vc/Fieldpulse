import 'package:fieldpulse/core/chat/data/chat_repository.dart';
import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/notifications/controllers/notifications_controller.dart';
import 'package:fieldpulse/core/notifications/data/notifications_repository.dart';
import 'package:fieldpulse/core/profile/views/user_profile_page.dart';
import 'package:fieldpulse/core/session/session_store.dart';
import 'package:fieldpulse/features/managers/chats/controllers/manager_chats_controller.dart';
import 'package:fieldpulse/features/managers/chats/views/manager_chats_page.dart';
import 'package:fieldpulse/features/managers/jobs/controllers/manager_jobs_controller.dart';
import 'package:fieldpulse/features/managers/jobs/views/manager_jobs_page.dart';
import 'package:fieldpulse/features/managers/schemas/controllers/manager_schemas_controller.dart';
import 'package:fieldpulse/features/managers/schemas/data/checklist_schemas_repository.dart';
import 'package:fieldpulse/features/managers/schemas/views/manager_schemas_page.dart';
import 'package:fieldpulse/features/managers/team/views/manager_team_page.dart';
import 'package:fieldpulse/features/managers/widgets/manager_bottom_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ManagerMainNavigation extends StatefulWidget {
  const ManagerMainNavigation({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<ManagerMainNavigation> createState() => _ManagerMainNavigationState();
}

class _ManagerMainNavigationState extends State<ManagerMainNavigation>
    with WidgetsBindingObserver {
  late int _index;
  ChecklistSchemasRepository? _schemasRepoCache;

  ChecklistSchemasRepository get _schemasRepo {
    _schemasRepoCache ??= getIt<ChecklistSchemasRepository>();
    return _schemasRepoCache!;
  }

  List<Widget> get _pages => [
        const ManagerJobsPage(),
        const ManagerTeamPage(),
        const ManagerChatsPage(),
        ManagerSchemasPage(schemasRepository: _schemasRepo),
        const UserProfilePage(),
      ];

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      try {
        Get.find<NotificationsController>().refreshUnreadCount();
      } catch (_) {}
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _index = widget.initialTab.clamp(0, 4);
    final schemasRepo = _schemasRepo;
    Get.put(
      ManagerJobsController(jobsRepository: getIt<JobsRepository>()),
      permanent: false,
    );
    Get.put(
      ManagerChatsController(
        chatRepository: getIt<ChatRepository>(),
        sessionStore: getIt<SessionStore>(),
      ),
      permanent: false,
    );
    Get.put(
      ManagerSchemasController(repository: schemasRepo),
      permanent: false,
    );
    Get.put(
      NotificationsController(getIt<NotificationsRepository>()),
      permanent: false,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Get.delete<ManagerJobsController>(force: true);
    Get.delete<ManagerChatsController>(force: true);
    Get.delete<ManagerSchemasController>(force: true);
    Get.delete<NotificationsController>(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: _pages,
      ),
      bottomNavigationBar: ManagerBottomNavBar(
        selectedIndex: _index,
        onSelect: (i) => setState(() => _index = i),
      ),
    );
  }
}
