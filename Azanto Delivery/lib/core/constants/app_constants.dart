import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:azanto_delivery/features/language/domain/models/language_listing_model.dart';

class AppConstants {
  static const String title = 'Azanto Delivery';
  static const String appFontFamily = 'Latin';

  /// Backend host. REST, Socket.IO and media URLs are all derived from it, so
  /// this is the single value to change when the environment moves.
  ///
  /// Overridable at build time so staging never needs a code change:
  ///   flutter build apk --dart-define=API_HOST=https://staging.example.com
  ///
  /// This must stay in step with the Azanto user and vendor apps: an order
  /// placed against one host is invisible to a rider on the other, and
  /// dispatch, sockets and push all follow the host.
  static const String apiHost = String.fromEnvironment(
    'API_HOST',
    defaultValue: 'https://goazanto.com',
  );

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '$apiHost/api/v1',
  );

  static String resolveMediaUrl(String? raw) {
    final v = (raw ?? '').trim();
    if (v.isEmpty) return '';
    if (v.startsWith('http://') ||
        v.startsWith('https://') ||
        v.startsWith('data:')) {
      return v;
    }
    final path = v.startsWith('/') ? v : '/$v';
    return '$apiHost$path';
  }

  /// Firebase credentials for `azanto-a103e` (client `com.delivery.azanto`),
  /// mirroring android/app/google-services.json.
  ///
  /// Nothing reads these: this app calls `Firebase.initializeApp()` with no
  /// arguments, so the config file is the only thing that decides the project.
  /// They are corrected rather than deleted because the values they previously
  /// held (`flutterfoodapp-e6742`, sender 592916974677) were stale, and the
  /// restaurant app was passing exactly those into explicit `FirebaseOptions` —
  /// which override the config file and silently bound it to the wrong project.
  /// Leaving wrong constants lying around invites the same mistake here.
  static String firebaseApiKey = (kIsWeb || Platform.isAndroid)
      ? "AIzaSyCG7Xyzl_nSVdQISeXALa-aT-QtffnqZUY"
      : "ios firebase api key";

  static String get firbaseApiKey => firebaseApiKey;

  static String firebaseAppId = (kIsWeb || Platform.isAndroid)
      ? "1:759878577786:android:0f88999833d36d5bf415c3"
      : "ios firebase app id";

  static String firebaseMessagingSenderId = (kIsWeb || Platform.isAndroid)
      ? "759878577786"
      : "ios firebase sender id";

  static String get firebasemessagingSenderId => firebaseMessagingSenderId;

  static String firebaseProjectId = (kIsWeb || Platform.isAndroid)
      ? "azanto-a103e"
      : "ios firebase project id";

  static String mapKey = (Platform.isAndroid)
      ? 'AIzaSyCalZNs8XmAdq0oKIwdMvbmsRbNCXGW91I'
      : 'AIzaSyCalZNs8XmAdq0oKIwdMvbmsRbNCXGW91I';

  static const String stripPublishKey = '';

  static List<LocaleLanguageList> languageList = [
    LocaleLanguageList(name: 'English', lang: 'en'),
  ];

  static String packageName = 'com.delivery.azanto';
  static String signKey = '';

  static const String fontFamily = 'Latin';
}
