import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/features/managers/jobs/data/manager_catalog_repository.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_model.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ManagerTeamPage extends StatefulWidget {
  const ManagerTeamPage({super.key});

  @override
  State<ManagerTeamPage> createState() => _ManagerTeamPageState();
}

class _ManagerTeamPageState extends State<ManagerTeamPage> {
  List<TechnicianModel> _items = [];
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
    final res = await getIt<ManagerCatalogRepository>().listTechnicians();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPallete.scaffoldBg,
      appBar: AppBar(
        title: Text(
          'Team',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading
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
                    padding: const EdgeInsets.all(16),
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => spaceH10,
                    itemBuilder: (context, i) {
                      final t = _items[i];
                      return Card(
                        elevation: 0,
                        color: AppPallete.cloudwhite,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(
                            color: AppPallete.fieldpulseGrey,
                          ),
                        ),
                        child: ListTile(
                          title: Text(
                            t.displayName,
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w600,
                              color: AppPallete.cypress,
                            ),
                          ),
                          subtitle: Text(
                            t.email,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              color: AppPallete.greyColor,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
