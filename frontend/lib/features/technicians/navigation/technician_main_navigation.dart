import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/session/session_store.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/profile/views/user_profile_page.dart';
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

class _TechnicianMainNavigationState extends State<TechnicianMainNavigation> {
  late int _index;

  List<Widget> get _pages => const [
        TechnicianJobsPage(),
        TechnicianChatsPage(),
        UserProfilePage(),
      ];

  @override
  void initState() {
    super.initState();
    _index = widget.initialTab.clamp(0, 2);
    Get.put(
      TechnicianJobsController(
        jobsRepository: getIt<JobsRepository>(),
        sessionStore: getIt<SessionStore>(),
      ),
      permanent: false,
    );
  }

  @override
  void dispose() {
    Get.delete<TechnicianJobsController>(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
