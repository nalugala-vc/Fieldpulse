import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:fieldpulse/features/managers/jobs/controllers/manager_jobs_controller.dart';
import 'package:fieldpulse/features/managers/jobs/models/job_list_scope.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

/// Opens from the jobs header: pick a day (Done), a range (two taps + Done), a month, or a year.
class JobPeriodPickerSheet extends StatefulWidget {
  const JobPeriodPickerSheet({super.key, required this.controller});

  final ManagerJobsController controller;

  static Future<void> show(BuildContext context, ManagerJobsController c) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPallete.scaffoldBg,
      builder: (ctx) {
        final h = MediaQuery.sizeOf(ctx).height * 0.78;
        return SizedBox(
          height: h,
          child: JobPeriodPickerSheet(controller: c),
        );
      },
    );
  }

  @override
  State<JobPeriodPickerSheet> createState() => _JobPeriodPickerSheetState();
}

class _JobPeriodPickerSheetState extends State<JobPeriodPickerSheet> {
  static DateTime _only(DateTime d) => DateTime(d.year, d.month, d.day);

  late JobListScope _mode;
  late DateTime _focusedDay;
  late DateTime _singleDay;
  DateTime? _rangeStart;
  DateTime? _rangeEnd;
  late int _monthPickerYear;
  int? _selectedMonth;
  late int _yearBlockStart;
  late int _selectedYear;

