import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

/// Pick an inclusive start/end date for job list filtering.
class JobDateRangeSheet extends StatefulWidget {
  const JobDateRangeSheet({
    super.key,
    required this.initialStart,
    required this.initialEnd,
  });

  final DateTime initialStart;
  final DateTime initialEnd;

  static Future<DateTimeRange?> show(
    BuildContext context, {
    required DateTime initialStart,
    required DateTime initialEnd,
  }) {
    return showModalBottomSheet<DateTimeRange>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPallete.scaffoldBg,
      builder: (ctx) => JobDateRangeSheet(
        initialStart: initialStart,
        initialEnd: initialEnd,
      ),
    );
  }

  @override
  State<JobDateRangeSheet> createState() => _JobDateRangeSheetState();
}

class _JobDateRangeSheetState extends State<JobDateRangeSheet> {
  late DateTime _start;
  late DateTime _end;

  static DateTime _only(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    _start = _only(widget.initialStart);
    _end = _only(widget.initialEnd);
    if (_end.isBefore(_start)) {
      final t = _start;
      _start = _end;
      _end = t;
    }
  }

  Future<void> _pickStart() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked != null) {
      setState(() {
        _start = _only(picked);
        if (_end.isBefore(_start)) _end = _start;
      });
    }
  }

  Future<void> _pickEnd() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _end,
      firstDate: _start,
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked != null) {
      setState(() => _end = _only(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = Localizations.localeOf(context).toString();
    final fmt = DateFormat.yMMMd(loc);
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppPallete.fieldpulseGrey,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Job date range',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppPallete.cypress,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Lists jobs with a scheduled start in this range (inclusive).',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                color: AppPallete.greyColor,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 20),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Start',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: AppPallete.greyColor,
                ),
              ),
              subtitle: Text(
                fmt.format(_start),
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: AppPallete.cypress,
                ),
              ),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: _pickStart,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'End',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: AppPallete.greyColor,
                ),
              ),
              subtitle: Text(
                fmt.format(_end),
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: AppPallete.cypress,
                ),
              ),
              trailing: const Icon(Icons.calendar_today_outlined),
              onTap: _pickEnd,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: AppTheme.primaryCtaElevatedFullWidth,
              onPressed: () => Navigator.pop(
                context,
                DateTimeRange(start: _start, end: _end),
              ),
              child: Text(
                'Apply',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w600,
                  color: AppPallete.cypress,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
