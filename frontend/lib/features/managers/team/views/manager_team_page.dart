import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/features/managers/jobs/data/manager_catalog_repository.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_model.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_overview_model.dart';
import 'package:flutter/material.dart';
import 'package:fpdart/fpdart.dart' show Left, Right;
import 'package:google_fonts/google_fonts.dart';

/// Normalizes API rows so Team works even if [Either] carries a plain technician list.
List<TechnicianOverviewModel> coerceTechnicianOverviewList(Object? raw) {
  if (raw == null) return const [];
  if (raw is List<TechnicianOverviewModel>) {
    return List<TechnicianOverviewModel>.from(raw);
  }
  if (raw is List<TechnicianModel>) {
    return raw.map(TechnicianOverviewModel.fromTechnician).toList();
  }
  if (raw is List) {
    return raw.map<TechnicianOverviewModel>((e) {
      if (e is TechnicianOverviewModel) return e;
      if (e is TechnicianModel) return TechnicianOverviewModel.fromTechnician(e);
      if (e is Map<String, dynamic>) {
        return TechnicianOverviewModel.fromJson(e);
      }
      throw const FormatException('Unexpected technician row');
    }).toList();
  }
  return const [];
}

class ManagerTeamPage extends StatefulWidget {
  const ManagerTeamPage({super.key});

  @override
  State<ManagerTeamPage> createState() => _ManagerTeamPageState();
}

class _ManagerTeamPageState extends State<ManagerTeamPage> {
  List<TechnicianOverviewModel> _items = [];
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
    final res = await getIt<ManagerCatalogRepository>().listTechnicianOverview();
    if (!mounted) return;
    switch (res) {
      case Left(:final value):
        setState(() {
          _loading = false;
          _error = value.message;
        });
      case Right(:final value):
        setState(() {
          _loading = false;
          _items = coerceTechnicianOverviewList(value);
        });
    }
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
                      padding: const EdgeInsets.all(16),
                      itemCount: _items.length,
                      separatorBuilder: (_, __) => spaceH10,
                      itemBuilder: (context, i) {
                        final row = _items[i];
                        final t = row.technician;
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
                                  t.displayName,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                    color: AppPallete.cypress,
                                  ),
                                ),
                                spaceH4,
                                Text(
                                  t.email,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    color: AppPallete.greyColor,
                                  ),
                                ),
                                spaceH12,
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _countChip(
                                      'Pending',
                                      row.pendingJobCount,
                                      AppPallete.softjade,
                                    ),
                                    _countChip(
                                      'In progress',
                                      row.inProgressJobCount,
                                      AppPallete.cypress,
                                    ),
                                    _countChip(
                                      'Completed',
                                      row.completedJobCount,
                                      AppPallete.greyColor,
                                    ),
                                  ],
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

  Widget _countChip(String label, int count, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$label: $count',
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppPallete.cypress,
        ),
      ),
    );
  }
}
