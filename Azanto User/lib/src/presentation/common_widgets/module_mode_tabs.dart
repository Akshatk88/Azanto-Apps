import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/utils/app_text_scale.dart';
import '../branding/app_colors.dart';

/// Glass Food | Taxi switcher shared by both home screens, so flipping between
/// them never changes its size. Give it a height of [height].
class ModuleModeTabs extends StatelessWidget {
  const ModuleModeTabs({
    super.key,
    required this.foodSelected,
    required this.onFoodTap,
    required this.onTaxiTap,
  });

  final bool foodSelected;
  final VoidCallback onFoodTap;
  final VoidCallback onTaxiTap;

  static double get height => 74.h;

  @override
  Widget build(BuildContext context) {
    // Fixed scaler with plain font sizes: the food app's text is not screen
    // scaled but the taxi section's is, and this must match in both.
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: appTextScaler()),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20.r),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.42),
              borderRadius: BorderRadius.circular(20.r),
              border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                _ModeTab(
                  emoji: '🍔',
                  label: 'Food',
                  caption: 'Delicious meals',
                  selected: foodSelected,
                  onTap: onFoodTap,
                ),
                _ModeTab(
                  emoji: '🚕',
                  label: 'Taxi',
                  caption: 'Ride & Parcel',
                  selected: !foodSelected,
                  onTap: onTaxiTap,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.emoji,
    required this.label,
    required this.caption,
    required this.selected,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final String caption;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          margin: EdgeInsets.all(4.r),
          decoration: BoxDecoration(
            color: selected
                ? Colors.white.withValues(alpha: 0.22)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: selected
                  ? Colors.white.withValues(alpha: 0.55)
                  : Colors.transparent,
              width: 1.2,
            ),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(emoji, style: const TextStyle(fontSize: 20, height: 1.1)),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    caption,
                    style: TextStyle(
                      fontSize: 9.5,
                      height: 1.2,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Container(
                    width: 22.w,
                    height: 2.5.h,
                    decoration: BoxDecoration(
                      color: selected ? AppColors.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
