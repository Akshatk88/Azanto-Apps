import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Storage for the JWT pair.
///
/// Tokens live in Keychain / EncryptedSharedPrefs, with an app-private copy
/// behind them. In a release build the encrypted store could fail outright
/// (R8 had stripped parts of the Tink library it encrypts with): every read,
/// write and delete threw or never answered, so asking for an OTP showed
/// "Something went wrong" and sent the customer back to the number screen.
/// Every encrypted call is now bounded and never throws, and the private copy
/// answers when it does not. [clear] removes both.
class TokenStorage {
  static const _accessKey = 'auth_access_token';
  static const _refreshKey = 'auth_refresh_token';
  static const _backupPrefix = 'user_session_';
  static const _secureTimeout = Duration(seconds: 2);

  final FlutterSecureStorage _storage;

  TokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
              // Version 10 wipes the whole store on any unreadable entry by
              // default; a cold start racing the push engine then signed the
              // customer out.
              aOptions: AndroidOptions(resetOnError: false),
            );

  /// Cached in memory so the auth interceptor doesn't hit the keychain on
  /// every single request.
  String? _accessToken;
  String? _refreshToken;
  bool _loaded = false;

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _accessToken = await _read(_accessKey);
    _refreshToken = await _read(_refreshKey);
    _loaded = true;
  }

  Future<String?> get accessToken async {
    await _ensureLoaded();
    return _accessToken;
  }

  Future<String?> get refreshToken async {
    await _ensureLoaded();
    return _refreshToken;
  }

  Future<bool> get hasSession async => (await accessToken)?.isNotEmpty ?? false;

  Future<void> save({required String accessToken, required String refreshToken}) async {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    _loaded = true;
    await _write(_accessKey, accessToken);
    await _write(_refreshKey, refreshToken);
  }

  Future<void> clear() async {
    _accessToken = null;
    _refreshToken = null;
    _loaded = true;
    await _delete(_accessKey);
    await _delete(_refreshKey);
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
      await prefs.reload();
      final backup = prefs.getString('$_backupPrefix$key');
      if (backup != null && backup.isNotEmpty) return backup;
    } catch (_) {}
    return value;
  }

  Future<void> _write(String key, String value) async {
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

  Future<void> _delete(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_backupPrefix$key');
    } catch (_) {}
    try {
      await _storage.delete(key: key).timeout(_secureTimeout);
    } catch (_) {}
  }
}
