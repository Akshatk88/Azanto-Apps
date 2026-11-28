import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../presentation/home/viewmodels/restaurant_list_viewmodel.dart';
import '../presentation/home/viewmodels/trending_viewmodel.dart';
import '../presentation/restaurant/viewmodels/restaurant_detail_viewmodel.dart';
import 'catalog_providers.dart';

/// Re-fetches every piece of catalog data the app keeps for the whole session
/// (restaurant list, trending, menus, restaurant / food lookups, add-ons).
///
/// These providers load once and otherwise keep their first answer until the
/// app is killed, so a change made in the admin panel (a new item image, name,
/// price) never reached a user who already had the app open. Calling this
/// makes the next read go back to the server.
void refreshCatalog(WidgetRef ref) {
  // Family providers: invalidating the family drops every cached entry, and
  // the ones still on screen re-fetch straight away.
  ref.invalidate(restaurantMenuProvider);
  ref.invalidate(restaurantByIdProvider);
  ref.invalidate(foodByIdProvider);
  ref.invalidate(restaurantAddonsProvider);

  // Home feed lists keep their items in notifier state; ask them to reload.
  unawaited(ref.read(restaurantListProvider.notifier).refresh());
  unawaited(ref.read(trendingViewModelProvider.notifier).load(isRefresh: true));
}
