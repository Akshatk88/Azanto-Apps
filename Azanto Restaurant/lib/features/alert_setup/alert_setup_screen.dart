import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:azanto_vendor/config/theme/app_colors.dart';
import 'package:azanto_vendor/core/services/fcm_service.dart';
import 'package:azanto_vendor/features/alert_setup/alert_setup_service.dart';

/// Checklist of everything a phone must allow for a new order to ring and pop up
/// with the app closed. Phones differ here, so each one is checked on the phone
/// itself and fixed from this screen.
class AlertSetupScreen extends ConsumerStatefulWidget {
  const AlertSetupScreen({super.key});

  @override
  ConsumerState<AlertSetupScreen> createState() => _AlertSetupScreenState();
}

class _AlertSetupScreenState extends ConsumerState<AlertSetupScreen>
    with WidgetsBindingObserver {
  AlertSetupStatus? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    // Quietly re-register this phone for pushes while here.
    ref.read(fcmServiceProvider).saveTokenToServer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from a settings screen: show what changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final status = await AlertSetupService.status();
    if (mounted) setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return Scaffold(
      appBar: AppBar(title: const Text('Order alert setup')),
      body: status == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _summary(status),
                  const SizedBox(height: 16),
                  _row(
                    title: 'Notifications',
                    detail: 'Allow notifications, including "New order alerts".',
                    ok: status.notifications,
                    which: 'notifications',
                  ),
                  _row(
                    title: 'Display over other apps',
                    detail: 'Shows the new order with Accept and Reject on any screen.',
                    ok: status.overlay,
                    which: 'overlay',
                  ),
                  _row(
                    title: 'Full-screen alerts',
                    detail: 'Wakes a locked phone for a new order.',
                    ok: status.fullScreen,
                    which: 'fullScreen',
                  ),
                  _row(
                    title: 'Battery: Unrestricted',
                    detail: 'Stops the phone from blocking alerts to save battery.',
                    ok: status.battery,
                    which: 'battery',
                  ),
                  _row(
                    title: 'Background usage',
                    detail: 'Must be allowed for alerts while the app is closed.',
                    ok: status.background,
                    which: 'appDetails',
                  ),
                  if (status.hasAutostart)
                    _row(
                      title: 'Autostart',
                      detail: 'Turn on Autostart for Azanto Vendor. '
                          'This phone cannot report it, so please check.',
                      ok: null,
                      which: 'autostart',
                    ),
                  if (status.isXiaomi)
                    _row(
                      title: 'Pop-ups and lock screen (Xiaomi)',
                      detail: 'Allow "Display pop-up windows while running in the '
                          'background" and "Show on lock screen".',
                      ok: null,
                      which: 'miuiOther',
                    ),
                  const SizedBox(height: 12),
                  Text(
                    'Also keep the phone off silent for alarms: the order ring '
                    'plays at alarm volume.',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _summary(AlertSetupStatus status) {
    final ok = status.allGranted;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ok ? AppColors.successSoft : AppColors.primaryTint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            ok ? Icons.verified_rounded : Icons.warning_amber_rounded,
            color: ok ? AppColors.successDeep : AppColors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              ok
                  ? 'This phone is set up for new-order alerts.'
                  : 'Some settings are blocking new-order alerts on this '
                      '${status.model}. Fix the items marked red.',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  /// [ok] null means Android cannot tell, so the restaurant has to check.
  Widget _row({
    required String title,
    required String detail,
    required bool? ok,
    required String which,
  }) {
    final color = ok == null
        ? AppColors.warning
        : (ok ? AppColors.successDeep : AppColors.primary);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: color.withValues(alpha: 0.4)),
      ),
      child: ListTile(
        leading: Icon(
          ok == null
              ? Icons.help_outline_rounded
              : (ok ? Icons.check_circle_rounded : Icons.cancel_rounded),
          color: color,
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(detail),
        trailing: ok == true
            ? null
            : TextButton(
                onPressed: () => AlertSetupService.open(which),
                child: Text(ok == null ? 'Open' : 'Fix'),
              ),
      ),
    );
  }
}
