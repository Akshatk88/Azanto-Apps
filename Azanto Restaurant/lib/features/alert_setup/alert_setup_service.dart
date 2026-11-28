import 'dart:io';

import 'package:flutter/services.dart';

/// What this phone allows for new-order alerts, read from Android.
class AlertSetupStatus {
  const AlertSetupStatus(this._raw);

  final Map<dynamic, dynamic> _raw;

  bool _flag(String key) => _raw[key] == true;

  String get manufacturer => (_raw['manufacturer'] ?? '').toString();
  String get model => (_raw['model'] ?? '').toString();

  bool get notifications => _flag('notifications');
  bool get overlay => _flag('overlay');
  bool get fullScreen => _flag('fullScreen');
  bool get battery => _flag('battery');
  bool get background => _flag('background');

  /// This phone has its own Autostart screen, which Android cannot report on.
  bool get hasAutostart => _flag('hasAutostart');
  bool get isXiaomi =>
      const ['xiaomi', 'redmi', 'poco'].any(manufacturer.contains);

  /// Everything Android can check is allowed.
  bool get allGranted =>
      notifications && overlay && fullScreen && battery && background;
}

/// Native side of the "Order alert setup" screen.
class AlertSetupService {
  const AlertSetupService._();

  static const _channel = MethodChannel('app.foodrestaurant/new_order_action');

  static Future<AlertSetupStatus?> status() async {
    if (!Platform.isAndroid) return null;
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>('alertSetupStatus');
      return raw == null ? null : AlertSetupStatus(raw);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> open(String which) async {
    try {
      return await _channel.invokeMethod<bool>('openAlertSetting', {'which': which}) ?? false;
    } catch (_) {
      return false;
    }
  }
}
