import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;

class AppConstants {
  static const String title = 'Azanto Vendor';

  /// Backend REST API host. Override per environment with --dart-define=API_HOST=...
  static const String apiHost = String.fromEnvironment(
    'API_HOST',
    defaultValue: 'https://goazanto.com',
  );

  /// Backend REST API base URL (all endpoints are mounted under `/api/v1`).
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '$apiHost/api/v1',
  );

  /// Socket.IO server base (same host, root path — see `Backend/socket-server.js`).
  static const String socketUrl = String.fromEnvironment(
    'SOCKET_URL',
    defaultValue: apiHost,
  );

  /// Resolves relative media paths (`/uploads/...`) against [apiHost].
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

  static String firbaseApiKey = (kIsWeb || Platform.isAndroid)
      ? "AIzaSyCG7Xyzl_nSVdQISeXALa-aT-QtffnqZUY"
      : "ios firebase api key";
  static String firebaseAppId = (kIsWeb || Platform.isAndroid)
      ? "1:759878577786:android:f4a8604f490ac905f415c3"
      : "ios firebase app id";
  static String firebasemessagingSenderId = (kIsWeb || Platform.isAndroid)
      ? "759878577786"
      : "ios firebase sender id";
  static String firebaseProjectId = (kIsWeb || Platform.isAndroid)
      ? "azanto-a103e"
      : "ios firebase project id";

  /// Google Maps API key (Maps SDK for Android/iOS + Geocoding API enabled).
  static String mapKey = 'AIzaSyCalZNs8XmAdq0oKIwdMvbmsRbNCXGW91I';

  static const String stripPublishKey = '';

  static String packageName = 'com.restaurant.azanto';
  static String signKey = '';
}
