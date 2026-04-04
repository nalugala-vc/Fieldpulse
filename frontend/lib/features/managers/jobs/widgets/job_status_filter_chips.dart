import 'package:fieldpulse/core/utils/spacers/app_spacer.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class JobStatusFilterChips extends StatelessWidget {
  const JobStatusFilterChips({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  /// `null` means all statuses.
  final String? selected;
  final ValueChanged<String?> onSelect;

  static const _options = <Map<String, String?>>[
    {'label': 'All', 'value': null},
    {'label': 'Pending', 'value': 'pending'},
    {'label': 'In progress', 'value': 'in_progress'},
    {'label': 'Completed', 'value': 'completed'},
  ];

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints.tightFor(height: 44),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _options.length,
        separatorBuilder: (_, __) => spaceW8,
        itemBuilder: (context, i) {
          final opt = _options[i];
          final label = opt['label']!;
          final value = opt['value'];
          final isOn = selected == value;
          return FilterChip(
            label: Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontWeight: isOn ? FontWeight.w600 : FontWeight.w500,
                fontSize: 13,
                color: isOn ? AppPallete.cloudwhite : AppPallete.cypress,
              ),
            ),
            selected: isOn,
            onSelected: (_) => onSelect(value),
            backgroundColor: AppPallete.cloudwhite,
            selectedColor: AppPallete.cypress,
            checkmarkColor: AppPallete.cloudwhite,
            side: BorderSide(
              color: isOn ? AppPallete.cypress : AppPallete.fieldpulseGrey,
            ),
            showCheckmark: false,
            padding: const EdgeInsets.symmetric(horizontal: 4),
          );
        },
      ),
    );
  }
}
