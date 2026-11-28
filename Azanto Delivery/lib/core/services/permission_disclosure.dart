import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../router/app_router.dart';

/// Every runtime permission / special access the app asks for.
enum DisclosureKind {
  notifications,
  location,
  backgroundLocation,
  overlay,
  fullScreen,
  battery,
}

class _DisclosureCopy {
  const _DisclosureCopy({
    required this.icon,
    required this.title,
    required this.body,
    required this.accept,
  });

  final IconData icon;
  final String title;
  final String body;
  final String accept;
}

/// Google Play "Prominent Disclosure and Consent" dialog.
///
/// Play requires that EVERY runtime permission request and in-app consent is
/// IMMEDIATELY preceded by an in-app disclosure that:
///  - is shown in the normal flow of the app (not only in a privacy policy),
///  - says what data is accessed/collected and how it is used,
///  - for background location, says it is collected when the app is closed
///    or not in use,
///  - requires an affirmative user action (the accept button) before the
///    system dialog is shown. Dismissing it must NOT lead to the request.
///
/// Callers must call [show] right before the platform request and only make the
/// request when it returns true.
class PermissionDisclosure {
  static bool _showing = false;

  static const _declinedPrefix = 'disclosure_declined_';

  static const Map<DisclosureKind, _DisclosureCopy> _copy = {
    DisclosureKind.notifications: _DisclosureCopy(
      icon: Icons.notifications_active_outlined,
      title: 'Allow notifications',
      body: 'Azanto Delivery uses notifications to alert you about new '
          'delivery order offers, order status changes and your earnings.\n\n'
          'Without notifications you will not be told when a new order is '
          'assigned to you.\n\n'
          'On the next screen Android will ask you to allow notifications.',
      accept: 'Continue',
    ),
    DisclosureKind.location: _DisclosureCopy(
      icon: Icons.location_on_outlined,
      title: 'Location access',
      body: 'Azanto Delivery collects location data to enable live order '
          'assignment, delivery tracking and distance-based earnings, even '
          'when the app is closed or not in use, while you are online for '
          'deliveries.\n\n'
          'Your location is used to:\n'
          '• Show you as available and assign nearby delivery orders\n'
          '• Let customers and stores track your live delivery\n'
          '• Calculate delivery distance and earnings\n\n'
          'Location is collected only while you are online. It is not used '
          'for advertising and is not sold to third parties. You can go '
          'offline at any time to stop location collection.\n\n'
          'On the next screen Android will ask for location permission.',
      accept: 'Agree & continue',
    ),
    DisclosureKind.backgroundLocation: _DisclosureCopy(
      icon: Icons.my_location_outlined,
      title: 'Background location',
      body: 'Azanto Delivery collects location data to enable live order '
          'assignment and delivery tracking even when the app is closed or '
          'not in use, while you are online for deliveries.\n\n'
          'This lets dispatch offer you nearby orders and lets customers '
          'track their delivery while your screen is off or you are using '
          'navigation.\n\n'
          'Location is not collected while you are offline, is not used for '
          'advertising and is not sold.\n\n'
          'On the next screen, choose "Allow all the time".',
      accept: 'Agree & continue',
    ),
    DisclosureKind.overlay: _DisclosureCopy(
      icon: Icons.picture_in_picture_alt_outlined,
      title: 'Display over other apps',
      body: 'Azanto Delivery uses the "Display over other apps" permission to '
          'show an incoming order card on top of other apps (for example '
          'while you are using maps), so you can accept or reject an order '
          'without opening the app.\n\n'
          'The card shows only order details (pickup, drop and earnings). '
          'No data from other apps is read or collected.\n\n'
          'On the next screen, turn on "Allow display over other apps" for '
          'Azanto Delivery.',
      accept: 'Continue',
    ),
    DisclosureKind.fullScreen: _DisclosureCopy(
      icon: Icons.fullscreen,
      title: 'Full-screen order alerts',
      body: 'Azanto Delivery uses full-screen notifications to show a new '
          'order offer over the lock screen and wake the display, like an '
          'incoming call, so time-sensitive orders are not missed.\n\n'
          'It is used only for new order offers. No personal data is '
          'collected through this permission.\n\n'
          'On the next screen, allow full-screen notifications for Azanto '
          'Delivery.',
      accept: 'Continue',
    ),
    DisclosureKind.battery: _DisclosureCopy(
      icon: Icons.battery_charging_full_outlined,
      title: 'Unrestricted battery usage',
      body: 'Azanto Delivery asks to be excluded from battery optimisation so '
          'Android does not pause the app while you are online. Otherwise '
          'order alerts and live delivery tracking stop when your screen is '
          'off.\n\n'
          'No personal data is collected through this setting.\n\n'
          'On the next screen, choose "Allow".',
      accept: 'Continue',
    ),
  };

  /// Shows the disclosure for [kind] and returns true only if the user taps
  /// the accept button.
  ///
  /// When [automatic] is true (an ask the user did not trigger, e.g. at app
  /// start), the disclosure is skipped after the user has declined it once, so
  /// they are not nagged on every launch. They can still grant it from the
  /// Delivery readiness screen.
  static Future<bool> show(
    DisclosureKind kind, {
    bool automatic = false,
  }) async {
    if (automatic && await _wasDeclined(kind)) return false;

    final context = await _waitForContext();
    if (context == null || !context.mounted || _showing) return false;

    final copy = _copy[kind]!;
    _showing = true;
    bool accepted;
    try {
      accepted = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            useRootNavigator: true,
            builder: (ctx) => PopScope(
              canPop: false,
              child: AlertDialog(
                icon: Icon(copy.icon, size: 40),
                title: Text(copy.title, textAlign: TextAlign.center),
                content: SingleChildScrollView(child: Text(copy.body)),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('No thanks'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: Text(copy.accept),
                  ),
                ],
              ),
            ),
          ) ??
          false;
    } finally {
      _showing = false;
    }

    await _setDeclined(kind, !accepted);
    return accepted;
  }

  /// At cold start the request runs before the router has built its first
  /// page; wait for the navigator rather than silently skipping the dialog.
  static Future<BuildContext?> _waitForContext() async {
    for (var i = 0; i < 50; i++) {
      final ctx = rootNavigatorKey.currentContext;
      if (ctx != null) return ctx;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return rootNavigatorKey.currentContext;
  }

  static Future<bool> _wasDeclined(DisclosureKind kind) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool('$_declinedPrefix${kind.name}') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _setDeclined(DisclosureKind kind, bool declined) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('$_declinedPrefix${kind.name}', declined);
    } catch (_) {}
  }
}
