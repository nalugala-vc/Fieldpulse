import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/features/managers/jobs/controllers/manager_jobs_controller.dart';
import 'package:fieldpulse/features/managers/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/features/managers/schemas/controllers/manager_schemas_controller.dart';
import 'package:fieldpulse/features/managers/schemas/data/checklist_schemas_repository.dart';
import 'package:fieldpulse/features/managers/jobs/views/manager_jobs_page.dart';
import 'package:fieldpulse/features/managers/profile/views/manager_profile_page.dart';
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

class _ManagerMainNavigationState extends State<ManagerMainNavigation> {
  late int _index;
  ChecklistSchemasRepository? _schemasRepoCache;

  /// Lazy cache: hot reload can reuse [State] without re-running [initState].
  ChecklistSchemasRepository get _schemasRepo {
    _schemasRepoCache ??= getIt<ChecklistSchemasRepository>();
    return _schemasRepoCache!;
  }

  List<Widget> get _pages => [
        const ManagerJobsPage(),
        const ManagerTeamPage(),
        ManagerSchemasPage(schemasRepository: _schemasRepo),
        const ManagerProfilePage(),
      ];

  @override
  void initState() {
    super.initState();
    _index = widget.initialTab.clamp(0, 3);
    final schemasRepo = _schemasRepo;
    Get.put(
      ManagerJobsController(
        jobsRepository: getIt<JobsRepository>(),
      ),
      permanent: false,
    );
    Get.put(
      ManagerSchemasController(
        repository: schemasRepo,
      ),
      permanent: false,
    );
  }

  @override
  void dispose() {
    Get.delete<ManagerJobsController>(force: true);
    Get.delete<ManagerSchemasController>(force: true);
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
