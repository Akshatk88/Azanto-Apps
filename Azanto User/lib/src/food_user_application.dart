import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:azanto/src/presentation/branding/app_colors.dart';
import 'package:azanto/src/presentation/branding/app_theme.dart';
import 'package:azanto/src/presentation/branding/theme_provider.dart';
import 'package:azanto/src/presentation/navigation/app_router.dart';
import 'package:permission_handler/permission_handler.dart';

import 'core/constants/app_constants.dart';
import 'di/catalog_refresh.dart';
import 'di/push_providers.dart';
import 'platform/notifications/push_service.dart';
import 'presentation/auth/viewmodels/auth_viewmodel.dart';
import 'presentation/navigation/home_first_back_button_dispatcher.dart';
import 'shared/theme/active_brand.dart';

class FoodUserApplication extends ConsumerStatefulWidget {
  const FoodUserApplication({super.key});

  @override
  ConsumerState<FoodUserApplication> createState() => _FoodUserApplicationState();
}

class _FoodUserApplicationState extends ConsumerState<FoodUserApplication> {
  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  final HomeFirstBackButtonDispatcher _backButtonDispatcher =
      HomeFirstBackButtonDispatcher();

  /// Pulls fresh catalog data (item images, names, prices) when the app comes
  /// back to the foreground, so admin-panel edits show without a restart.
  /// Short app switches (under [_refreshAfter]) skip it to avoid a reload
  /// flash every time the user glances at a notification.
  late final AppLifecycleListener _lifecycleListener;
  DateTime? _backgroundedAt;
  static const _refreshAfter = Duration(seconds: 30);

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onHide: () => _backgroundedAt = DateTime.now(),
      onShow: () {
        final since = _backgroundedAt;
        _backgroundedAt = null;
        if (since != null && DateTime.now().difference(since) >= _refreshAfter) {
          refreshCatalog(ref);
        }
      },
    );
    // Push listeners are wired once for the app's lifetime. Deep links are
    // handed to the router rather than the service touching navigation itself.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final pushService = ref.read(pushServiceProvider);
      await pushService.initialize(
        onDeepLink: _handleDeepLink,
        onPermanentlyDenied: _showPermissionExplanationDialog,
      );

      final user = ref.read(authViewModelProvider).value;
      await pushService.performAppStartCheck(
        isLoggedIn: user != null,
        user: user,
      );
    });
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  void _showPermissionExplanationDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Notifications Disabled'),
        content: const Text(
          'Notifications are required to receive real-time updates about your food orders (Order Accepted, Out for Delivery, Delivered, etc.). Please enable notifications in App Settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Later'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              openAppSettings();
            },
            child: const Text('Open Settings', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  /// Routes a food order push to the tracking screen. Taxi ride pushes are
  /// handled inside the Taxi section.
  Future<void> _handleDeepLink(PushDeepLink link) async {
    final orderId = link.trackableOrderId;
    if (!link.isOrderEvent || orderId == null || orderId.isEmpty) return;
    // Route is declared as /orders/track/:id — a path param, not a query.
    ref.read(routerProvider).push('/orders/track/$orderId');
  }

  @override
  Widget build(BuildContext context) {
    final goRouter = ref.watch(routerProvider);

    // Register the device against the account on login; unregister on logout so
    // the next user of the device is not targeted.
    ref.listen(authViewModelProvider, (previous, next) {
      final was = previous?.value?.id;
      final now = next.value?.id;
      if (was == now && now != null) return;
      final push = ref.read(pushServiceProvider);
      if (now != null) {
        push.registerToken(user: next.value);
      } else if (previous?.value != null && now == null) {
        push.unregisterToken();
      }
    });

    // Rebuilds MaterialApp — and therefore every screen under it — whenever the
    // active module or the picked palette changes, which is what makes the
    // shared screens recolour the instant the user flips Food <-> Quick.
    ref.watch(activeBrandProvider);

    return ScreenUtilInit(
      designSize: const Size(375, 812),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) => MaterialApp.router(
        // App-wide safety net: cap the system font scale so layouts built for
        // normal text never blow up on phones with "Largest" font, and keep
        // very small scales readable.
        builder: (context, routerChild) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: mq.textScaler.clamp(
                minScaleFactor: 0.85,
                maxScaleFactor: 1.2,
              ),
            ),
            // Newer Android draws apps behind the gesture / 3-button bar, and
            // any screen without its own bottom SafeArea had buttons hidden
            // under it. Reserved once here for every screen (the taxi section
            // too, which inherits this MediaQuery); the strip is painted in
            // the theme background so it reads as part of the app.
            child: ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: SafeArea(
                top: false,
                left: false,
                right: false,
                // SafeArea clears `padding` but not `viewPadding`, which some
                // sheets and bars add on their own; clear it too so nothing
                // leaves the gap twice.
                child: MediaQuery.removeViewPadding(
                  context: context,
                  removeBottom: true,
                  child: routerChild ?? const SizedBox.shrink(),
                ),
              ),
            ),
          );
        },
        title: AppConstants.title,
        scaffoldMessengerKey: _scaffoldMessengerKey,
        debugShowCheckedModeBanner: false,
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: ref.watch(themeProvider),
        // Unpacked instead of `routerConfig: goRouter` so a custom
        // backButtonDispatcher can be supplied — MaterialApp.router asserts
        // routerConfig and backButtonDispatcher are mutually exclusive.
        routeInformationProvider: goRouter.routeInformationProvider,
        routeInformationParser: goRouter.routeInformationParser,
        routerDelegate: goRouter.routerDelegate,
        backButtonDispatcher: _backButtonDispatcher,
      ),
    );
  }
}

