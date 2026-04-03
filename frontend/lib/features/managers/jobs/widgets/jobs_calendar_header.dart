import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:table_calendar/table_calendar.dart';

/// Month calendar with week row; highlights [selectedDay] and marks days that have jobs.
class JobsCalendarHeader extends StatelessWidget {
  const JobsCalendarHeader({
    super.key,
    required this.focusedDay,
    required this.selectedDay,
    required this.onDaySelected,
    required this.onPageChanged,
    this.daysWithJobs = const {},
  });

  final DateTime focusedDay;
  final DateTime selectedDay;
  final void Function(DateTime selected, DateTime focused) onDaySelected;
  final void Function(DateTime focused) onPageChanged;
  final Set<DateTime> daysWithJobs;

  bool _sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppPallete.cloudwhite,
      elevation: 0,
      shadowColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: TableCalendar<void>(
          firstDay: DateTime.utc(2020, 1, 1),
          lastDay: DateTime.utc(2035, 12, 31),
          focusedDay: focusedDay,
          selectedDayPredicate: (d) => _sameDate(d, selectedDay),
          calendarFormat: CalendarFormat.month,
          startingDayOfWeek: StartingDayOfWeek.monday,
          eventLoader: (day) {
            final key = DateTime(day.year, day.month, day.day);
            return daysWithJobs.contains(key) ? [()] : const [];
          },
          onDaySelected: onDaySelected,
          onPageChanged: onPageChanged,
          calendarStyle: CalendarStyle(
            todayDecoration: BoxDecoration(
              color: AppPallete.softjade.withValues(alpha: 0.45),
              shape: BoxShape.circle,
            ),
            selectedDecoration: const BoxDecoration(
              color: AppPallete.cypress,
              shape: BoxShape.circle,
            ),
            selectedTextStyle: GoogleFonts.plusJakartaSans(
              color: AppPallete.cloudwhite,
              fontWeight: FontWeight.w600,
            ),
            todayTextStyle: GoogleFonts.plusJakartaSans(
              color: AppPallete.cypress,
              fontWeight: FontWeight.w600,
            ),
            defaultTextStyle: GoogleFonts.plusJakartaSans(
              color: AppPallete.black,
              fontSize: 14,
            ),
            weekendTextStyle: GoogleFonts.plusJakartaSans(
              color: AppPallete.greyColor,
              fontSize: 14,
            ),
            markersMaxCount: 1,
            markerDecoration: const BoxDecoration(
              color: AppPallete.cypress,
              shape: BoxShape.circle,
            ),
            outsideDaysVisible: false,
          ),
          headerStyle: HeaderStyle(
            formatButtonVisible: false,
            titleCentered: true,
            titleTextStyle: GoogleFonts.plusJakartaSans(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppPallete.cypress,
            ),
            leftChevronIcon: const Icon(
              Icons.chevron_left,
              color: AppPallete.cypress,
            ),
            rightChevronIcon: const Icon(
              Icons.chevron_right,
              color: AppPallete.cypress,
            ),
          ),
          daysOfWeekStyle: DaysOfWeekStyle(
            weekdayStyle: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppPallete.greyColor,
            ),
            weekendStyle: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppPallete.greyColor,
            ),
          ),
        ),
      ),
    );
  }
}
