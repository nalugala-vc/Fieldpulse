import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/features/managers/widgets/manager_nav_item.dart';
import 'package:flutter/material.dart';
import 'package:heroicons/heroicons.dart';

class ManagerBottomNavBar extends StatelessWidget {
  const ManagerBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppPallete.cloudwhite,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints.tightFor(height: 72),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                ManagerNavItem(
                  index: 0,
                  selectedIndex: selectedIndex,
                  icon: HeroIcons.clipboardDocumentList,
                  label: 'Jobs',
                  onTap: () => onSelect(0),
                ),
                ManagerNavItem(
                  index: 1,
                  selectedIndex: selectedIndex,
                  icon: HeroIcons.userGroup,
                  label: 'Team',
                  onTap: () => onSelect(1),
                ),
                ManagerNavItem(
                  index: 2,
                  selectedIndex: selectedIndex,
                  icon: HeroIcons.rectangleStack,
                  label: 'Schemas',
                  onTap: () => onSelect(2),
                ),
                ManagerNavItem(
                  index: 3,
                  selectedIndex: selectedIndex,
                  icon: HeroIcons.user,
                  label: 'Profile',
                  onTap: () => onSelect(3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
