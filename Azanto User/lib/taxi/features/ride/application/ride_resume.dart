import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/widgets.dart';

import '../../home/application/ride_search_controller.dart';
import '../data/models/ride_model.dart';
import 'ride_providers.dart';

/// Where an in-flight ride should be shown again.
enum RideResumeTarget { none, finding, tracking }

const _finished = {'completed', 'cancelled', 'canceled', 'failed', 'expired'};
const _trackingStatuses = {
  'accepted',
  'arriving',
  'arrived',
  'started',
  'ongoing',
  'in_progress',
};

/// Classifies a ride from the server. A ride that is still looking for a driver
/// resumes on the "Finding driver" screen; one with a driver resumes on live
/// tracking; finished and future-scheduled rides are left alone.
RideResumeTarget rideResumeTarget(RideModel ride) {
  final status = ride.status.toLowerCase();
  final live = ride.liveStatus.toLowerCase();
  if (_finished.contains(status) || _finished.contains(live)) {
    return RideResumeTarget.none;
  }
  final scheduled = status == 'scheduled' ||
      (ride.scheduledAt != null && ride.scheduledAt!.isAfter(DateTime.now()));
  if (scheduled) return RideResumeTarget.none;
  if (_trackingStatuses.contains(status) || _trackingStatuses.contains(live)) {
    return RideResumeTarget.tracking;
  }
  return RideResumeTarget.finding;
}

/// Reopens an in-flight ride exactly where the rider left it, so closing the
/// app mid-search or mid-trip never loses it: the ride lives on the server, the
/// app only has to pick it up again.
///
/// Returns true when it navigated.
Future<bool> openActiveRide(
  BuildContext context,
  WidgetRef ref,
  RideModel ride,
) async {
  final target = rideResumeTarget(ride);
  switch (target) {
    case RideResumeTarget.none:
      return false;
    case RideResumeTarget.tracking:
      context.push('/ride/tracking/${ride.rideId}');
      return true;
    case RideResumeTarget.finding:
      // Re-joins the ride room and restarts watching it, then shows the same
      // "Finding driver" screen as a fresh booking.
      ref.read(rideSearchControllerProvider.notifier).attachRide(ride);
      context.push('/home/finding-driver');
      return true;
  }
}

/// Reads the rider's active ride (if any) without throwing.
Future<RideModel?> fetchActiveRide(WidgetRef ref) async {
  try {
    return await ref
        .read(rideRepositoryProvider)
        .getMyActiveRide()
        .timeout(const Duration(seconds: 5));
  } catch (_) {
    return null;
  }
}
