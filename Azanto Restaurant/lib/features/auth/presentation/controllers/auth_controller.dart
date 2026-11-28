import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:azanto_vendor/core/network/api_exception.dart';
import 'package:azanto_vendor/core/network/dio_client.dart';
import 'package:azanto_vendor/core/providers/core_providers.dart';
import 'package:azanto_vendor/core/providers/session_reset.dart';
import 'package:azanto_vendor/core/services/fcm_service.dart';
import 'package:azanto_vendor/features/auth/data/auth_api.dart';
import 'package:azanto_vendor/features/auth/domain/restaurant_model.dart';
import 'package:azanto_vendor/features/auth/presentation/controllers/auth_state.dart';

const _pendingApprovalDefaultMessage =
    'Your restaurant registration is pending approval.';
const _rejectedDefaultMessage =
    'Your restaurant registration has been rejected. Please contact support.';

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    // A refresh-token failure anywhere in the app forces the session back
    // to logged-out so the router redirects to /login. authSessionProvider
    // is a plain singleton ChangeNotifier (Riverpod 3 dropped
    // ChangeNotifierProvider), so we subscribe to it directly.
    final session = ref.watch(authSessionProvider);
    session.addListener(_onSessionExpired);
    ref.onDispose(() => session.removeListener(_onSessionExpired));
    return const AuthInitial();
  }

  void _onSessionExpired() {
    resetSessionScopedProviders(ref);
    state = const AuthLoggedOut();
  }

  AuthApi get _api => ref.read(authApiProvider);

  /// Called once at app start (from the splash screen) to resolve whether a
  /// stored session is still valid.
  Future<void> checkSession() async {
    final tokenStorage = ref.read(tokenStorageProvider);
    final token = await tokenStorage.accessToken;
    if (token == null || token.isEmpty) {
      state = const AuthLoggedOut();
      return;
    }
    final cached = await _cachedRestaurant();
    if (cached != null && cached.isApproved) {
      unawaited(ref.read(fcmServiceProvider).initForegroundHandling());
      state = AuthAuthenticated(cached);
      unawaited(_refreshInBackground());
      return;
    }
    // Any failure here used to wipe the session — so opening the app with
    // weak network logged the restaurant out. Only a real auth rejection
    // (the token is gone and could not be refreshed) does that now; anything
    // else is retried with growing gaps while the splash stays up.
    var delay = const Duration(seconds: 2);
    for (var attempt = 0; ; attempt++) {
      try {
        await _loadCurrentRestaurantAndSetState();
        return;
      } catch (e) {
        final stillHasToken =
            ((await tokenStorage.accessToken) ?? '').isNotEmpty;
        final code = e is ApiException
            ? e.statusCode
            : (e is DioException
                ? (e.response?.statusCode ??
                    (e.error is ApiException ? (e.error as ApiException).statusCode : null))
                : null);
        // 4xx is the server's answer about this account; no answer (network)
        // or a 5xx is worth waiting out.
        // A 401 with the token still stored means the refresh could not reach
        // the server (a rejected refresh clears the storage): retry that too.
        final isClientError =
            code != null && code >= 400 && code < 500 && code != 401;
        if (!stillHasToken || isClientError) {
          await tokenStorage.clear();
          state = const AuthLoggedOut();
          return;
        }
        if (state is! AuthInitial) return;
        // No answer after a few tries (no network): stop holding the splash.
        // The saved login is kept, so the next open signs straight in.
        if (attempt >= 2) {
          state = const AuthLoggedOut();
          return;
        }
        await Future<void>.delayed(delay);
        if (delay < const Duration(seconds: 15)) delay *= 2;
      }
    }
  }

  Future<void> requestOtp(String phone) async {
    await _api.requestOtp(phone);
    state = AuthOtpSent(phone);
  }

  Future<void> verifyOtp({required String phone, required String otp}) =>
      _login(
        phone: phone,
        call: (fcmToken) =>
            _api.verifyOtp(phone: phone, otp: otp, fcmToken: fcmToken),
      );

  /// Firebase Phone Authentication: [idToken] is the Firebase ID token of the
  /// verified number. Everything after the call is the same as [verifyOtp].
  Future<void> firebaseLogin({
    required String phone,
    required String idToken,
  }) => _login(
    phone: phone,
    call: (fcmToken) => _api.firebaseLogin(idToken: idToken, fcmToken: fcmToken),
  );

  Future<void> _login({
    required String phone,
    required Future<Map<String, dynamic>> Function(String? fcmToken) call,
  }) async {
    // The push token rides along with the login when it is quick to get. On a
    // fresh release install Firebase can take many seconds to issue it, and
    // waiting kept the restaurant on the OTP screen; without it, the token is
    // saved separately once it arrives (initForegroundHandling below).
    String? fcmToken;
    try {
      fcmToken = await ref
          .read(fcmServiceProvider)
          .currentToken()
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      fcmToken = null;
    }

    Map<String, dynamic> result;
    try {
      result = await call(fcmToken);
    } on DioException catch (e) {
      final message = e.error is ApiException
          ? (e.error as ApiException).message
          : (e.message ?? 'OTP verification failed');
      final lower = message.toLowerCase();
      if (lower.contains('pending approval')) {
        state = AuthPendingApproval(message);
        return;
      }
      if (lower.contains('rejected')) {
        state = AuthRejected(message);
        return;
      }
      rethrow;
    }

    // A restaurant that exists but is not approved gets a 200 with
    // `pendingApproval: true` (no tokens). It used to fall through to the token
    // check below and fail as "Unexpected response" — after the server had
    // already used up the OTP, so the next try said "OTP not found".
    if (result['pendingApproval'] == true) {
      final message = result['message']?.toString() ?? '';
      if (result['isRejected'] == true) {
        state = AuthRejected(message.isNotEmpty ? message : _rejectedDefaultMessage);
      } else {
        state = AuthPendingApproval(
          message.isNotEmpty ? message : _pendingApprovalDefaultMessage,
        );
      }
      return;
    }

    if (result['needsRegistration'] == true) {
      final verifiedPhone = result['phone']?.toString();
      state = AuthNeedsRegistration(
        verifiedPhone != null && verifiedPhone.isNotEmpty ? verifiedPhone : phone,
      );
      return;
    }

    final accessToken = result['accessToken']?.toString();
    final refreshToken = result['refreshToken']?.toString();
    if (accessToken == null || refreshToken == null) {
      throw ApiException('Unexpected response from server. Please try again.');
    }
    await ref
        .read(tokenStorageProvider)
        .saveTokens(accessToken: accessToken, refreshToken: refreshToken);

    // Approved: this also starts push setup (permission prompt, token save
    // with retries) in the background. Those used to be awaited here, so the
    // login only finished after the permission dialog was answered and every
    // save retry had run.
    await _loadCurrentRestaurantAndSetState();
  }

  Future<void> refreshRestaurantProfile() =>
      _loadCurrentRestaurantAndSetState();

  static const _cachedProfileKey = 'vendor_cached_restaurant';

  /// The last profile the server returned, so a logged-in restaurant opens
  /// straight onto its orders instead of waiting on the network at the splash.
  Future<RestaurantModel?> _cachedRestaurant() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cachedProfileKey);
      if (raw == null || raw.isEmpty) return null;
      return RestaurantModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  /// Re-reads the profile after a cached open, without resetting the screens
  /// the restaurant is already using.
  Future<void> _refreshInBackground() async {
    var delay = const Duration(seconds: 3);
    for (var attempt = 0; attempt < 6; attempt++) {
      try {
        final json = await _api.getCurrentRestaurant();
        final raw = Map<String, dynamic>.from((json['restaurant'] ?? json) as Map);
        final restaurant = RestaurantModel.fromJson(raw);
        await _saveProfile(raw, restaurant);
        if (state is! AuthAuthenticated) return;
        if (restaurant.isApproved) {
          state = AuthAuthenticated(restaurant);
        } else if (restaurant.isRejected) {
          state = AuthRejected(
            restaurant.rejectionReason.isNotEmpty
                ? restaurant.rejectionReason
                : _rejectedDefaultMessage,
          );
        } else {
          state = const AuthPendingApproval(_pendingApprovalDefaultMessage);
        }
        return;
      } catch (_) {
        // A rejected login is handled by the session-expired listener; for
        // anything else keep the cached profile and try again shortly.
        if (state is! AuthAuthenticated) return;
        await Future<void>.delayed(delay);
        delay *= 2;
      }
    }
  }

  Future<void> _saveProfile(
    Map<String, dynamic> raw,
    RestaurantModel restaurant,
  ) async {
    await ref
        .read(tokenStorageProvider)
        .saveRestaurantSnapshot(id: restaurant.id, status: restaurant.status);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cachedProfileKey, jsonEncode(raw));
    } catch (_) {}
  }

  Future<void> _loadCurrentRestaurantAndSetState() async {
    final json = await _api.getCurrentRestaurant();
    final raw = Map<String, dynamic>.from((json['restaurant'] ?? json) as Map);
    final restaurant = RestaurantModel.fromJson(raw);

    await _saveProfile(raw, restaurant);

    if (restaurant.isApproved) {
      // A different restaurant may have been logged in during this same app
      // process — clear out anything it left cached before screens start
      // reading the new one.
      resetSessionScopedProviders(ref);
      // Push setup (permission, token save with retries) runs alongside —
      // waiting for it kept the splash up for many seconds.
      unawaited(ref.read(fcmServiceProvider).initForegroundHandling());
      state = AuthAuthenticated(restaurant);
    } else if (restaurant.isRejected) {
      state = AuthRejected(
        restaurant.rejectionReason.isNotEmpty
            ? restaurant.rejectionReason
            : _rejectedDefaultMessage,
      );
    } else {
      state = const AuthPendingApproval(_pendingApprovalDefaultMessage);
    }
  }

  Future<void> logout() async {
    final tokenStorage = ref.read(tokenStorageProvider);
    final refreshToken = await tokenStorage.refreshToken;
    try {
      await ref.read(fcmServiceProvider).removeTokenFromServer();
      await _api.logout(refreshToken: refreshToken);
    } catch (_) {
      // Best-effort — always clear local state regardless.
    }
    await tokenStorage.clear();
    resetSessionScopedProviders(ref);
    state = const AuthLoggedOut();
  }

  /// Deletes the account. Throws if the server refuses.
  ///
  /// The user is signed out ONLY after the server confirms the delete. This used
  /// to sign out in a `finally`, so a refused delete (e.g. the restaurant has
  /// order history, or the network dropped) still wiped the session: the account
  /// survived, the user believed it was gone, and the error never reached the
  /// screen. The push token is also left alone until then — removing it first
  /// would silence order alerts for an account that is in fact still live.
  Future<void> deleteAccount() async {
    await _api.deleteAccount();

    // Deleted: the server dropped the account's tokens with it.
    final tokenStorage = ref.read(tokenStorageProvider);
    await tokenStorage.clear();
    resetSessionScopedProviders(ref);
    state = const AuthLoggedOut();
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
