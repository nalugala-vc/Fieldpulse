import 'package:fieldpulse/core/routes/app_routes.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/managers/jobs/models/checklist_schema_model.dart';
import 'package:fieldpulse/features/managers/jobs/widgets/job_search_bar.dart';
import 'package:fieldpulse/features/managers/schemas/controllers/manager_schemas_controller.dart';
import 'package:fieldpulse/features/managers/schemas/data/checklist_schemas_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:heroicons/heroicons.dart';

class ManagerSchemasPage extends StatefulWidget {
  const ManagerSchemasPage({super.key, required this.schemasRepository});

  /// Resolved once by [ManagerMainNavigation] so hot reload does not call
  /// `getIt<ChecklistSchemasRepository>()` with a mismatched library type.
  final ChecklistSchemasRepository schemasRepository;

  @override
  State<ManagerSchemasPage> createState() => _ManagerSchemasPageState();
}

class _ManagerSchemasPageState extends State<ManagerSchemasPage> {
  static const String _schemaSlidableGroup = 'manager_schemas_list';
  Future<void> _openCreate() async {
    await context.pushNamed(AppRouteNames.managerSchemaNew);
    if (mounted && Get.isRegistered<ManagerSchemasController>()) {
      Get.find<ManagerSchemasController>().load();
    }
  }

  Future<void> _openEdit(ChecklistSchemaModel schema) async {
    await context.pushNamed(
      AppRouteNames.managerSchemaEdit,
      pathParameters: {'schemaId': '${schema.id}'},
      extra: schema,
    );
    if (mounted && Get.isRegistered<ManagerSchemasController>()) {
      Get.find<ManagerSchemasController>().load();
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    ManagerSchemasController controller,
    ChecklistSchemaModel schema,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Delete schema?',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
        ),
        content: Text(
          '“${schema.jobType}” (version ${schema.version}) will be removed. '
          'This cannot be undone. Schemas in use by jobs cannot be deleted.',
          style: GoogleFonts.plusJakartaSans(height: 1.35),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppPallete.error,
              foregroundColor: AppPallete.cloudwhite,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Delete',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    if (!Get.isRegistered<ManagerSchemasController>()) return;
    final r = await controller.deleteSchema(schema.id);
    if (!context.mounted) return;
    r.fold(
      (f) => AppToast.error(context, f.message),
      (_) => AppToast.success(context, 'Schema deleted'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<ManagerSchemasController>(
      // After hot reload GetX may have no registration while this subtree
      // mounts again; `init` is only used when unregistered (see GetBuilder).
      init: Get.isRegistered<ManagerSchemasController>()
          ? null
          : ManagerSchemasController(
              repository: widget.schemasRepository,
            ),
      builder: (controller) {
        return Scaffold(
          backgroundColor: AppPallete.scaffoldBg,
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'manager_schemas_fab',
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onPressed: controller.isLoading.value ? null : _openCreate,
            backgroundColor: AppPallete.softjade,
            foregroundColor: AppPallete.cypress,
            icon: HeroIcon(
              HeroIcons.plus,
              size: 22,
              color: AppPallete.cypress,
            ),
            label: Text(
              'New schema',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                color: AppPallete.cypress,
              ),
            ),
          ),
          appBar: AppBar(
            title: Text(
              'Checklist schemas',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
            ),
            actions: [
              IconButton(
                onPressed: controller.isLoading.value ? null : controller.load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            bottom: false,
            child: controller.isLoading.value
                ? const Center(
                    child: CircularProgressIndicator(color: AppPallete.cypress),
                  )
                : controller.listError != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            controller.listError!,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              color: AppPallete.error,
                            ),
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          JobSearchBar(
                            controller: controller.searchController,
                            onChanged: controller.onSearchChanged,
                            hintText: 'Search schema',
                          ),
                          Expanded(
                            child: RefreshIndicator(
                              color: AppPallete.cypress,
                              onRefresh: controller.load,
                              child: controller.schemas.isEmpty
                                  ? ListView(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      children: [
                                        SizedBox(
                                          height: MediaQuery.sizeOf(context)
                                                  .height *
                                              0.45,
                                          child: Center(
                                            child: Text(
                                              'No schemas yet. Tap “New schema”.',
                                              style: GoogleFonts.plusJakartaSans(
                                                color: AppPallete.greyColor,
                                                fontSize: 15,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : controller.visibleSchemas.isEmpty
                                      ? ListView(
                                          physics:
                                              const AlwaysScrollableScrollPhysics(),
                                          children: [
                                            SizedBox(
                                              height: MediaQuery.sizeOf(context)
                                                      .height *
                                                  0.35,
                                              child: Center(
                                                child: Text(
                                                  'No schemas match your search.',
                                                  style: GoogleFonts
                                                      .plusJakartaSans(
                                                    color: AppPallete.greyColor,
                                                    fontSize: 15,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        )
                                      : SlidableAutoCloseBehavior(
                                          child: ListView.separated(
                                            padding: const EdgeInsets.fromLTRB(
                                              16,
                                              8,
                                              16,
                                              100,
                                            ),
                                            itemCount: controller
                                                .visibleSchemas.length,
                                            separatorBuilder: (_, __) =>
                                                spaceH10,
                                            itemBuilder: (context, i) {
                                              final s =
                                                  controller.visibleSchemas[i];
                                              final card = Card(
                                                elevation: 0,
                                                color: AppPallete.cloudwhite,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                  side: const BorderSide(
                                                    color: AppPallete
                                                        .fieldpulseGrey,
                                                  ),
                                                ),
                                                child: InkWell(
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                  onTap: () => _openEdit(s),
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.all(16),
                                                    child: Row(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Expanded(
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              Text(
                                                                s.jobType,
                                                                style: GoogleFonts
                                                                    .plusJakartaSans(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  fontSize: 16,
                                                                  color: AppPallete
                                                                      .cypress,
                                                                ),
                                                              ),
                                                              spaceH4,
                                                              Text(
                                                                'Version ${s.version} · ${s.fields.length} field(s)',
                                                                style: GoogleFonts
                                                                    .plusJakartaSans(
                                                                  fontSize: 13,
                                                                  color: AppPallete
                                                                      .greyColor,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        IconButton(
                                                          tooltip: 'Edit schema',
                                                          icon: const Icon(
                                                            Icons
                                                                .edit_note_outlined,
                                                            color: AppPallete
                                                                .cypress,
                                                          ),
                                                          onPressed: () =>
                                                              _openEdit(s),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              );
                                              return Slidable(
                                                key: ValueKey(
                                                  'schema_slidable_${s.id}',
                                                ),
                                                groupTag: _schemaSlidableGroup,
                                                endActionPane: ActionPane(
                                                  motion: const DrawerMotion(),
                                                  extentRatio: 0.28,
                                                  children: [
                                                    SlidableAction(
                                                      onPressed: (_) =>
                                                          _confirmDelete(
                                                        context,
                                                        controller,
                                                        s,
                                                      ),
                                                      backgroundColor:
                                                          AppPallete.error,
                                                      foregroundColor: AppPallete
                                                          .cloudwhite,
                                                      icon: Icons.delete_outline,
                                                      label: 'Delete',
                                                      borderRadius:
                                                          const BorderRadius
                                                              .horizontal(
                                                        right:
                                                            Radius.circular(14),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                child: card,
                                              );
                                            },
                                          ),
                                        ),
                            ),
                          ),
                        ],
                      ),
          ),
        );
      },
    );
  }
}
