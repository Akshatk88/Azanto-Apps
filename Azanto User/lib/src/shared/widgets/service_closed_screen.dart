import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/utils/haptics.dart';
import '../../di/service_status_provider.dart';
import '../../presentation/address/widgets/address_picker_sheet.dart';
import '../../presentation/branding/app_colors.dart';

/// Shown in place of a whole module (Food or Taxi) while the admin has it
/// switched off: only the admin's message, no listings, banners or prices.
///
/// [onSwitch] offers the other module when that one is still running, so the
/// customer is never stuck on a dead page.
class ServiceClosedScreen extends ConsumerWidget {
  const ServiceClosedScreen({
    super.key,
    required this.serviceName,
    this.message,
    this.switchLabel,
    this.onSwitch,
  });

  /// "Food", "Taxi" — for the heading.
  final String serviceName;

  /// The admin's reason; a general line is used when there is none.
  final String? message;

  final String? switchLabel;
  final VoidCallback? onSwitch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? Colors.white : const Color(0xFF1F1F1F);
    final bodyColor = isDark ? const Color(0xFFD4D4D8) : const Color(0xFF52525B);
    final checking = ref.watch(appServicesProvider).isLoading;

    return Scaffold(
      backgroundColor: isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 24.h),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 48.h),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 96.r,
                        height: 96.r,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.storefront_outlined,
                          size: 46.sp,
                          color: AppColors.primary,
                        ),
                      ),
                      SizedBox(height: 24.h),
                      Text(
                        '$serviceName is paused right now',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20.sp,
                          fontWeight: FontWeight.w800,
                          color: titleColor,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        (message != null && message!.trim().isNotEmpty)
                            ? message!.trim()
                            : "We're not taking orders at the moment. Please check back soon.",
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 14.5.sp, height: 1.45, color: bodyColor),
                      ),
                      SizedBox(height: 32.h),
                      if (onSwitch != null && switchLabel != null) ...[
                        SizedBox(
                          width: double.infinity,
                          height: 52.h,
                          child: ElevatedButton(
                            onPressed: () {
                              Haptics.light();
                              onSwitch!();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16.r),
                              ),
                            ),
                            child: Text(
                              switchLabel!,
                              style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                        SizedBox(height: 12.h),
                      ],
                      SizedBox(
                        width: double.infinity,
                        height: 50.h,
                        child: OutlinedButton.icon(
                          onPressed: checking
                              ? null
                              : () {
                                  Haptics.light();
                                  ref.invalidate(appServicesProvider);
                                },
                          icon: checking
                              ? SizedBox(
                                  width: 16.r,
                                  height: 16.r,
                                  child: const CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.refresh_rounded),
                          label: Text(
                            'Try again',
                            style: TextStyle(fontSize: 14.5.sp, fontWeight: FontWeight.w700),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: BorderSide(color: AppColors.primary.withValues(alpha: 0.5)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16.r),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 8.h),
                      TextButton.icon(
                        onPressed: () {
                          Haptics.light();
                          AddressPickerSheet.show(context);
                        },
                        icon: Icon(Icons.edit_location_alt_rounded, color: bodyColor, size: 18.sp),
                        label: Text(
                          'Change location',
                          style: TextStyle(color: bodyColor, fontSize: 13.5.sp, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