  ManagerJobsController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _mode = _c.jobListScope;
    _focusedDay = _only(_c.selectedDay);
    _singleDay = _only(_c.selectedDay);
    _rangeStart = _only(_c.rangeStart);
    _rangeEnd = _only(_c.rangeEnd);
    _monthPickerYear = _c.selectedDay.year;
    _selectedMonth = _c.selectedDay.month;
    _selectedYear = _c.selectedDay.year;
    var ys = _selectedYear - 4;
    if (ys < 2020) ys = 2020;
    if (ys > 2035 - 11) ys = 2035 - 11;
    _yearBlockStart = ys;
  }

  void _applyDay() {
    _c.applyJobPeriodSelection(
      scope: JobListScope.day,
      anchorDay: _singleDay,
    );
    Navigator.pop(context);
  }

  void _applyRange() {
    final a = _rangeStart;
    final b = _rangeEnd;
    if (a == null || b == null) return;
    _c.applyJobPeriodSelection(
      scope: JobListScope.range,
      from: a,
      to: b,
    );
    Navigator.pop(context);
  }

  void _applyMonth(int year, int month) {
    _c.applyJobPeriodSelection(
      scope: JobListScope.month,
      anchorDay: DateTime(year, month, 1),
    );
    Navigator.pop(context);
  }

  void _applyYear(int year) {
    _c.applyJobPeriodSelection(
      scope: JobListScope.year,
      anchorDay: DateTime(year, 1, 1),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final monthFmt = DateFormat.MMM(locale);

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppPallete.fieldpulseGrey,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Show jobs for',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppPallete.cypress,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<JobListScope>(
              segments: [
                for (final s in JobListScope.values)
                  ButtonSegment<JobListScope>(
                    value: s,
                    label: Text(
                      s.shortLabel,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
              selected: {_mode},
              onSelectionChanged: (next) {
                if (next.isEmpty) return;
                setState(() {
                  _mode = next.first;
                  if (_mode == JobListScope.day) {
                    _focusedDay = _singleDay;
                  } else if (_mode == JobListScope.range) {
                    _focusedDay = _rangeEnd ?? _rangeStart ?? _only(DateTime.now());
                  }
                });
              },
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                side: WidgetStateProperty.all(
                  BorderSide(color: AppPallete.fieldpulseGrey),
                ),
              ),
            ),
          ),
          if (_mode == JobListScope.range)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Text(
                'Tap a start date, then an end date.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: AppPallete.greyColor,
                  height: 1.3,
                ),
              ),
            ),
          if (_mode == JobListScope.month)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Text(
                'Choose a month, then tap Done.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: AppPallete.greyColor,
                  height: 1.3,
                ),
              ),
            ),
          if (_mode == JobListScope.year)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Text(
                'Choose a year, then tap Done.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: AppPallete.greyColor,
                  height: 1.3,
                ),
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _mode == JobListScope.day || _mode == JobListScope.range
                  ? TableCalendar<void>(
                      firstDay: DateTime(2020, 1, 1),
                      lastDay: DateTime(2035, 12, 31),
                      focusedDay: _focusedDay,
                      selectedDayPredicate: _mode == JobListScope.day
                          ? (d) => isSameDay(_singleDay, d)
                          : null,
                      rangeStartDay: _mode == JobListScope.range ? _rangeStart : null,
                      rangeEndDay: _mode == JobListScope.range ? _rangeEnd : null,
                      rangeSelectionMode: _mode == JobListScope.range
                          ? RangeSelectionMode.toggledOn
                          : RangeSelectionMode.disabled,
                      startingDayOfWeek: StartingDayOfWeek.monday,
                      calendarFormat: CalendarFormat.month,
                      onDaySelected: (selected, focused) {
                        if (_mode != JobListScope.day) return;
                        setState(() {
                          _singleDay = _only(selected);
                          _focusedDay = focused;
                        });
                      },
                      onRangeSelected: (start, end, focused) {
                        if (_mode != JobListScope.range) return;
                        setState(() {
                          _rangeStart = start != null ? _only(start) : null;
                          _rangeEnd = end != null ? _only(end) : null;
                          _focusedDay = focused;
                        });
                      },
                      onPageChanged: (focused) {
                        setState(() => _focusedDay = focused);
                      },
                      calendarStyle: CalendarStyle(
                        todayDecoration: BoxDecoration(
                          color: AppPallete.softjade.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                        ),
                        selectedDecoration: const BoxDecoration(
                          color: AppPallete.softjade,
                          shape: BoxShape.circle,
                        ),
                        rangeStartDecoration: const BoxDecoration(
                          color: AppPallete.softjade,
                          shape: BoxShape.circle,
                        ),
                        rangeEndDecoration: const BoxDecoration(
                          color: AppPallete.softjade,
                          shape: BoxShape.circle,
                        ),
                        withinRangeDecoration: BoxDecoration(
                          color: AppPallete.softjade.withValues(alpha: 0.22),
                          shape: BoxShape.circle,
                        ),
                        outsideDaysVisible: false,
                      ),
                      headerStyle: HeaderStyle(
                        formatButtonVisible: false,
                        titleCentered: true,
                        titleTextStyle: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: AppPallete.cypress,
                        ),
                        leftChevronIcon: Icon(
                          Icons.chevron_left,
                          color: AppPallete.cypress,
                        ),
                        rightChevronIcon: Icon(
                          Icons.chevron_right,
                          color: AppPallete.cypress,
                        ),
                      ),
                      daysOfWeekStyle: DaysOfWeekStyle(
                        weekdayStyle: GoogleFonts.plusJakartaSans(
                          color: AppPallete.greyColor,
                          fontSize: 12,
                        ),
                        weekendStyle: GoogleFonts.plusJakartaSans(
                          color: AppPallete.greyColor,
                          fontSize: 12,
                        ),
                      ),
                    )
                  : _mode == JobListScope.month
                      ? _MonthYearGrid(
                          year: _monthPickerYear,
                          selectedMonth: _selectedMonth,
                          monthFormatter: monthFmt,
                          onYearDelta: (d) => setState(() {
                            _monthPickerYear += d;
                          }),
                          onMonthTap: (m) => setState(() => _selectedMonth = m),
                        )
                      : _YearGrid(
                          blockStartYear: _yearBlockStart,
                          selectedYear: _selectedYear,
                          onShift: (d) => setState(() {
                            var s = _yearBlockStart + d * 12;
                            if (s < 2020) s = 2020;
                            if (s > 2035 - 11) s = 2035 - 11;
                            _yearBlockStart = s;
                            final last = _yearBlockStart + 11;
                            if (_selectedYear < _yearBlockStart) {
                              _selectedYear = _yearBlockStart;
                            } else if (_selectedYear > last) {
                              _selectedYear = last;
                            }
                          }),
                          onYearTap: (y) => setState(() => _selectedYear = y),
                        ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: switch (_mode) {
              JobListScope.day => ElevatedButton(
                  style: AppTheme.primaryCtaElevatedFullWidth,
                  onPressed: _applyDay,
                  child: Text(
                    'Done',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                      color: AppPallete.cypress,
                    ),
                  ),
                ),
              JobListScope.range => ElevatedButton(
                  style: AppTheme.primaryCtaElevatedFullWidth,
                  onPressed: _rangeStart != null && _rangeEnd != null
                      ? _applyRange
                      : null,
                  child: Text(
                    'Done',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                      color: AppPallete.cypress,
                    ),
                  ),
                ),
              JobListScope.month => ElevatedButton(
                  style: AppTheme.primaryCtaElevatedFullWidth,
                  onPressed: _selectedMonth != null
                      ? () => _applyMonth(_monthPickerYear, _selectedMonth!)
                      : null,
                  child: Text(
                    'Done',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                      color: AppPallete.cypress,
                    ),
                  ),
                ),
              JobListScope.year => ElevatedButton(
                  style: AppTheme.primaryCtaElevatedFullWidth,
                  onPressed: () => _applyYear(_selectedYear),
                  child: Text(
                    'Done',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                      color: AppPallete.cypress,
                    ),
                  ),
                ),
            },
          ),
        ],
      ),
    );
  }
}

