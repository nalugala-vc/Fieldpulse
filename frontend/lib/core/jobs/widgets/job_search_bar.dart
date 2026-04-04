import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:heroicons/heroicons.dart';

class JobSearchBar extends StatelessWidget {
  const JobSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    this.hintText,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final String? hintText;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: TextField(
        controller: controller,
        onChanged: (_) => onChanged(),
        style: GoogleFonts.plusJakartaSans(fontSize: 15),
        decoration: InputDecoration(
          hintText: hintText ?? 'Search job',
          prefixIcon: const Padding(
            padding: EdgeInsets.only(left: 12, right: 8),
            child: HeroIcon(
              HeroIcons.magnifyingGlass,
              size: 22,
              color: AppPallete.greyColor,
            ),
          ),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 48, minHeight: 48),
          filled: true,
          fillColor: AppPallete.cloudwhite,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppPallete.fieldpulseGrey),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppPallete.fieldpulseGrey),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppPallete.cypress, width: 2),
          ),
        ),
      ),
    );
  }
}
