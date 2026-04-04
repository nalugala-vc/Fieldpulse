import 'package:fieldpulse/core/jobs/contracts/job_filter_host.dart';
import 'package:fieldpulse/core/jobs/models/job_filter_option.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Filter control beside search: opens a sheet with All (exclusive) or multi-select.
class JobFilterDropdown extends StatelessWidget {
  const JobFilterDropdown({super.key, required this.controller});

  final JobFilterHost controller;

  void _openSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppPallete.scaffoldBg,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final c = controller;
            final activeCount =
                c.showAllJobFilters ? 0 : c.activeJobFilters.length;

            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Filter jobs',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppPallete.cypress,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      c.showAllJobFilters
                          ? 'All jobs are shown. Turn off All to filter by status or overdue.'
                          : 'Show jobs that match any selected option.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: AppPallete.greyColor,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _SheetCheckboxTile(
                      label: 'All',
                      value: c.showAllJobFilters,
                      onChanged: (v) {
                        if (v == true) {
                          c.setJobFiltersAll();
                        } else {
                          c.exitAllFiltersMode();
                        }
                        setModalState(() {});
                      },
                    ),
                    const Divider(height: 24),
                    for (final o in JobFilterOption.values)
                      _SheetCheckboxTile(
                        label: o.label,
                        value: !c.showAllJobFilters &&
                            c.activeJobFilters.contains(o),
                        onChanged: c.showAllJobFilters
                            ? null
                            : (v) {
                                if (v == true) {
                                  c.addJobFilter(o);
                                } else {
                                  c.removeJobFilter(o);
                                }
                                setModalState(() {});
                              },
                      ),
                    if (activeCount > 0) ...[
                      const SizedBox(height: 12),
                      Text(
                        '$activeCount filter${activeCount == 1 ? '' : 's'} active',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: AppPallete.greyColor,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final activeCount = c.showAllJobFilters ? 0 : c.activeJobFilters.length;

    return Material(
      color: AppPallete.cloudwhite,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => _openSheet(context),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppPallete.fieldpulseGrey),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.filter_list_rounded,
                size: 22,
                color: AppPallete.cypress,
              ),
              Icon(
                Icons.arrow_drop_down,
                color: AppPallete.cypress,
              ),
              if (activeCount > 0) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppPallete.softjade,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$activeCount',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppPallete.cypress,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetCheckboxTile extends StatelessWidget {
  const _SheetCheckboxTile({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: CheckboxListTile(
        value: value,
        onChanged: onChanged,
        enabled: enabled,
        dense: true,
        contentPadding: EdgeInsets.zero,
        activeColor: AppPallete.cypress,
        title: Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: enabled ? AppPallete.black : AppPallete.greyColor,
          ),
        ),
        controlAffinity: ListTileControlAffinity.leading,
      ),
    );
  }
}
