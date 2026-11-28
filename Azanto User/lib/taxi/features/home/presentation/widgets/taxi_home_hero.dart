import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../../../../../src/presentation/common_widgets/module_mode_tabs.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/tx_colors.dart';
import '../../../../taxi_section.dart';

// Box sizes here use .w/.h/.r to match Food's header. Font sizes stay plain:
// the taxi app's text scaler already applies what .sp would.

/// The shared Food | Taxi switcher with Taxi selected.
class TaxiGlassModeTabs extends StatelessWidget {
  const TaxiGlassModeTabs({super.key});

  @override
  Widget build(BuildContext context) {
    return ModuleModeTabs(
      foodSelected: false,
      onFoodTap: () => TaxiSection.exitToFood?.call(),
      onTaxiTap: () {},
    );
  }
}

/// "Where are you going?" pill that opens the destination search.
class TaxiSearchPill extends StatelessWidget {
  const TaxiSearchPill({super.key});

  static double get height => 58.h;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        // A bare "Where are you going?" tap is a city ride, so it scopes the
        // vehicle list to that module.
        onTap: () => context.push('/search', extra: 'Azanto City Ride'),
        borderRadius: BorderRadius.circular(30.r),
        child: Container(
          height: height,
          padding: EdgeInsets.fromLTRB(16.w, 0, 6.w, 0),
          decoration: BoxDecoration(
            color: context.txCard,
            borderRadius: BorderRadius.circular(30.r),
            border: Border.all(color: context.txBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(Icons.location_on_rounded,
                  color: AppColors.primary, size: 24.r),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  'Where are you going?',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: context.txMuted,
                  ),
                ),
              ),
              Container(
                width: 46.r,
                height: 46.r,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.search_rounded,
                    color: Colors.white, size: 24.r),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-bleed scooter hero: pickup location, avatar and the glass Food|Taxi
/// tabs. Laid out on Food's header grid so the tabs stay put when switching.
class TaxiHero extends StatelessWidget {
  const TaxiHero({
    super.key,
    required this.topInset,
    required this.pickupAddress,
    required this.locationProblem,
    required this.onLocationTap,
    required this.avatarUrl,
  });

  final double topInset;
  final String pickupAddress;
  final bool locationProblem;
  final VoidCallback? onLocationTap;
  final String? avatarUrl;

  /// Height of the hero below the status bar.
  static double get bodyHeight => 331.h;

  /// How far the search pill floats up over the hero's bottom edge.
  static double get pillOverlap => 6.h;

  @override
  Widget build(BuildContext context) {
    // "2/2, New Palasia, Indore" reads as "New Palasia" over the full address.
    // Status messages have no comma, so they stay on the one line.
    final parts = pickupAddress
        .split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    final hasDetail = !locationProblem && parts.length > 1;

    return ClipRRect(
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(28.r)),
      child: SizedBox(
        height: topInset + bodyHeight,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/taxi/home_hero.png',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (_, _, _) => ColoredBox(color: AppColors.primary),
            ),
            // Keeps the white address text readable over the light sky.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: [Color(0x40000000), Color(0x00000000)],
                ),
              ),
            ),
            Positioned(
              top: topInset + 6.h,
              left: 16.w,
              right: 16.w,
              height: 44.h,
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onLocationTap ??
                          () => context.push('/search',
                              extra: 'Azanto City Ride'),
                      child: Row(
                        children: [
                          Container(
                            width: 38.r,
                            height: 38.r,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.28),
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            child: Icon(Icons.location_on,
                                color: AppColors.primary, size: 20.r),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        hasDetail ? parts[1] : pickupAddress,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: locationProblem
                                              ? const Color(0xFFFFD166)
                                              : Colors.white,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 3.w),
                                    Icon(Icons.keyboard_arrow_down_rounded,
                                        color: Colors.white, size: 18.r),
                                  ],
                                ),
                                if (hasDetail)
                                  Text(
                                    pickupAddress,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color:
                                          Colors.white.withValues(alpha: 0.85),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  GestureDetector(
                    onTap: () => context.push('/profile'),
                    child: Container(
                      width: 36.r,
                      height: 36.r,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: (avatarUrl != null && avatarUrl!.isNotEmpty)
                          ? Image(
                              image: CachedNetworkImageProvider(avatarUrl!),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Image.asset(
                                'assets/images/user_avatar_3d.webp',
                                fit: BoxFit.cover,
                              ),
                            )
                          : Image.asset(
                              'assets/images/user_avatar_3d.webp',
                              fit: BoxFit.cover,
                            ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              bottom: 21.h,
              left: 16.w,
              right: 16.w,
              height: ModuleModeTabs.height,
              child: const TaxiGlassModeTabs(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact header pinned to the top once the hero has scrolled away: glass
/// Food|Taxi tabs plus the search pill on a brand-colour backdrop.
class TaxiStickyHeader extends StatelessWidget {
  const TaxiStickyHeader({super.key, required this.topInset});

  final double topInset;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.primary;
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, topInset + 8.h, 16.w, 14.h),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c, Color.lerp(c, Colors.black, 0.4)!],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24.r)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: ModuleModeTabs.height,
            child: const TaxiGlassModeTabs(),
          ),
          SizedBox(height: 10.h),
          const TaxiSearchPill(),
        ],
      ),
    );
  }
}
