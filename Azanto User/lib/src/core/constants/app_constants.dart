import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class LocaleLanguageList {
  final String name;
  final String lang;
  final String? flag;

  const LocaleLanguageList({required this.name, required this.lang, this.flag});
}

/// Central App Constants for Azanto User Application.
class AppConstants {
  const AppConstants._();

  static const String title = 'Azanto';
  static const String appName = 'Azanto';

  /// Merchant name shown on the Razorpay checkout sheet.
  ///
  /// Without this Razorpay falls back to the legal entity registered on the
  /// account ("SWITCHEATS PRIVATE LIMITED"), which is not our consumer brand.
  static const String brandName = 'Azanto';

  /// Public logo URL for the Razorpay sheet. Razorpay fetches this over the
  /// network, so a bundled asset cannot be used — it must be a hosted URL.
  /// Falls back to the backend's configured business logo when set.
  static const String brandLogoUrl = String.fromEnvironment('BRAND_LOGO_URL');
  static const String appVersion = '1.0.0';

  /// The user app's Play Store listing — what "Share App" and Refer & Earn
  /// send, so a friend lands on the install page rather than the website.
  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.user.azanto';

  /// Play Store listings behind "Join Azanto" in Profile. Until one is filled
  /// in, its option says "coming soon" instead of opening a dead page.
  static const String merchantAppUrl = '';
  static const String deliveryAppUrl = '';

  /// Backend REST API host domain — the merged Azanto backend,
  /// served by nginx: /api → :5100, /socket.io → :5101, /uploads
  /// static. The vertical (/v1/food vs /v1/quick) is chosen per path.
  static const String hostUrl = String.fromEnvironment(
    'API_HOST',
    defaultValue: 'https://goazanto.com',
  );

  /// Backend REST API base URL (all endpoints mounted under `/api/v1`).
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '$hostUrl/api/v1',
  );

  /// Socket.IO server URL.
  static const String socketUrl = String.fromEnvironment(
    'SOCKET_URL',
    defaultValue: hostUrl,
  );

  // ---------------------------------------------------------------- Firebase
  //
  // The single source of Firebase config in Dart (project azanto-a103e, app
  // com.user.azanto). Must match android/app/google-services.json — the native
  // file the Android build still reads; iOS reads ios/Runner/
  // GoogleService-Info.plist, which still points at the old project.

  /// Firebase project configuration for User App (com.user.azanto).
  static final String firebaseApiKey = (kIsWeb || Platform.isAndroid)
      ? "AIzaSyCG7Xyzl_nSVdQISeXALa-aT-QtffnqZUY"
      : "ios firebase api key";

  static final String firebaseAppId = (kIsWeb || Platform.isAndroid)
      ? "1:759878577786:android:8eb8b97697996dd9f415c3"
      : "ios firebase app id";

  static final String firebaseMessagingSenderId =
      (kIsWeb || Platform.isAndroid) ? "759878577786" : "ios firebase sender id";

  static final String firebaseProjectId = (kIsWeb || Platform.isAndroid)
      ? "azanto-a103e"
      : "ios firebase project id";

  /// Realtime Database used for live order tracking (`active_orders/...`).
  static const String firebaseDatabaseUrl =
      "https://maava-7ddea-default-rtdb.asia-southeast1.firebasedatabase.app";

  /// Options for `Firebase.initializeApp` when the native config is missing.
  static FirebaseOptions get firebaseOptions => FirebaseOptions(
        apiKey: firebaseApiKey,
        appId: firebaseAppId,
        messagingSenderId: firebaseMessagingSenderId,
        projectId: firebaseProjectId,
        databaseURL: firebaseDatabaseUrl,
      );

  /// Google Maps API key (Maps SDK + Geocoding API).
  ///
  /// Overridable via `--dart-define-from-file=config/keys.env` (key
  /// `MAPS_API_KEY`) — same pattern as [hostUrl]/[baseUrl]/[socketUrl] above.
  /// The literal default only exists so old builds keep working; once this
  /// key is rotated in Google Cloud Console, put the new one in keys.env
  /// instead of committing it here.
  static const String mapKey = String.fromEnvironment(
    'MAPS_API_KEY',
    defaultValue: 'AIzaSyCalZNs8XmAdq0oKIwdMvbmsRbNCXGW91I',
  );

  /// Payment Gateway keys.
  static const String stripePublishKey = '';
  static const String stripPublishKey = stripePublishKey;
  static String razorpayKey = '';

  /// Supported App Languages.
  static List<LocaleLanguageList> languageList = const [
    LocaleLanguageList(name: 'English', lang: 'en'),
  ];

  static String packageName = 'com.user.azanto';
  static String signKey = '';
}