class _MonthYearGrid extends StatelessWidget {
  const _MonthYearGrid({
    required this.year,
    required this.selectedMonth,
    required this.monthFormatter,
    required this.onYearDelta,
    required this.onMonthTap,
  });

  final int year;
  final int? selectedMonth;
  final DateFormat monthFormatter;
  final void Function(int delta) onYearDelta;
  final void Function(int month) onMonthTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              onPressed: () => onYearDelta(-1),
              icon: Icon(Icons.chevron_left, color: AppPallete.cypress),
            ),
            Text(
              '$year',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppPallete.cypress,
              ),
            ),
            IconButton(
              onPressed: () => onYearDelta(1),
              icon: Icon(Icons.chevron_right, color: AppPallete.cypress),
            ),
          ],
        ),
        Expanded(
          child: GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            padding: const EdgeInsets.all(12),
            children: List.generate(12, (i) {
              final month = i + 1;
              final sel = selectedMonth == month;
              return Material(
                color: sel ? AppPallete.softjade : AppPallete.cloudwhite,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () => onMonthTap(month),
                  borderRadius: BorderRadius.circular(12),
                  child: Center(
                    child: Text(
                      monthFormatter.format(DateTime(year, month)),
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: sel ? AppPallete.cypress : AppPallete.black,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _YearGrid extends StatelessWidget {
  const _YearGrid({
    required this.blockStartYear,
    required this.onShift,
    required this.onYearTap,
    required this.selectedYear,
  });

  final int blockStartYear;
  final void Function(int blockDelta) onShift;
  final void Function(int year) onYearTap;
  final int selectedYear;

  @override
  Widget build(BuildContext context) {
    final years = List.generate(12, (i) => blockStartYear + i);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              onPressed: () => onShift(-1),
              icon: Icon(Icons.chevron_left, color: AppPallete.cypress),
            ),
            Text(
              '${years.first}–${years.last}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppPallete.cypress,
              ),
            ),
            IconButton(
              onPressed: () => onShift(1),
              icon: Icon(Icons.chevron_right, color: AppPallete.cypress),
            ),
          ],
        ),
        Expanded(
          child: GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            padding: const EdgeInsets.all(12),
            children: years.map((y) {
              final sel = y == selectedYear;
              return Material(
                color: sel ? AppPallete.softjade : AppPallete.cloudwhite,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () => onYearTap(y),
                  borderRadius: BorderRadius.circular(12),
                  child: Center(
                    child: Text(
                      '$y',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                        color: sel ? AppPallete.cypress : AppPallete.black,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
