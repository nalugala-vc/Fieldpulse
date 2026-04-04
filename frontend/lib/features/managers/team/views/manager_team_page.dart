import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/session/session_store.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/managers/jobs/data/manager_catalog_repository.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_model.dart';
import 'package:fieldpulse/features/managers/jobs/models/technician_overview_model.dart';
import 'package:fieldpulse/features/managers/jobs/widgets/job_search_bar.dart';
import 'package:fieldpulse/features/managers/team/widgets/edit_team_member_sheet.dart';
import 'package:fieldpulse/features/managers/team/widgets/invite_team_member_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:heroicons/heroicons.dart';
import 'package:intl/intl.dart';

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
  final _searchController = TextEditingController();

  List<TechnicianOverviewModel> _visibleTeam() {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return _items;
    return _items.where((row) {
      final t = row.technician;
      if (t.displayName.toLowerCase().contains(q)) return true;
      if (t.email.toLowerCase().contains(q)) return true;
      if (t.phoneNumber.toLowerCase().contains(q)) return true;
      if ('${t.id}'.contains(q)) return true;
      for (final r in t.roles) {
        if (r.toLowerCase().contains(q)) return true;
      }
      return false;
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await getIt<ManagerCatalogRepository>().listTechnicianOverview();
    if (!mounted) return;
    res.fold(
      (f) => setState(() {
            _loading = false;
            _error = f.message;
          }),
      (list) => setState(() {
            _loading = false;
            _items = coerceTechnicianOverviewList(list);
          }),
    );
  }

  Future<void> _inviteMember() async {
    final inv = await InviteTeamMemberSheet.show(
      context,
      getIt<ManagerCatalogRepository>(),
    );
    if (!mounted || inv == null) return;
    final loc = Localizations.localeOf(context).toString();
    final expires = DateFormat.yMMMd(loc).add_jm().format(inv.expiresAt.toLocal());
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Invitation created',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${inv.email} can create a technician account using the token below. '
                'Expires $expires.',
                style: GoogleFonts.plusJakartaSans(height: 1.35),
              ),
              const SizedBox(height: 12),
              SelectableText(
                inv.token,
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: AppPallete.cypress,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Close',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
            ),
          ),
          ElevatedButton(
            style: AppTheme.primaryCtaElevated,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: inv.token));
              Navigator.pop(ctx);
              AppToast.success(context, 'Token copied');
            },
            child: Text(
              'Copy token',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                color: AppPallete.cypress,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSuspend(TechnicianModel t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Suspend ${t.displayName}?',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'They will not be able to sign in and won’t appear when assigning new jobs.',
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
            child: const Text('Suspend'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await getIt<ManagerCatalogRepository>().suspendTechnician(t.id);
    if (!mounted) return;
    r.fold(
      (f) => AppToast.error(context, f.message),
      (_) {
        AppToast.success(context, 'Team member suspended');
        _load();
      },
    );
  }

  Future<void> _confirmActivate(TechnicianModel t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Activate ${t.displayName}?',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'They can sign in again and appear in job assignment.',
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
            style: AppTheme.primaryCtaElevated,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Activate',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                color: AppPallete.cypress,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await getIt<ManagerCatalogRepository>().activateTechnician(t.id);
    if (!mounted) return;
    r.fold(
      (f) => AppToast.error(context, f.message),
      (_) {
        AppToast.success(context, 'Team member activated');
        _load();
      },
    );
  }

  Future<void> _editMember(TechnicianModel t) async {
    final ok = await EditTeamMemberSheet.show(
      context,
      catalog: getIt<ManagerCatalogRepository>(),
      technician: t,
    );
    if (ok == true && mounted) {
      AppToast.success(context, 'Team member updated');
      _load();
    }
  }

  static const String _teamSlidableGroup = 'manager_team';

  @override
  Widget build(BuildContext context) {
    final myId = getIt<SessionStore>().currentUser?.id;
    return Scaffold(
      backgroundColor: AppPallete.scaffoldBg,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'manager_team_fab',
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        onPressed: _loading ? null : _inviteMember,
        backgroundColor: AppPallete.softjade,
        foregroundColor: AppPallete.cypress,
        icon: HeroIcon(
          HeroIcons.userPlus,
          size: 22,
          color: AppPallete.cypress,
        ),
        label: Text(
          'Invite member',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w600,
            color: AppPallete.cypress,
          ),
        ),
      ),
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
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      JobSearchBar(
                        controller: _searchController,
                        onChanged: () => setState(() {}),
                        hintText: 'Search team',
                      ),
                      Expanded(
                        child: RefreshIndicator(
                          color: AppPallete.cypress,
                          onRefresh: _load,
                          child: Builder(
                            builder: (context) {
                              final visible = _visibleTeam();
                              if (_items.isNotEmpty && visible.isEmpty) {
                                return ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.only(top: 48),
                                  children: [
                                    Center(
                                      child: Text(
                                        'No team members match your search.',
                                        style: GoogleFonts.plusJakartaSans(
                                          color: AppPallete.greyColor,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }
                              return SlidableAutoCloseBehavior(
                                child: ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    8,
                                    16,
                                    100,
                                  ),
                                  itemCount: visible.length,
                                  separatorBuilder: (_, __) => spaceH10,
                                  itemBuilder: (context, i) {
                                    final row = visible[i];
                          final t = row.technician;
                          final isSelf = myId != null && t.id == myId;
                          final card = Card(
                            elevation: 0,
                            color: t.isActive
                                ? AppPallete.cloudwhite
                                : AppPallete.cloudwhite
                                    .withValues(alpha: 0.65),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: t.isActive
                                    ? AppPallete.fieldpulseGrey
                                    : AppPallete.error
                                        .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              t.displayName,
                                              style: GoogleFonts
                                                  .plusJakartaSans(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 16,
                                                color: AppPallete.cypress,
                                              ),
                                            ),
                                            spaceH4,
                                            Text(
                                              t.email,
                                              style: GoogleFonts
                                                  .plusJakartaSans(
                                                fontSize: 13,
                                                color: AppPallete.greyColor,
                                              ),
                                            ),
                                            spaceH4,
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    top: 2,
                                                  ),
                                                  child: HeroIcon(
                                                    HeroIcons.phone,
                                                    style: HeroIconStyle
                                                        .outline,
                                                    size: 15,
                                                    color: AppPallete
                                                        .greyColor,
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    t.phoneNumber
                                                            .trim()
                                                            .isNotEmpty
                                                        ? t.phoneNumber.trim()
                                                        : 'No phone on file',
                                                    style: GoogleFonts
                                                        .plusJakartaSans(
                                                      fontSize: 13,
                                                      color: t.phoneNumber
                                                              .trim()
                                                              .isNotEmpty
                                                          ? AppPallete.black
                                                          : AppPallete
                                                              .greyColor,
                                                      fontStyle: t.phoneNumber
                                                              .trim()
                                                              .isEmpty
                                                          ? FontStyle.italic
                                                          : FontStyle.normal,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          if (!t.isActive)
                                            Container(
                                              margin: const EdgeInsets.only(
                                                bottom: 4,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppPallete.error
                                                    .withValues(alpha: 0.12),
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                              child: Text(
                                                'Suspended',
                                                style: GoogleFonts
                                                    .plusJakartaSans(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppPallete.error,
                                                ),
                                              ),
                                            ),
                                          IconButton(
                                            tooltip: 'Edit name & phone',
                                            onPressed: () => _editMember(t),
                                            icon: HeroIcon(
                                              HeroIcons.pencilSquare,
                                              style: HeroIconStyle.outline,
                                              size: 22,
                                              color: AppPallete.cypress,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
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
                                      _countChip(
                                        'Cancelled',
                                        row.cancelledJobCount,
                                        AppPallete.error,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                          return Slidable(
                            key: ValueKey<Object>(
                              'team_row_${t.id}_${t.isActive}',
                            ),
                            groupTag: _teamSlidableGroup,
                            startActionPane: ActionPane(
                              motion: const DrawerMotion(),
                              extentRatio: 0.26,
                              children: [
                                SlidableAction(
                                  onPressed: (_) => _editMember(t),
                                  backgroundColor: AppPallete.cypress,
                                  foregroundColor: AppPallete.cloudwhite,
                                  icon: Icons.edit_outlined,
                                  label: 'Edit',
                                  borderRadius: const BorderRadius.horizontal(
                                    left: Radius.circular(14),
                                  ),
                                ),
                              ],
                            ),
                            endActionPane: isSelf
                                ? null
                                : ActionPane(
                                    motion: const DrawerMotion(),
                                    extentRatio: 0.28,
                                    children: [
                                      if (t.isActive)
                                        SlidableAction(
                                          onPressed: (_) =>
                                              _confirmSuspend(t),
                                          backgroundColor: AppPallete.error,
                                          foregroundColor:
                                              AppPallete.cloudwhite,
                                          icon: Icons.pause_circle_outline,
                                          label: 'Suspend',
                                          borderRadius:
                                              const BorderRadius.horizontal(
                                            right: Radius.circular(14),
                                          ),
                                        )
                                      else
                                        SlidableAction(
                                          onPressed: (_) =>
                                              _confirmActivate(t),
                                          backgroundColor:
                                              AppPallete.softjade,
                                          foregroundColor: AppPallete.cypress,
                                          icon: Icons.play_circle_outline,
                                          label: 'Activate',
                                          borderRadius:
                                              const BorderRadius.horizontal(
                                            right: Radius.circular(14),
                                          ),
                                        ),
                                    ],
                                  ),
                            child: card,
                          );
                                    },
                                  ),
                                );
                            },
                          ),
                        ),
                      ),
                    ],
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
