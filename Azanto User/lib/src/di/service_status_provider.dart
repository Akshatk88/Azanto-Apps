import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../presentation/home/viewmodels/user_location_provider.dart';
import 'network_providers.dart';

/// Whether the admin has switched a service (Food, Taxi) off where the
/// customer is, and the message they chose for it.
///
/// Comes from the admin panel's App Services page, published at
/// `GET /platform/app-services?lat=&lng=` (public). A service is switched off
/// either everywhere or per zone, so the customer's delivery point is sent.
class ServiceStatus {
  const ServiceStatus({required this.isClosed, this.reason});

  static const open = ServiceStatus(isClosed: false);

  final bool isClosed;

  /// The admin's message, or null when none was given.
  final String? reason;
}

/// Every service's state at the customer's location, keyed by `food`, `taxi`.
///
/// Re-checked every minute, so a switch flipped in the panel reaches an open
/// app without a restart (the server caches its answer for 30 s).
final appServicesProvider =
    FutureProvider<Map<String, ServiceStatus>>((ref) async {
  final refresh = Timer(const Duration(seconds: 60), ref.invalidateSelf);
  ref.onDispose(refresh.cancel);

  try {
    ref.watch(deliveryPointProvider);
    await UserLocation.current();
    final point = UserLocation.discoveryPoint;

    final json = await ref.read(apiClientProvider).get<Map<String, dynamic>>(
          '/platform/app-services',
          query: point == null ? null : {'lat': point.lat, 'lng': point.lng},
          auth: false,
        );

    final out = <String, ServiceStatus>{};
    final list = json['services'];
    if (list is List) {
      for (final s in list.whereType<Map>()) {
        final key = s['key']?.toString();
        if (key == null || key.isEmpty) continue;
        final message = s['disabledMessage']?.toString().trim() ?? '';
        final reason = s['reason']?.toString() ?? '';
        // Switched off by the admin — not merely outside every zone, which the
        // Home screen's own "coming soon to your area" state covers.
        final closed = s['visible'] == false &&
            (message.isNotEmpty || reason.startsWith('disabled'));
        out[key] = ServiceStatus(
          isClosed: closed,
          reason: message.isEmpty ? null : message,
        );
      }
    }
    return out;
  } catch (_) {
    // Settings unreachable: never block the app on a guess.
    return const {};
  }
});

/// Food (the Home tab).
final serviceStatusProvider = FutureProvider<ServiceStatus>((ref) async {
  final all = await ref.watch(appServicesProvider.future);
  return all['food'] ?? ServiceStatus.open;
});

/// Taxi, rides and parcels.
final taxiServiceStatusProvider = FutureProvider<ServiceStatus>((ref) async {
  final all = await ref.watch(appServicesProvider.future);
  return all['taxi'] ?? ServiceStatus.open;
});
