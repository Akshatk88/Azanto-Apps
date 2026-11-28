import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:azanto_vendor/config/constants/app_constants.dart';
import 'package:azanto_vendor/core/network/api_exception.dart';
import 'package:azanto_vendor/core/providers/core_providers.dart';
import 'package:azanto_vendor/core/storage/token_storage.dart';

/// Broadcasts when the session is force-terminated (refresh token invalid).
/// The auth controller listens to this and resets to the logged-out state;
/// the router picks that up and redirects to /login.
class AuthSessionNotifier extends ChangeNotifier {
  void notifySessionExpired() => notifyListeners();
}

final authSessionProvider = Provider<AuthSessionNotifier>((ref) {
  return AuthSessionNotifier();
});

final dioProvider = Provider<Dio>((ref) {
  final tokenStorage = ref.watch(tokenStorageProvider);
  final session = ref.watch(authSessionProvider);

  final dio = Dio(
    BaseOptions(
      baseUrl: AppConstants.baseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 20),
      sendTimeout: const Duration(seconds: 30),
      contentType: 'application/json',
    ),
  );

  // Separate, interceptor-free client for the refresh call itself, so a
  // failed refresh can't recursively trigger another refresh attempt.
  final refreshDio = Dio(BaseOptions(baseUrl: AppConstants.baseUrl));

  var isRefreshing = false;
  // Set when the server itself rejected the refresh token (not a network
  // failure); only then is the stored session thrown away.
  var lastRefreshRejected = false;
  var refreshWaiters = <Completer<bool>>[];

  Future<bool> refreshTokens(TokenStorage storage) async {
    if (isRefreshing) {
      final completer = Completer<bool>();
      refreshWaiters.add(completer);
      return completer.future;
    }
    isRefreshing = true;
    var didRefresh = false;
    try {
      final refreshToken = await storage.refreshToken;
      if (refreshToken == null || refreshToken.isEmpty) {
        return false;
      }
      final response = await refreshDio.post(
        '/food/auth/refresh-token',
        data: {'refreshToken': refreshToken},
      );
      final body = response.data;
      final payload = (body is Map && body['data'] != null)
          ? body['data']
          : body;
      final newAccess = payload?['accessToken'] as String?;
      // The Azanto server returns the same refresh token (it does not rotate
      // it), so keep the stored one when the reply leaves it out.
      final newRefresh = (payload?['refreshToken'] as String?) ?? refreshToken;
      if (newAccess == null) {
        return false;
      }
      await storage.saveTokens(
        accessToken: newAccess,
        refreshToken: newRefresh,
      );
      didRefresh = true;
      return true;
    } on DioException catch (e) {
      // Only the server saying the refresh token is no longer valid ends the
      // session. A dropped connection, a timeout or a 5xx while the server
      // restarts used to log the restaurant out too — and with a 15-minute
      // access token that happened over and over during a normal day.
      final code = e.response?.statusCode;
      if (code == 400 || code == 401 || code == 403) {
        lastRefreshRejected = true;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      isRefreshing = false;
      final waiters = refreshWaiters;
      refreshWaiters = <Completer<bool>>[];
      for (final waiter in waiters) {
        if (!waiter.isCompleted) waiter.complete(didRefresh);
      }
    }
  }

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await tokenStorage.accessToken;
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onResponse: (response, handler) {
        final body = response.data;
        if (body is Map && body.containsKey('success')) {
          if (body['success'] == true) {
            response.data = body['data'];
            handler.next(response);
            return;
          }
          handler.reject(
            DioException(
              requestOptions: response.requestOptions,
              response: response,
              type: DioExceptionType.badResponse,
              error: ApiException(
                body['message']?.toString() ?? 'Something went wrong',
                statusCode: response.statusCode,
                data: body,
              ),
            ),
          );
          return;
        }
        handler.next(response);
      },
      onError: (error, handler) async {
        final statusCode = error.response?.statusCode;
        final path = error.requestOptions.path;
        final isAuthEndpoint =
            path.contains('/auth/restaurant/') ||
            path.contains('/auth/refresh-token') ||
            path.contains('/restaurant/register');

        if (statusCode == 401 && !isAuthEndpoint) {
          lastRefreshRejected = false;
          final refreshed = await refreshTokens(tokenStorage);
          if (refreshed) {
            try {
              final token = await tokenStorage.accessToken;
              final retryOptions = error.requestOptions;
              retryOptions.headers['Authorization'] = 'Bearer $token';
              final response = await dio.fetch(retryOptions);
              handler.resolve(response);
              return;
            } catch (_) {
              // fall through to structured error below
            }
          } else if (lastRefreshRejected) {
            await tokenStorage.clear();
            session.notifySessionExpired();
          }
          // Otherwise the refresh only failed to reach the server: keep the
          // session, and the next request tries again.
        }

        final apiException = error.error is ApiException
            ? error.error as ApiException
            : ApiException(
                _extractMessage(error),
                statusCode: statusCode,
                data: error.response?.data,
              );
        handler.next(error.copyWith(error: apiException));
      },
    ),
  );

  return dio;
});

String _extractMessage(DioException error) {
  final data = error.response?.data;
  if (data is Map && data['message'] != null) {
    return data['message'].toString();
  }
  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return 'Connection timed out. Please check your internet and try again.';
    case DioExceptionType.connectionError:
      return 'No internet connection. Please try again.';
    default:
      return error.message ?? 'Something went wrong';
  }
}
