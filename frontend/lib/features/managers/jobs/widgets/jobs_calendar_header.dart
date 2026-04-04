import 'package:easy_date_timeline/easy_date_timeline.dart';
import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:heroicons/heroicons.dart';
import 'package:intl/intl.dart';

/// Long date (muted) + Today / weekday (prominent) above the horizontal
/// date strip, powered by [easy_date_timeline](https://pub.dev/packages/easy_date_timeline).
class JobsCalendarHeader extends StatelessWidget {
  const JobsCalendarHeader({
    super.key,
    required this.selectedDay,
    required this.onDateSelected,
    this.daysWithJobs = const {},
    this.onNotificationsTap,
  });

  final DateTime selectedDay;
  final ValueChanged<DateTime> onDateSelected;
  final Set<DateTime> daysWithJobs;
  final VoidCallback? onNotificationsTap;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool _isSameCalendarDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final selected = _dateOnly(selectedDay);
    final today = _dateOnly(DateTime.now());
    final isToday = _isSameCalendarDay(selected, today);

    return Material(
      color: AppPallete.cloudwhite,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        DateFormat.yMMMMd(locale).format(selected),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppPallete.greyColor,
                        ),
                      ),
                      spaceH4,
                      Text(
                        isToday
                            ? 'Today'
                            : DateFormat.EEEE(locale).format(selected),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppPallete.black,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onNotificationsTap != null)
                  IconButton(
                    onPressed: onNotificationsTap,
                    tooltip: 'Notifications',
                    icon: HeroIcon(
                      HeroIcons.bell,
                      style: HeroIconStyle.outline,
                      size: 26,
                      color: AppPallete.cypress,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: EasyDateTimeLinePicker.itemBuilder(
              firstDate: DateTime(2020, 1, 1),
              lastDate: DateTime(2035, 12, 31),
              focusedDate: selected,
              currentDate: DateTime.now(),
              itemExtent: 56,
              daySeparatorPadding: 6,
              onDateChange: onDateSelected,
              headerOptions: const HeaderOptions(headerType: HeaderType.none),
              timelineOptions: const TimelineOptions(
                height: 88,
                padding: EdgeInsets.zero,
              ),
              selectionMode: const SelectionMode.autoCenter(),
              itemBuilder: (context, date, isSelected, isDisabled, _, onTap) {
                final d = _dateOnly(date);
                final hasJob = daysWithJobs.contains(d);
                final weekday = DateFormat.E(locale).format(date);
                final labelColor = isDisabled
                    ? AppPallete.fieldpulseGrey
                    : isSelected
                        ? AppPallete.cypress
                        : AppPallete.greyColor;
                final dayColor = isDisabled
                    ? AppPallete.fieldpulseGrey
                    : isSelected
                        ? AppPallete.cypress
                        : AppPallete.black;

                return InkWell(
                  onTap: isDisabled ? null : onTap,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          weekday,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: labelColor,
                          ),
                        ),
                        spaceH4,
                        Text(
                          '${date.day}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: dayColor,
                          ),
                        ),
                        spaceH6,
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected
                                ? AppPallete.cypress
                                : hasJob
                                    ? AppPallete.softjade
                                    : Colors.transparent,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
