import 'dart:math' as math;

import 'package:dio/dio.dart';

/// Sends the app's legacy Google Places calls to Places API (New).
///
/// The Maps key's Google Cloud project has only the new Places API: the legacy
/// `maps/api/place/...` endpoints answer REQUEST_DENIED ("You're calling a
/// legacy API, which is not enabled for your project"), and Google no longer
/// lets new projects switch them on. So pickup/drop search found nothing.
///
/// Added as a Dio interceptor, it rewrites autocomplete, details, text search
/// and nearby search to `places.googleapis.com/v1` and hands back the legacy
/// JSON shape (`status`, `predictions`, `result`, `results`) — the screens'
/// parsing stays exactly as it was. Any other request passes through.
class PlacesNewBridge extends Interceptor {
  PlacesNewBridge();

  static const _base = 'https://places.googleapis.com/v1';
  static const _maxRadius = 50000.0; // Places (New) caps a circle at 50 km.

  final Dio _http = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 15),
    validateStatus: (_) => true,
  ));

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final uri = options.uri;
    if (uri.host != 'maps.googleapis.com' || !uri.path.contains('/maps/api/place/')) {
      return handler.next(options);
    }
    final q = <String, String>{
      ...uri.queryParameters,
      ...options.queryParameters.map((k, v) => MapEntry(k, '$v')),
    };
    final key = q['key'] ?? '';
    try {
      final Map<String, dynamic> legacy;
      if (uri.path.endsWith('/autocomplete/json')) {
        legacy = await _autocomplete(q, key);
      } else if (uri.path.endsWith('/details/json')) {
        legacy = await _details(q, key);
      } else if (uri.path.endsWith('/textsearch/json')) {
        legacy = await _textSearch(q, key);
      } else if (uri.path.endsWith('/nearbysearch/json')) {
        legacy = await _nearby(q, key);
      } else {
        return handler.next(options);
      }
      handler.resolve(Response(requestOptions: options, data: legacy, statusCode: 200));
    } catch (e) {
      handler.resolve(Response(
        requestOptions: options,
        statusCode: 200,
        data: {'status': 'UNKNOWN_ERROR', 'error_message': '$e'},
      ));
    }
  }

  Options _opts(String key, [String? fieldMask]) => Options(headers: {
        'X-Goog-Api-Key': key,
        'Content-Type': 'application/json',
        'X-Goog-FieldMask': ?fieldMask,
      });

  /// `location=lat,lng` + `radius` as a Places (New) circle, or null.
  Map<String, dynamic>? _circle(Map<String, String> q) {
    final parts = (q['location'] ?? '').split(',');
    if (parts.length != 2) return null;
    final lat = double.tryParse(parts[0].trim());
    final lng = double.tryParse(parts[1].trim());
    if (lat == null || lng == null) return null;
    final radius = math.min(double.tryParse(q['radius'] ?? '') ?? 20000, _maxRadius);
    return {
      'circle': {
        'center': {'latitude': lat, 'longitude': lng},
        'radius': radius,
      },
    };
  }

  List<String> _regions(Map<String, String> q) {
    final c = q['components'] ?? '';
    return RegExp(r'country:([a-zA-Z]{2})')
        .allMatches(c)
        .map((m) => m.group(1)!.toLowerCase())
        .toList();
  }

  Map<String, dynamic> _error(Response r) {
    final data = r.data;
    final err = data is Map ? data['error'] : null;
    final message = err is Map ? err['message']?.toString() : null;
    return {
      'status': 'REQUEST_DENIED',
      'error_message': message ?? 'Places request failed (${r.statusCode})',
    };
  }

  Future<Map<String, dynamic>> _autocomplete(Map<String, String> q, String key) async {
    final bias = _circle(q);
    final regions = _regions(q);
    final r = await _http.post(
      '$_base/places:autocomplete',
      data: {
        'input': q['input'] ?? '',
        if (regions.isNotEmpty) 'includedRegionCodes': regions,
        if (bias != null) 'locationBias': bias,
        if ((q['sessiontoken'] ?? '').isNotEmpty) 'sessionToken': q['sessiontoken'],
        if ((q['language'] ?? '').isNotEmpty) 'languageCode': q['language'],
      },
      options: _opts(key),
    );
    if (r.statusCode != 200 || r.data is! Map) return _error(r);
    final predictions = <Map<String, dynamic>>[];
    for (final s in (r.data['suggestions'] as List? ?? const [])) {
      final p = (s is Map) ? s['placePrediction'] : null;
      if (p is! Map) continue;
      final text = p['text']?['text']?.toString() ?? '';
      final main = p['structuredFormat']?['mainText']?['text']?.toString() ?? text;
      final secondary = p['structuredFormat']?['secondaryText']?['text']?.toString() ?? '';
      predictions.add({
        'description': text,
        'place_id': p['placeId']?.toString() ?? '',
        'structured_formatting': {'main_text': main, 'secondary_text': secondary},
        'types': p['types'] ?? const [],
      });
    }
    return {
      'status': predictions.isEmpty ? 'ZERO_RESULTS' : 'OK',
      'predictions': predictions,
    };
  }

  Future<Map<String, dynamic>> _details(Map<String, String> q, String key) async {
    final placeId = q['place_id'] ?? '';
    if (placeId.isEmpty) return {'status': 'INVALID_REQUEST'};
    final r = await _http.get(
      '$_base/places/${Uri.encodeComponent(placeId)}',
      queryParameters: {
        if ((q['sessiontoken'] ?? '').isNotEmpty) 'sessionToken': q['sessiontoken'],
      },
      options: _opts(key, 'id,displayName,formattedAddress,location,addressComponents'),
    );
    if (r.statusCode != 200 || r.data is! Map) return _error(r);
    return {'status': 'OK', 'result': _legacyPlace(r.data as Map)};
  }

  static const _listMask =
      'places.id,places.displayName,places.formattedAddress,places.shortFormattedAddress,places.location,places.types';

  Future<Map<String, dynamic>> _textSearch(Map<String, String> q, String key) async {
    final bias = _circle(q);
    final r = await _http.post(
      '$_base/places:searchText',
      data: {
        'textQuery': q['query'] ?? '',
        if (bias != null) 'locationBias': bias,
        if ((q['type'] ?? '').isNotEmpty) 'includedType': q['type'],
      },
      options: _opts(key, _listMask),
    );
    return _legacyList(r);
  }

  Future<Map<String, dynamic>> _nearby(Map<String, String> q, String key) async {
    final area = _circle(q);
    if (area == null) return {'status': 'INVALID_REQUEST', 'results': const []};
    final type = q['type'] ?? '';
    final keyword = q['keyword'] ?? '';
    // Nearby (New) filters by type only; a keyword search is a text search.
    if (type.isEmpty && keyword.isNotEmpty) {
      return _textSearch({...q, 'query': keyword}, key);
    }
    final r = await _http.post(
      '$_base/places:searchNearby',
      data: {
        if (type.isNotEmpty) 'includedTypes': [type],
        'maxResultCount': 20,
        'locationRestriction': area,
      },
      options: _opts(key, _listMask),
    );
    return _legacyList(r);
  }

  Map<String, dynamic> _legacyList(Response r) {
    if (r.statusCode != 200 || r.data is! Map) return _error(r);
    final results = (r.data['places'] as List? ?? const [])
        .whereType<Map>()
        .map(_legacyPlace)
        .toList();
    return {'status': results.isEmpty ? 'ZERO_RESULTS' : 'OK', 'results': results};
  }

  /// A Places (New) place in the legacy `result` shape.
  static Map<String, dynamic> _legacyPlace(Map p) {
    final loc = p['location'] as Map?;
    final address = p['formattedAddress']?.toString() ?? '';
    return {
      'place_id': p['id']?.toString() ?? '',
      'name': p['displayName']?['text']?.toString() ?? address,
      'formatted_address': address,
      'vicinity': p['shortFormattedAddress']?.toString() ?? address,
      'types': p['types'] ?? const [],
      'geometry': {
        'location': {
          'lat': (loc?['latitude'] as num?)?.toDouble(),
          'lng': (loc?['longitude'] as num?)?.toDouble(),
        },
      },
      'address_components': [
        for (final c in (p['addressComponents'] as List? ?? const []).whereType<Map>())
          {
            'long_name': c['longText'] ?? '',
            'short_name': c['shortText'] ?? '',
            'types': c['types'] ?? const [],
          },
      ],
    };
  }
}
