import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/managers/jobs/data/manager_catalog_repository.dart';
import 'package:fieldpulse/features/managers/jobs/models/checklist_schema_model.dart';
import 'package:fieldpulse/features/managers/schemas/widgets/create_schema_sheet.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:heroicons/heroicons.dart';

class ManagerSchemasPage extends StatefulWidget {
  const ManagerSchemasPage({super.key});

  @override
  State<ManagerSchemasPage> createState() => _ManagerSchemasPageState();
}

class _ManagerSchemasPageState extends State<ManagerSchemasPage> {
  List<ChecklistSchemaModel> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await getIt<ManagerCatalogRepository>().listChecklistSchemas();
    if (!mounted) return;
    res.fold(
      (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
      (list) => setState(() {
        _loading = false;
        _items = list;
      }),
    );
  }

  Future<void> _openCreate() async {
    final ok = await CreateSchemaSheet.show(
      context,
      catalogRepository: getIt<ManagerCatalogRepository>(),
    );
    if (ok == true && mounted) {
      AppToast.success(context, 'Schema created');
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPallete.scaffoldBg,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loading ? null : _openCreate,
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
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppPallete.cypress),
              )
            : _error != null
                ? Center(
                    child: Text(
                      _error!,
                      style: GoogleFonts.plusJakartaSans(color: AppPallete.error),
                    ),
                  )
                : RefreshIndicator(
                    color: AppPallete.cypress,
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                      itemCount: _items.length,
                      separatorBuilder: (_, __) => spaceH10,
                      itemBuilder: (context, i) {
                        final s = _items[i];
                        return Card(
                          elevation: 0,
                          color: AppPallete.cloudwhite,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: const BorderSide(
                              color: AppPallete.fieldpulseGrey,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.label,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w700,
                                    color: AppPallete.cypress,
                                  ),
                                ),
                                spaceH8,
                                Text(
                                  '${s.fields.length} field(s)',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    color: AppPallete.greyColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
      ),
    );
  }
}
