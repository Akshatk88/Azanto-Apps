import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:azanto_vendor/core/providers/core_providers.dart';
import 'package:azanto_vendor/core/services/update_service.dart';
import 'package:azanto_vendor/features/auth/presentation/controllers/auth_controller.dart';
import 'package:azanto_vendor/features/auth/presentation/controllers/auth_state.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();

    // Check app update — after the first screen, never in its way.
    Future<void>.delayed(const Duration(seconds: 3), UpdateService.checkForUpdate);

    // Hide status bar during splash
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: [SystemUiOverlay.bottom],
    );

    _startSplash();
  }

  Future<void> _startSplash() async {
    await Future.delayed(const Duration(milliseconds: 600));

    if (!mounted) return;

    await _resolveDestination();
  }

  Future<void> _resolveDestination() async {
    // Hard limit: whatever a plugin or the network does, the splash moves on.
    // A release build used to sit here forever when a native call never
    // answered.
    try {
      await ref
          .read(authControllerProvider.notifier)
          .checkSession()
          .timeout(const Duration(seconds: 12));
    } catch (_) {}

    if (!mounted) return;

    switch (ref.read(authControllerProvider)) {
      case AuthAuthenticated():
        context.go('/orders');

      case AuthPendingApproval(:final message):
        context.go(
          '/application-status',
          extra: {'status': 'pending', 'message': message},
        );

      case AuthRejected(:final message):
        context.go(
          '/application-status',
          extra: {'status': 'rejected', 'message': message},
        );

      default:
        var hasSeenOnboarding = true;
        try {
          hasSeenOnboarding = await ref
              .read(tokenStorageProvider)
              .hasSeenOnboarding
              .timeout(const Duration(seconds: 3));
        } catch (_) {}

        if (!mounted) return;

        context.go(hasSeenOnboarding ? '/login' : '/onboarding');
    }
  }

  @override
  void dispose() {
    // Restore system UI
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The logo's own background colour, so it blends into the whole screen.
      backgroundColor: const Color(0xFFE9056F),

      body: Stack(
        fit: StackFit.expand,
        children: [
          // =========================================================
          // CENTERED LOGO
          // =========================================================
          Center(
            child: FractionallySizedBox(
              widthFactor: 0.8,
              child: Image.asset('assets/image/logo.png'),
            ),
          ),

          // =========================================================
          // FIXED BOTTOM LOADING BAR
          // =========================================================
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SizedBox(
              height: 5,
              child: LinearProgressIndicator(
                minHeight: 5,
                backgroundColor: Colors.white.withValues(alpha: 0.3),
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
