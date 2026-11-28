import '../../../core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/update_service.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/application/auth_state.dart';
import '../../ride/application/ride_resume.dart';
import '../../../taxi_section.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    UpdateService.checkForUpdate();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  /// No splash in Azanto: this is only a blank hand-off while the shared
  /// session is checked, then it goes straight to taxi home.
  Future<void> _bootstrap() async {
    final auth = ref.read(authControllerProvider.notifier);
    if (ref.read(authControllerProvider).status != AuthStatus.authenticated) {
      await auth.bootstrap();
    }
    if (!mounted) return;
    // One Azanto login: a signed-out rider goes to the shared login screen.
    if (ref.read(authControllerProvider).status != AuthStatus.authenticated) {
      TaxiSection.openLogin?.call();
      return;
    }
    // A ride that is still searching or in progress must survive closing the
    // app: it lives on the server, so pick it back up before showing Home.
    final active = await fetchActiveRide(ref);
    if (!mounted) return;
    context.go('/home');
    if (active != null && rideResumeTarget(active) != RideResumeTarget.none) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      if (!mounted) return;
      await openActiveRide(context, ref, active);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
    );
  }
}
