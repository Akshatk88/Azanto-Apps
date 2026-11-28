import '../../../core/theme/app_colors.dart';
import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/tx_colors.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/image_utils.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../shared/widgets/app_bottom_navigation_bar.dart';
import '../../../shared/widgets/exit_confirmation_dialog.dart';
import '../../auth/application/auth_providers.dart';
import '../../ride/application/ride_providers.dart';
import '../application/booking_controller.dart';
import '../application/booking_state.dart';
import '../application/home_providers.dart';
import '../application/saved_places_provider.dart';
import 'location_access.dart';
import '../../ride/application/ride_resume.dart';
import 'widgets/taxi_home_hero.dart';
import '../../../taxi_section.dart';
import 'package:azanto/src/di/service_status_provider.dart';
import 'package:azanto/src/shared/widgets/service_closed_screen.dart';
import '../data/models/app_module_model.dart';
import '../data/models/saved_address_model.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late PageController _pageController;
  Timer? _bannerTimer;
  int _currentBannerIndex = 0;

  // Pinned compact header (glass tabs + search) once the hero scrolls away.
  final ScrollController _scroll = ScrollController();
  bool _stuck = false;

  void _onScroll() {
    final stuck = _scroll.hasClients && _scroll.offset > 226.h;
    if (stuck != _stuck) setState(() => _stuck = stuck);
  }

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _scroll.addListener(_onScroll);
    _startBannerAutoSlide();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(bookingControllerProvider.notifier).loadCatalog();
    });
  }

  void _startBannerAutoSlide() {
    _bannerTimer?.cancel();
    _bannerTimer = Timer.periodic(
      const Duration(seconds: 3, milliseconds: 500),
      (timer) {
        if (!mounted) return;
        final count = _bannerCount;
        if (count <= 1) return;

        final nextIndex = (_currentBannerIndex + 1) % count;
        if (_pageController.hasClients) {
          if (nextIndex == 0) {
            _pageController.animateToPage(
              0,
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeInOut,
            );
          } else {
            _pageController.nextPage(
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeInOut,
            );
          }
        }
      },
    );
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _pageController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<Map<String, String>> _getBannerList() {
    final banners = ref.watch(bannersProvider).value ?? const [];
    if (banners.isNotEmpty) {
      return banners
          .map(
            (b) => {
              'image': (b['image'] ?? '').toString(),
              'link':
                  (b['redirect_url'] ??
                          b['external_link'] ??
                          b['deep_link'] ??
                          b['link'] ??
                          '')
                      .toString(),
            },
          )
          .toList();
    }
    return const [
      {'image': 'assets/taxi/banner.webp', 'link': ''},
      {'image': 'assets/taxi/banner.webp', 'link': ''},
    ];
  }

  int get _bannerCount => _getBannerList().length;

  double get _bannerHeight => 112.h;

  Widget _buildBannerDots() {
    final count = _bannerCount;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: EdgeInsets.symmetric(horizontal: 2.w),
            width: i == _currentBannerIndex ? 16.w : 5.w,
            height: 5.h,
            decoration: BoxDecoration(
              color: i == _currentBannerIndex
                  ? AppColors.primary
                  : context.txBorder,
              borderRadius: BorderRadius.circular(3.r),
            ),
          ),
      ],
    );
  }

  Widget _buildPromoBanner() {
    final banners = _getBannerList();

    return SizedBox(
      height: _bannerHeight,
      width: double.infinity,
      child: PageView.builder(
        controller: _pageController,
        onPageChanged: (index) {
          setState(() {
            _currentBannerIndex = index;
          });
        },
        itemCount: banners.length,
        itemBuilder: (context, index) {
          final item = banners[index];
          final img = item['image'] ?? '';
          final link = item['link'] ?? '';

          Widget imageWidget;
          // The CMS stores banner images as server-relative paths, so testing
          // for `http` alone always fell through to the bundled placeholder —
          // the same bug the module icons had.
          final resolvedImg = resolveMediaUrl(img);
          if (resolvedImg.startsWith('http')) {
            imageWidget = CachedNetworkImage(
              imageUrl: resolvedImg,
              fit: BoxFit.cover,
              width: double.infinity,
              height: _bannerHeight,
              placeholder: (context, url) =>
                  Image.asset('assets/taxi/banner.webp', fit: BoxFit.cover),
              errorWidget: (context, url, error) =>
                  Image.asset('assets/taxi/banner.webp', fit: BoxFit.cover),
            );
          } else {
            imageWidget = Image.asset(
              resolvedImg.startsWith('assets/')
                  ? resolvedImg
                  : 'assets/taxi/banner.webp',
              fit: BoxFit.cover,
              width: double.infinity,
              height: _bannerHeight,
              errorBuilder: (context, error, stackTrace) =>
                  Image.asset('assets/taxi/banner.webp', fit: BoxFit.cover),
            );
          }

          return GestureDetector(
            onTap: link.isEmpty ? null : () => _openBannerLink(link),
            child: imageWidget,
          );
        },
      ),
    );
  }

  Future<void> _openBannerLink(String link) async {
    if (link.startsWith('/')) {
      if (mounted) context.push(link);
      return;
    }
    final uri = Uri.tryParse(link);
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// The pickup for a Home/Work shortcut: the rider's location, or - when
  /// that is off and stays off - a point they choose on the map. Null when
  /// they back out of both.
  Future<BookingLocation?> _resolvePickupForShortcut() async {
    var position = await ref.read(currentPositionProvider.future);
    if (position == null && mounted) {
      final ok = await requestLocationAccess(context, ref);
      if (ok) position = await ref.read(currentPositionProvider.future);
    }

    if (position != null) {
      final address = await ref.read(currentAddressProvider.future);
      return BookingLocation(
        lat: position.latitude,
        lng: position.longitude,
        address: address.isNotEmpty ? address : 'Current location',
      );
    }

    if (!mounted) return null;
    final picked = await context.push<Map<String, dynamic>>(
      '/home/map-picker?type=pickup',
    );
    final address = (picked?['address'] ?? '').toString();
    final lat = (picked?['lat'] as num?)?.toDouble() ?? 0;
    final lng = (picked?['lng'] as num?)?.toDouble() ?? 0;
    if (address.isEmpty || (lat == 0 && lng == 0)) return null;
    return BookingLocation(lat: lat, lng: lng, address: address);
  }

  /// Drops a pin on the map and saves it as Home or Work, replacing any
  /// location already saved there.
  Future<void> _pickHomeOrWork(String slotType) async {
    final result = await context.push<Map<String, dynamic>>(
      '/home/map-picker?type=drop',
    );
    if (result != null && mounted) {
      final String addr = result['address'] ?? '';
      final double lat = (result['lat'] as num?)?.toDouble() ?? 0;
      final double lng = (result['lng'] as num?)?.toDouble() ?? 0;
      if (addr.isNotEmpty && lat != 0 && lng != 0) {
        await ref
            .read(savedPlacesProvider.notifier)
            .saveHomeOrWork(
              type: slotType,
              address: addr,
              lat: lat,
              lng: lng,
            );
        if (mounted) {
          SnackbarUtils.info(
            context,
            '${slotType.toLowerCase() == 'home' ? 'Home' : 'Work'} location saved!',
          );
        }
      }
    }
  }

  Future<void> _handleHomeWorkTap(
    String slotType,
    SavedAddressModel? saved,
  ) async {
    if (saved == null) {
      await _pickHomeOrWork(slotType);
    } else {
      // Pickup is where the rider is. When that is unknown it used to be
      // set to Indore, so a Home/Work tap from Bengaluru with location off
      // booked from Indore. Ask for location, and failing that let the rider
      // point at their pickup on the map.
      final pickupLoc = await _resolvePickupForShortcut();
      if (pickupLoc == null || !mounted) return;

      final dropLoc = BookingLocation(
        lat: saved.lat,
        lng: saved.lng,
        address: saved.address,
      );

      ref.read(bookingControllerProvider.notifier)
        ..setPickup(pickupLoc)
        ..setDrop(dropLoc);

      if (mounted) {
        context.push('/home/ride-types');
      }
    }
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'Good morning,';
    if (hour >= 12 && hour < 17) return 'Good afternoon,';
    if (hour >= 17 && hour < 22) return 'Good evening,';
    return 'Good night,';
  }

  Widget _buildOngoingRideCard(BuildContext context) {
    final ride = ref.watch(myActiveRideProvider).value;
    if (ride == null) return const SizedBox.shrink();

    const finished = {'completed', 'cancelled', 'canceled'};
    if (finished.contains(ride.liveStatus) || finished.contains(ride.status)) {
      return const SizedBox.shrink();
    }

    final isScheduled =
        ride.scheduledAt != null && ride.scheduledAt!.isAfter(DateTime.now());

    String statusTitle = 'ONGOING RIDE';
    IconData statusIcon = Icons.local_taxi_rounded;
    Color statusBadgeBg = AppColors.primary;
    Color statusTextColor = const Color(0xFF0D1B2A);

    if (isScheduled || ride.status == 'scheduled') {
      statusTitle = 'SCHEDULED RIDE';
      statusIcon = Icons.access_time_filled_rounded;
      statusBadgeBg = const Color(0xFF1E88E5);
      statusTextColor = Colors.white;
    } else if (ride.liveStatus == 'accepted') {
      statusTitle = 'DRIVER ON THE WAY';
      statusIcon = Icons.directions_car_filled_rounded;
    } else if (ride.liveStatus == 'arriving') {
      // Server: `arriving` = driver waiting at the pickup.
      statusTitle = 'DRIVER ARRIVED';
      statusIcon = Icons.where_to_vote_rounded;
      statusBadgeBg = const Color(0xFF10B981);
      statusTextColor = Colors.white;
    } else if (ride.liveStatus == 'arrived') {
      // Server: `arrived` = at the destination.
      statusTitle = 'REACHED DESTINATION';
      statusIcon = Icons.where_to_vote_rounded;
      statusBadgeBg = const Color(0xFF10B981);
      statusTextColor = Colors.white;
    } else if (ride.liveStatus == 'started' || ride.liveStatus == 'ongoing') {
      statusTitle = 'TRIP IN PROGRESS';
      statusIcon = Icons.navigation_rounded;
    }

    final fareText = ride.fare > 0
        ? '₹${ride.fare.toStringAsFixed(ride.fare.truncateToDouble() == ride.fare ? 0 : 2)}'
        : '';

    final pickupText = ride.pickupAddress.isNotEmpty
        ? ride.pickupAddress
        : 'Pickup location';
    final dropText = ride.dropAddress.isNotEmpty
        ? ride.dropAddress
        : 'Drop location';

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: GestureDetector(
        onTap: () async {
          // Searching rides reopen "Finding driver"; rides with a driver
          // reopen live tracking.
          final opened = await openActiveRide(context, ref, ride);
          if (!opened && context.mounted) {
            await context.push('/ride/tracking/${ride.rideId}');
          }
          if (context.mounted) ref.invalidate(myActiveRideProvider);
        },
        child: Container(
          decoration: BoxDecoration(
            color: context.txCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.primary, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.20),
                blurRadius: 16,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: statusBadgeBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(statusIcon, size: 14, color: statusTextColor),
                          const SizedBox(width: 5),
                          Flexible(child: Text(
                            statusTitle,
                            style: TextStyle(
                              color: statusTextColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.4,
                            ),
 maxLines: 1,
 overflow: TextOverflow.ellipsis,
)),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        if (fareText.isNotEmpty) ...[
                          Text(
                            fareText,
                            style: TextStyle(
                              color: context.txText,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(width: 8.w),
                        ],
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: context.txText.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.arrow_forward_ios_rounded,
                            color: context.txText,
                            size: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: context.txBorder),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Row(
                  children: [
                    Column(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Container(
                          width: 2,
                          height: 18,
                          color: context.txBorder,
                        ),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFFEF4444),
                            borderRadius: BorderRadius.all(Radius.circular(2)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pickupText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: context.txText,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            dropText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFB0BEC5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    final displayName = (user?.name != null && user!.name.isNotEmpty)
        ? user.name.split(' ').first
        : 'there';

    // Shown under "Pickup location". This used to fall back to a fixed
    // "415, Gandhi Nagar, Bengaluru" while loading, on error and with location
    // off - so every rider without a fix was told they were in Gandhi Nagar.
    final addressAsync = ref.watch(currentAddressProvider);
    final locationOff = addressAsync.hasValue && addressAsync.value!.isEmpty;
    final pickupAddress = addressAsync.when(
      data: (addr) => addr.isNotEmpty ? addr : 'Location off - tap to turn on',
      loading: () => 'Finding your location...',
      error: (e, st) => 'Location unavailable - tap to retry',
    );

    final bgColor = context.txBg; // Pure Dark Navy Theme
    final cardBgColor = context.txCard; // Dark Navy Card

    // Taxi switched off by the admin (App Services): only their message, with
    // Food offered when it is still on.
    final taxiStatus = ref.watch(taxiServiceStatusProvider).asData?.value;
    if (taxiStatus != null && taxiStatus.isClosed) {
      final foodOpen =
          !(ref.watch(serviceStatusProvider).asData?.value.isClosed ?? false);
      return ServiceClosedScreen(
        serviceName: 'Rides & parcels',
        message: taxiStatus.reason,
        switchLabel: foodOpen ? 'Order food instead' : null,
        onSwitch: foodOpen ? () => TaxiSection.exitToFood?.call() : null,
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldExit = await showExitConfirmationDialog(context);
        if (shouldExit == true) {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          top: false,
          bottom: false,
          child: Stack(
            children: [
              SingleChildScrollView(
                controller: _scroll,
               // physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.only(bottom: 64.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- HERO: scooter banner, glass Food|Taxi tabs, search ---
                    TaxiHero(
                      topInset: MediaQuery.paddingOf(context).top,
                      pickupAddress: pickupAddress,
                      locationProblem: locationOff || addressAsync.hasError,
                      onLocationTap: locationOff || addressAsync.hasError
                          ? () => requestLocationAccess(context, ref)
                          : null,
                      avatarUrl: user?.profileImage,
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.w),
                      child: Transform.translate(
                        offset: Offset(0, -TaxiHero.pillOverlap),
                        child: const TaxiSearchPill(),
                      ),
                    ),
                    SizedBox(height: 14.h),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.w),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // --- 5. SERVICES / MODULES SECTION HEADER ---
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  'Our Services',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: context.txText,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () => context.push('/home/all-services'),
                                child: Row(
                                  children: [
                                    Text(
                                      'View all',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    SizedBox(width: 2.w),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      color: AppColors.primary,
                                      size: 18.r,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          SizedBox(height: 10.h),

                          // Dynamic Backend App Modules Grid (with fallbacks if empty)
                          _buildDynamicServicesGrid(),

                          SizedBox(height: 10.h),

                          // --- 3. QUICK SHORTCUT CARDS ROW (Work, Home, Saved 1:1 Matching Reference Design) ---
                          Builder(
                            builder: (context) {
                              final savedPlaces = ref.watch(
                                savedPlacesProvider,
                              );
                              final workPlace = savedPlaces.firstWhere(
                                (e) =>
                                    e.type.toLowerCase() == 'work' ||
                                    e.label.toLowerCase() == 'work',
                                orElse: () => const SavedAddressModel(
                                  id: '',
                                  label: 'Work',
                                  address: '',
                                  lat: 0,
                                  lng: 0,
                                  type: 'work',
                                ),
                              );
                              final homePlace = savedPlaces.firstWhere(
                                (e) =>
                                    e.type.toLowerCase() == 'home' ||
                                    e.label.toLowerCase() == 'home',
                                orElse: () => const SavedAddressModel(
                                  id: '',
                                  label: 'Home',
                                  address: '',
                                  lat: 0,
                                  lng: 0,
                                  type: 'home',
                                ),
                              );

                              return Row(
                                children: [
                                  // 1. Work Card
                                  _QuickShortcutCard(
                                    icon: Icons.apartment_rounded,
                                    iconColor: const Color(0xFF1E88E5),
                                    title: 'Work',
                                    subtitle: workPlace.address.isNotEmpty
                                        ? workPlace.address
                                        : 'Set location',
                                    // Unset -> drop a pin on the map and save it.
                                    // Set -> straight to picking a vehicle, with
                                    // pickup and drop already filled in.
                                    onTap: () => _handleHomeWorkTap(
                                      'work',
                                      workPlace.address.isEmpty
                                          ? null
                                          : workPlace,
                                    ),
                                    onEdit: workPlace.address.isEmpty
                                        ? null
                                        : () => _pickHomeOrWork('work'),
                                  ),
                                  SizedBox(width: 8.w),

                                  // 2. Home Card
                                  _QuickShortcutCard(
                                    icon: Icons.home_rounded,
                                    iconColor: const Color(0xFFEF4444),
                                    title: 'Home',
                                    subtitle: homePlace.address.isNotEmpty
                                        ? homePlace.address
                                        : 'Set location',
                                    onTap: () => _handleHomeWorkTap(
                                      'home',
                                      homePlace.address.isEmpty
                                          ? null
                                          : homePlace,
                                    ),
                                    onEdit: homePlace.address.isEmpty
                                        ? null
                                        : () => _pickHomeOrWork('home'),
                                  ),
                                  SizedBox(width: 8.w),

                                  // 3. Saved Card
                                  _QuickShortcutCard(
                                    icon: Icons.star_rounded,
                                    iconColor: const Color(0xFFFFB800),
                                    title: 'Saved',
                                    subtitle: 'Your places',
                                    onTap: () =>
                                        context.push('/home/saved-places'),
                                  ),
                                ],
                              );
                            },
                          ),

                          SizedBox(height: 12.h),

                          // --- 4. PROMO BANNER CAROUSEL ---
                          InkWell(
                            onTap: () => context.push('/search'),
                            borderRadius: BorderRadius.circular(16.r),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16.r),
                              child: _buildPromoBanner(),
                            ),
                          ),

                          SizedBox(height: 8.h),
                          _buildBannerDots(),
                          SizedBox(height: 14.h),

                          // --- 4b. ONGOING/SCHEDULED RIDE CARD ---
                          // Shrinks to nothing when there's no active ride —
                          // always in the tree so it appears the instant one
                          // starts, without a rebuild to insert it.
                          _buildOngoingRideCard(context),

                          SizedBox(height: 4.h),

                          // --- 6. WHAT DO YOU NEED TODAY? SECTION ---
                          Text(
                            'What do you need today?',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: context.txText,
                              letterSpacing: -0.3,
                            ),
                          ),

                          SizedBox(height: 10.h),

                          Row(
                            children: [
                              _buildNeedCard(
                                asset: 'assets/taxi/Ridenow.webp',
                                title: 'Ride Now',
                                subtitle: 'Quick & comfortable rides anytime',
                                onTap: () => context.push('/search'),
                              ),
                              SizedBox(width: 10.w),
                              _buildNeedCard(
                                asset: 'assets/taxi/Delivery.webp',
                                title: 'Delivery',
                                subtitle: 'Send anything anywhere',
                                onTap: () => context.push('/delivery/vehicle'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    SizedBox(height: 18.h),

                    // --- 7. BOTTOM BRAND BANNER ARTWORK (#GoAzanto Made for India) ---
                    _buildBottomBanner(),
                  ],
                ),
              ),

              // --- PINNED HEADER (appears after the hero scrolls away) ---
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  ignoring: !_stuck,
                  child: AnimatedSlide(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    offset: _stuck ? Offset.zero : const Offset(0, -1.2),
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 180),
                      opacity: _stuck ? 1 : 0,
                      child: TaxiStickyHeader(
                        topInset: MediaQuery.paddingOf(context).top,
                      ),
                    ),
                  ),
                ),
              ),

              // --- BOTTOM NAVIGATION BAR ---
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AppBottomNavigationBar(currentIndex: 0),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Bottom brand artwork banner matching reference UI (#GoAzanto Made for India)
  Widget _buildBottomBanner() {
    return Image.asset(
      'assets/taxi/bottombanner.webp',
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
    );
  }

  /// Service cards from the backend's App Modules.
  Widget _buildDynamicServicesGrid() {
    final modulesAsync = ref.watch(appModulesProvider);

    return modulesAsync.when(
      data: (modules) {
        final activeModules = modules.where((m) => m.active).toList();
        if (activeModules.isNotEmpty) {
          return _servicesWrap([
            for (final module in activeModules)
              _buildServiceCard(
                icon: _buildModuleIcon(module),
                title: module.name,
                onTap: () {
                  if (module.name.toLowerCase().contains('bus') ||
                      module.serviceType.toLowerCase().contains('bus') ||
                      module.transportType.toLowerCase().contains('bus')) {
                    SnackbarUtils.info(context, 'Feature is Upcoming...');
                    return;
                  }
                  final route = _routeForModule(module);
                  final targetRoute =
                      route == '/search' ? '/home/search' : route;
                  // _routeForModule already appends its own query string
                  // for the ride/delivery cases (moduleId, title, ...) —
                  // appending another `?title=` on top of that produced a
                  // malformed double-`?` URL that silently corrupted
                  // whichever query param came after it.
                  final finalRoute = targetRoute.contains('?')
                      ? targetRoute
                      : '$targetRoute?title=${Uri.encodeComponent(module.name)}';
                  context.push(finalRoute, extra: module.name);
                },
              ),
          ]);
        }
        // Services are managed in Admin → App Modules: none active, none shown.
        return const SizedBox.shrink();
      },
      loading: () => SizedBox(height: 100.h),
      // Built-in list only when the backend can't be reached.
      error: (_, __) => _buildFallbackServicesGrid(),
    );
  }

  static String _routeForModule(AppModuleModel module) {
    final tt = module.transportType.toLowerCase();
    final st = module.serviceType.toLowerCase();
    if (tt == 'delivery' || st == 'delivery') {
      // Carried the same way as the ride flow below, so the vehicle picker
      // can narrow itself to what this module actually offers instead of
      // showing every delivery vehicle regardless of which tile was tapped.
      return '/delivery/vehicle?moduleId=${Uri.encodeComponent(module.id)}';
    }
    if (st == 'rental') return '/rental';

    // The module id rides along so the vehicle list can show only what this
    // module offers. Without it every module opened the same search screen and
    // the rider saw the whole catalog — an airport booking listed parcel
    // scooters.
    final query = <String>[
      'moduleId=${Uri.encodeComponent(module.id)}',
      'title=${Uri.encodeComponent(module.name)}',
      if (st == 'outstation') 'outstation=1',
    ].join('&');

    return '/home/search?$query';
  }

  Widget _buildModuleIcon(AppModuleModel module) {
    final tealColor = AppColors.primary;
    final iconUrl = module.mobileMenuIcon;
    final fallback =
        Icon(_fallbackIconForModule(module), size: 36.r, color: tealColor);

    if (iconUrl.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: iconUrl,
        width: 46.r,
        height: 46.r,
        fit: BoxFit.contain,
        placeholder: (context, url) => fallback,
        errorWidget: (context, url, error) => fallback,
      );
    }
    return fallback;
  }

  IconData _fallbackIconForModule(AppModuleModel module) {
    final lower = '${module.name} ${module.transportType} ${module.serviceType}'
        .toLowerCase();
    if (lower.contains('airport')) return Icons.flight_takeoff_rounded;
    if (lower.contains('city')) return Icons.apartment_rounded;
    if (lower.contains('parcel') || lower.contains('delivery'))
      return Icons.inventory_2_rounded;
    if (lower.contains('outstation')) return Icons.add_road_rounded;
    if (lower.contains('bus')) return Icons.directions_bus_rounded;
    if (lower.contains('bike')) return Icons.two_wheeler_rounded;
    return Icons.directions_car_rounded;
  }

  /// Built-in services, shown only when the backend can't be reached.
  Widget _buildFallbackServicesGrid() {
    final services = [
      _ServiceItemData(
        title: 'Azanto Airport',
        icon: Icons.flight_takeoff_rounded,
        onTap: () => context.push(
          '/home/search?title=Azanto%20Airport',
          extra: 'Azanto Airport',
        ),
      ),
      _ServiceItemData(
        title: 'Azanto City Ride',
        icon: Icons.apartment_rounded,
        onTap: () => context.push(
          '/home/search?title=Azanto%20City%20Ride',
          extra: 'Azanto City Ride',
        ),
      ),
      _ServiceItemData(
        title: 'Azanto Parcel',
        icon: Icons.inventory_2_rounded,
        onTap: () => context.push(
          '/delivery/vehicle?title=Azanto%20Parcel',
          extra: 'Azanto Parcel',
        ),
      ),
      _ServiceItemData(
        title: 'Azanto Outstation',
        icon: Icons.add_road_rounded,
        onTap: () => context.push(
          '/home/search?title=Azanto%20Outstation',
          extra: 'Azanto Outstation',
        ),
      ),
      _ServiceItemData(
        title: 'Azanto Bus',
        icon: Icons.directions_bus_rounded,
        onTap: () => SnackbarUtils.info(context, 'Feature is Upcoming...'),
      ),
    ];

    return _servicesWrap([
      for (final s in services)
        _buildServiceCard(
          icon: Icon(s.icon, size: 36.r, color: AppColors.primary),
          title: s.title,
          onTap: s.onTap,
        ),
    ]);
  }

  /// Service cards, four to a row.
  Widget _servicesWrap(List<Widget> cards) {
    final gap = 8.w;
    final width = (MediaQuery.sizeOf(context).width - 32.w - 3 * gap) / 4;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        for (final card in cards) SizedBox(width: width, child: card),
      ],
    );
  }

  Widget _buildServiceCard({
    required Widget icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: context.txCard,
        borderRadius: BorderRadius.circular(16.r),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16.r),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 4.w),
            child: Column(
              children: [
                Container(
                  width: 56.r,
                  height: 56.r,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14.r),
                  ),
                  child: icon,
                ),
                SizedBox(height: 6.h),
                Text(
                  title,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.txText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// "What do you need today?" card: artwork fills it, text sits top-left.
  Widget _buildNeedCard({
    required String asset,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16.r),
          child: SizedBox(
            height: 112.h,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  asset,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => ColoredBox(
                    color: AppColors.primary.withValues(alpha: 0.15),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 10.h,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF111827),
                              ),
                            ),
                          ),
                          SizedBox(width: 6.w),
                          Container(
                            width: 20.r,
                            height: 20.r,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              color: AppColors.primary,
                              size: 13.r,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 2.h),
                      SizedBox(
                        width: 112.w,
                        child: Text(
                          subtitle,
                          maxLines: 2,
                          style: const TextStyle(
                            fontSize: 10.5,
                            height: 1.25,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF4B5563),
                          ),
                        ),
                      ),
                    ],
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

class _ServiceItemData {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const _ServiceItemData({
    required this.title,
    required this.icon,
    required this.onTap,
  });
}

/// Quick Shortcut Card (Work, Home, Saved)
class _QuickShortcutCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  /// Changes the saved location. No pencil is shown when null.
  final VoidCallback? onEdit;

  const _QuickShortcutCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: const [
            BoxShadow(
              color: Color(0x12000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: context.txCard,
          borderRadius: BorderRadius.circular(16.r),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16.r),
            child: Container(
              height: 60.h,
              padding: EdgeInsets.symmetric(horizontal: 9.w),
              child: Row(
                children: [
                  Icon(icon, size: 24.r, color: iconColor),
                  SizedBox(width: 7.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: context.txText,
                            letterSpacing: -0.2,
                          ),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: context.txMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onEdit != null)
                    Semantics(
                      button: true,
                      label: 'Edit $title location',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onEdit,
                        child: SizedBox(
                          width: 22.w,
                          height: double.infinity,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Icon(
                              Icons.edit_outlined,
                              size: 16.r,
                              color: AppColors.primary,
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
      ),
    );
  }
}
