import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:fieldpulse/core/offline/job_cache_repository.dart';
import 'package:fieldpulse/core/offline/offline_sync_service.dart';
import 'package:fieldpulse/core/offline/sync_status_controller.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

/// Bottom sheet shown when [OfflineSyncService] detects that the server
/// updated a checklist response while the user had local edits queued.
///
/// The user can:
///  • **Keep local** – discard the server version and push local data.
///  • **Accept server** – discard local edits and refresh from server.
///  • **Merge manually** – text fields are shown side-by-side; user picks
///    per-field which value to keep.
class ConflictResolutionSheet extends StatefulWidget {
  const ConflictResolutionSheet({
    super.key,
    required this.draft,
    required this.serverDetail,
    required this.cacheRepository,
    required this.syncService,
  });

  final ChecklistDraft draft;
  final JobDetail serverDetail;
  final JobCacheRepository cacheRepository;
  final OfflineSyncService syncService;

  /// Shows the sheet and returns `true` if the conflict was resolved.
  static Future<bool> show(
    BuildContext context, {
    required ChecklistDraft draft,
    required JobDetail serverDetail,
    required JobCacheRepository cacheRepository,
    required OfflineSyncService syncService,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPallete.scaffoldBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ConflictResolutionSheet(
        draft: draft,
        serverDetail: serverDetail,
        cacheRepository: cacheRepository,
        syncService: syncService,
      ),
    );
    return result == true;
  }

  @override
  State<ConflictResolutionSheet> createState() =>
      _ConflictResolutionSheetState();
}

class _ConflictResolutionSheetState extends State<ConflictResolutionSheet> {
  bool _busy = false;

  Map<String, dynamic> get _local => widget.draft.fieldValues;
  Map<String, dynamic> get _server =>
      widget.serverDetail.checklistResponse?.fieldValues ?? {};

  /// Merged result: per-field selection. Defaults to local value.
  late final Map<String, _FieldChoice> _choices = {
    for (final key in {..._local.keys, ..._server.keys})
      key: _FieldChoice.local,
  };

  Map<String, dynamic> get _mergedValues => {
        for (final e in _choices.entries)
          e.key: e.value == _FieldChoice.local
              ? (_local[e.key] ?? _server[e.key])
              : (_server[e.key] ?? _local[e.key]),
      };

  Future<void> _keepLocal() => _resolve(widget.draft.fieldValues);
  Future<void> _acceptServer() =>
      _resolve(widget.serverDetail.checklistResponse?.fieldValues ?? {});
  Future<void> _keepMerged() => _resolve(_mergedValues);

  Future<void> _resolve(Map<String, dynamic> chosen) async {
    setState(() => _busy = true);
    try {
      await widget.cacheRepository.saveChecklistDraft(
        jobId: widget.draft.jobId,
        fieldValues: chosen,
        serverUpdatedAt:
            widget.serverDetail.checklistResponse?.updatedAt.toIso8601String(),
        status: 'queued',
      );
      await widget.syncService.syncNow();
      try {
        Get.find<SyncStatusController>().clearConflict();
      } catch (_) {}
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final conflictKeys = _local.keys
        .where((k) =>
            _server.containsKey(k) &&
            _local[k].toString() != _server[k].toString())
        .toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, scrollCtrl) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppPallete.fieldpulseGrey,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Sync conflict — Job #${widget.draft.jobId}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppPallete.cypress,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'The server has newer changes for this checklist. '
              'Choose how to resolve:',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: AppPallete.greyColor,
              ),
            ),
            const SizedBox(height: 20),
            // Quick-choice buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : _keepLocal,
                    child: const Text('Keep my changes'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _busy ? null : _acceptServer,
                    child: const Text('Use server version'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (conflictKeys.isNotEmpty) ...[
              Text(
                'Or merge field by field:',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppPallete.greyColor,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  controller: scrollCtrl,
                  itemCount: conflictKeys.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final key = conflictKeys[i];
                    final localVal = _local[key]?.toString() ?? '—';
                    final serverVal = _server[key]?.toString() ?? '—';
                    return _FieldConflictTile(
                      fieldKey: key,
                      localValue: localVal,
                      serverValue: serverVal,
                      choice: _choices[key] ?? _FieldChoice.local,
                      onChanged: (c) =>
                          setState(() => _choices[key] = c),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _busy ? null : _keepMerged,
                child: _busy
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppPallete.cypress,
                        ),
                      )
                    : const Text('Apply merged selection'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _FieldChoice { local, server }

class _FieldConflictTile extends StatelessWidget {
  const _FieldConflictTile({
    required this.fieldKey,
    required this.localValue,
    required this.serverValue,
    required this.choice,
    required this.onChanged,
  });

  final String fieldKey;
  final String localValue;
  final String serverValue;
  final _FieldChoice choice;
  final void Function(_FieldChoice) onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            fieldKey,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppPallete.greyColor,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _ChoiceCard(
                  label: 'My changes',
                  value: localValue,
                  selected: choice == _FieldChoice.local,
                  onTap: () => onChanged(_FieldChoice.local),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ChoiceCard(
                  label: 'Server',
                  value: serverValue,
                  selected: choice == _FieldChoice.server,
                  onTap: () => onChanged(_FieldChoice.server),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected
              ? AppPallete.softjade.withValues(alpha: 0.25)
              : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color:
                selected ? AppPallete.cypress : AppPallete.fieldpulseGrey,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: selected ? AppPallete.cypress : AppPallete.greyColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: AppPallete.black,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
