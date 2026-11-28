import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Secure-storage wrapper for the restaurant partner's session.
///
/// Everything here is cleared on logout except [hasSeenOnboarding] and
/// [hasSeenBatteryPrompt], which should persist across sessions on the same
/// device.
class TokenStorage {
  TokenStorage(this._storage);

  final FlutterSecureStorage _storage;

  static const _accessTokenKey = 'access_token';
  static const _refreshTokenKey = 'refresh_token';
  static const _restaurantIdKey = 'restaurant_id';
  static const _restaurantStatusKey = 'restaurant_status';
  static const _hasSeenOnboardingKey = 'has_seen_onboarding';
  static const _hasSeenBatteryPromptKey = 'has_seen_battery_prompt';

  // Private (app-only) copy of every value. The encrypted store can fail to
  // read on a cold start — and in a release build it could stop answering
  // altogether (its native worker dies on an Error it does not catch), which
  // held the app on the splash forever. Every secure call is therefore
  // bounded, and this copy answers when it does not.
  static const _backupPrefix = 'vendor_session_';
  static const _secureTimeout = Duration(seconds: 2);

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _write(_accessTokenKey, accessToken);
    await _write(_refreshTokenKey, refreshToken);
  }

  Future<String?> get accessToken => _read(_accessTokenKey);

  Future<String?> get refreshToken => _read(_refreshTokenKey);

  Future<void> _write(String key, String value) async {
    // Backup first: it is the one that always answers.
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_backupPrefix$key', value);
    } catch (_) {}
    try {
      await _storage.write(key: key, value: value).timeout(_secureTimeout);
    } catch (_) {
      // The private copy above still holds it.
    }
  }

  Future<String?> _read(String key) async {
    String? value;
    try {
      value = await _storage.read(key: key).timeout(_secureTimeout);
    } catch (_) {
      value = null;
    }
    if (value != null && value.isNotEmpty) return value;
    try {
      final prefs = await SharedPreferences.getInstance();
      // Another engine may have written it since this one started.
      await prefs.reload();
      final backup = prefs.getString('$_backupPrefix$key');
      if (backup != null && backup.isNotEmpty) {
        // Put it back where it belongs for the next read, without waiting.
        _storage
            .write(key: key, value: backup)
            .timeout(_secureTimeout)
            .catchError((_) {});
        return backup;
      }
    } catch (_) {}
    return value;
  }

  Future<void> _delete(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_backupPrefix$key');
    } catch (_) {}
    try {
      await _storage.delete(key: key).timeout(_secureTimeout);
    } catch (_) {}
  }

  Future<void> saveRestaurantSnapshot({
    required String id,
    required String status,
  }) async {
    await _write(_restaurantIdKey, id);
    await _write(_restaurantStatusKey, status);
  }

  Future<String?> get restaurantId => _read(_restaurantIdKey);

  Future<String?> get restaurantStatus => _read(_restaurantStatusKey);

  Future<void> setHasSeenOnboarding() => _write(_hasSeenOnboardingKey, 'true');

  Future<bool> get hasSeenOnboarding async =>
      (await _read(_hasSeenOnboardingKey)) == 'true';

  Future<void> setHasSeenBatteryPrompt() =>
      _write(_hasSeenBatteryPromptKey, 'true');

  Future<bool> get hasSeenBatteryPrompt async =>
      (await _read(_hasSeenBatteryPromptKey)) == 'true';

  Future<void> clear() async {
    for (final key in [
      _accessTokenKey,
      _refreshTokenKey,
      _restaurantIdKey,
      _restaurantStatusKey,
    ]) {
      await _delete(key);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('vendor_cached_restaurant');
    } catch (_) {}
  }
}
