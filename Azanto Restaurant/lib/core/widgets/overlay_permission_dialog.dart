import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:azanto_vendor/config/theme/app_colors.dart';

/// Asks for the full-screen alert on Android 14+, without which a new order only
/// shows a banner on a locked phone instead of taking over the screen.
class FullScreenAlertPermission {
  const FullScreenAlertPermission._();

  static const _channel = MethodChannel('app.foodrestaurant/new_order_action');

  static Future<void> askIfNeeded(BuildContext context) async {
    if (!Platform.isAndroid) return;
    try {
      final needed =
          await _channel.invokeMethod<bool>('needsFullScreenPermission') ?? false;
      if (!needed || !context.mounted) return;
      final allow = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Show orders on lock screen'),
          content: const Text(
            'Allow full-screen alerts so a new order wakes your phone and rings '
            'even when it is locked.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Not now'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Allow'),
            ),
          ],
        ),
      );
      if (allow == true) await _channel.invokeMethod('openFullScreenSettings');
    } catch (_) {
      // Best-effort: the normal notification still alerts the restaurant.
    }
  }
}

/// Asks for "Display over other apps", which lets the new-order card appear on top
/// of whatever the restaurant has open instead of only as a notification.
class OverlayPermissionDialog extends StatelessWidget {
  const OverlayPermissionDialog({super.key});

  /// Whether the prompt is worth showing at all on this device.
  static Future<bool> isNeeded() async {
    if (!Platform.isAndroid) return false;
    try {
      return !(await Permission.systemAlertWindow.isGranted);
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: Color(0xFFFEECF4),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.picture_in_picture_alt_rounded,
                size: 32,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Show orders on top',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Allow "Display over other apps" so a new order pops up with '
              'Accept and Reject on top of any screen, even when the app is '
              'in the background.',
              style: TextStyle(
                fontSize: 14,
                color: Colors.black54,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: Colors.grey.shade300,
                          width: 1.5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        backgroundColor: Colors.white,
                      ),
                      child: const Text(
                        'Not now',
                        style: TextStyle(
                          color: Colors.black87,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.of(context).pop();
                        try {
                          await Permission.systemAlertWindow.request();
                        } catch (_) {
                          // Settings screen unavailable; the notification still works.
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Allow',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
