import 'package:fieldpulse/core/offline/sync_status_controller.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

/// Compact status strip shown at the top of the technician scaffold when:
///  - the device is offline, OR
///  - there are pending items waiting to sync, OR
///  - a sync pass is in progress.
///
/// Collapses to zero height when fully online and everything is synced.
class SyncStatusBanner extends StatelessWidget {
  const SyncStatusBanner({super.key});

  @override
  Widget build(BuildContext context) {
    SyncStatusController? ctrl;
    try {
      ctrl = Get.find<SyncStatusController>();
    } catch (_) {
      return const SizedBox.shrink();
    }

    return Obx(() {
      final offline = !ctrl!.isOnline;
      final syncing = ctrl.isSyncing;
      final pending = ctrl.pendingCount;

      if (!offline && !syncing && pending == 0) {
        return const SizedBox.shrink();
      }

      // Colour scheme: grey when offline, cypress when syncing / pending.
      final bgColor = offline
          ? const Color(0xFF5C5C5C)
          : AppPallete.cypress.withValues(alpha: 0.92);

      // Build label + optional right-side widget.
      final String label;
      Widget? trailing;

      if (syncing) {
        label = 'Syncing your data…';
        trailing = const SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
        );
      } else if (offline && pending > 0) {
        label =
            'Offline · $pending job${pending == 1 ? '' : 's'} pending upload';
      } else if (offline) {
        label = 'Offline — changes are saved locally';
      } else {
        // Online but pending items remain from a previous offline session.
        label =
            '$pending job${pending == 1 ? '' : 's'} pending upload';
        trailing = TextButton(
          onPressed: ctrl.syncNow,
          style: TextButton.styleFrom(
            foregroundColor: AppPallete.softjade,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
              side: BorderSide(
                  color: AppPallete.softjade.withValues(alpha: 0.6)),
            ),
          ),
          child: Text(
            'Sync Now',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppPallete.softjade,
            ),
          ),
        );
      }

      return AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        color: bgColor,
        // Top padding = status-bar height + inner spacing so the row sits
        // fully inside the safe area while the background fills behind the
        // status bar.
        padding: EdgeInsets.fromLTRB(
          14,
          MediaQuery.of(context).padding.top + 4,
          10,
          8,
        ),
        child: Row(
          children: [
            Icon(
              offline ? Icons.wifi_off_rounded : Icons.cloud_sync_rounded,
              color: Colors.white,
              size: 15,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing,
            ],
          ],
        ),
      );
    });
  }
}
