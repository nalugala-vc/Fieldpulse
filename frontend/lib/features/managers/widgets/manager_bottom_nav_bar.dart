import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/widgets/app_bottom_nav_item.dart';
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
                AppBottomNavItem(
                  index: 0,
                  selectedIndex: selectedIndex,
                  icon: HeroIcons.clipboardDocumentList,
                  label: 'Jobs',
                  onTap: () => onSelect(0),
                ),
                AppBottomNavItem(
                  index: 1,
                  selectedIndex: selectedIndex,
                  icon: HeroIcons.userGroup,
                  label: 'Team',
                  onTap: () => onSelect(1),
                ),
                AppBottomNavItem(
                  index: 2,
                  selectedIndex: selectedIndex,
                  icon: HeroIcons.chatBubbleLeftRight,
                  label: 'Chats',
                  onTap: () => onSelect(2),
                ),
                AppBottomNavItem(
                  index: 3,
                  selectedIndex: selectedIndex,
                  icon: HeroIcons.rectangleStack,
                  label: 'Schemas',
                  onTap: () => onSelect(3),
                ),
                AppBottomNavItem(
                  index: 4,
                  selectedIndex: selectedIndex,
                  icon: HeroIcons.user,
                  label: 'Profile',
                  onTap: () => onSelect(4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
