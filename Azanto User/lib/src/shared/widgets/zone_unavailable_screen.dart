import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/utils/haptics.dart';
import '../../presentation/address/widgets/address_picker_sheet.dart';
import '../../presentation/branding/app_colors.dart';
import '../../presentation/home/widgets/zone_coming_soon_widget.dart';

/// Full-screen "not available in your area yet" state, shown in place of the
/// whole catalog — Food or Mart alike — once the customer's location resolves
/// to somewhere outside every configured service zone.
///
/// Reuses [ZoneComingSoonWidget]'s existing card design rather than a second
/// one, and adds a "Change location" button so the customer can pick another
/// address instead of being stuck on this page.
class ZoneUnavailableScreen extends StatelessWidget {
  const ZoneUnavailableScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(vertical: 16.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ZoneComingSoonWidget(
                  title: "We're Coming Soon to Your Area!",
                  message:
                      "Food and Mart services are not available in your location yet. "
                      "We're working to bring them to you soon.",
                ),
                SizedBox(height: 8.h),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52.h,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Haptics.light();
                        AddressPickerSheet.show(context);
                      },
                      icon: const Icon(Icons.edit_location_alt_rounded),
                      label: const Text('Change location'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        textStyle: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w800,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
