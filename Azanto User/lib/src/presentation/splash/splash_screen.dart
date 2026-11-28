import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import 'package:azanto/src/core/services/update_service.dart';
import 'package:azanto/src/presentation/auth/viewmodels/auth_viewmodel.dart';
import 'package:azanto/src/presentation/home/viewmodels/zone_viewmodel.dart';
import 'package:azanto/src/presentation/navigation/route_names.dart';
import 'package:azanto/src/di/network_providers.dart';
import 'package:azanto/src/di/service_status_provider.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  static const _video = 'assets/images/splash.mp4';

  /// Shown only if the video cannot play on this phone.
  static const _artwork = AssetImage('assets/images/splash_bg.webp');

  /// Brand pink behind the video, so a phone whose shape differs from the
  /// video's shows colour, not black bars, at the edges.
  static const _brandColor = Color(0xFFCB0456);

  /// The splash never stays longer than this, whatever the video or the
  /// network does.
  static const _maxSplash = Duration(seconds: 5);

  /// The video is 5.46 s long; played a little faster it ends inside
  /// [_maxSplash] even after the time it takes to open.
  static const _playbackSpeed = 1.2;

  /// Used when the video cannot play.
  static const _fallbackSplash = Duration(milliseconds: 2000);

  VideoPlayerController? _controller;
  bool _videoReady = false;
  bool _videoFailed = false;
  bool _navigated = false;
  Timer? _hardStop;

  @override
  void initState() {
    super.initState();
    // Hide status bar during splash screen (keeps bottom nav bar if present)
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: [SystemUiOverlay.bottom]);
    // After the splash, never in its way.
    Future<void>.delayed(const Duration(seconds: 3), UpdateService.checkForUpdate);
    // Start the location + zone lookup while the splash plays.
    ref.read(zoneViewModelProvider);
    // And whether the admin has a service switched off here, so Home opens
    // straight on that message instead of flashing the listings first.
    ref.read(appServicesProvider);
    _hardStop = Timer(_maxSplash, _goNext);
    // Resolve the saved session while the video plays, so leaving the splash
    // does not add a wait of its own on top of the video.
    ref
        .read(authViewModelProvider.future)
        .then<void>((u) => _signedIn = u != null)
        .catchError((Object _) {});
    _startVideo();
  }

  /// The server's answer on the saved login, once it is in; null until then.
  bool? _signedIn;

  Future<void> _startVideo() async {
    final controller = VideoPlayerController.asset(
      _video,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _controller = controller;
    try {
      await controller.initialize().timeout(const Duration(seconds: 2));
      if (!mounted) return;
      await controller.setVolume(0);
      try {
        await controller.setPlaybackSpeed(_playbackSpeed);
      } catch (_) {}
      controller.addListener(_onVideoTick);
      setState(() => _videoReady = true);
      await controller.play();
    } catch (_) {
      // Some phones cannot decode the file (or it is slow to open): show the
      // still artwork instead and carry on.
      if (!mounted) return;
      setState(() => _videoFailed = true);
      Timer(_fallbackSplash, _goNext);
    }
  }

  void _onVideoTick() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.hasError) {
      _goNext();
      return;
    }
    final duration = c.value.duration;
    if (duration > Duration.zero &&
        c.value.position >= duration - const Duration(milliseconds: 150)) {
      _goNext();
    }
  }

  /// Signed-out customers land on login, not Home. Awaited (bounded): on a
  /// cold start the session restore is still in flight, and reading it now
  /// would report "signed out" for someone with a good saved session.
  Future<void> _goNext() async {
    if (_navigated || !mounted) return;
    _navigated = true;
    _hardStop?.cancel();
    // No waiting once the video is over. The server's answer is used when it
    // is already in; otherwise the login saved on the phone decides (a quick
    // local read), and the profile check finishes on Home.
    var signedIn = _signedIn;
    if (signedIn == null) {
      try {
        signedIn = await ref
            .read(tokenStorageProvider)
            .hasSession
            .timeout(const Duration(milliseconds: 800));
      } catch (_) {
        signedIn = false;
      }
    }
    if (!mounted) return;
    context.go(signedIn ? RouteNames.home : RouteNames.login);
  }

  @override
  void dispose() {
    _hardStop?.cancel();
    _controller?.removeListener(_onVideoTick);
    _controller?.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _brandColor,
      body: SizedBox.expand(child: _buildContent(context)),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (_videoFailed) {
      return const Image(image: _artwork, fit: BoxFit.fitWidth);
    }
    final c = _controller;
    if (!_videoReady || c == null || !c.value.isInitialized) {
      return const SizedBox.shrink();
    }
    final videoSize = c.value.size;
    if (videoSize.width <= 0 || videoSize.height <= 0) {
      return const SizedBox.shrink();
    }
    final screen = MediaQuery.sizeOf(context);
    final videoAspect = videoSize.width / videoSize.height;
    final screenAspect = screen.width / screen.height;
    // Fill the screen when the video's shape is close to the phone's (a
    // little is trimmed at the edges); when it is very different (a tall
    // phone, a tablet, a square video) show all of it on brand pink instead,
    // so nothing important is cut off.
    final ratio = videoAspect / screenAspect;
    final fit = (ratio > 0.8 && ratio < 1.25) ? BoxFit.cover : BoxFit.contain;
    return ClipRect(
      child: FittedBox(
        fit: fit,
        child: SizedBox(
          width: videoSize.width,
          height: videoSize.height,
          child: VideoPlayer(c),
        ),
      ),
    );
  }
}
