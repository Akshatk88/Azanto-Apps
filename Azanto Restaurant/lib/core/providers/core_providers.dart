import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:azanto_vendor/core/storage/token_storage.dart';

final secureStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage(aOptions: kVendorAndroidStorageOptions);
});

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return TokenStorage(ref.watch(secureStorageProvider));
});

/// One set of Android options for every FlutterSecureStorage in the app.
///
/// flutter_secure_storage 10 defaults `resetOnError` to true: any read it
/// cannot decrypt wipes the WHOLE store. Reopening the app after it was swiped
/// away races the main engine against the background ones (push handler,
/// notification action), and one failed read deleted the login — so the
/// restaurant had to sign in again. A failed read now just returns nothing,
/// and TokenStorage falls back to its private copy.
const kVendorAndroidStorageOptions = AndroidOptions(resetOnError: false);
