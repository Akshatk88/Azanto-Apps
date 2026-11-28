import 'dart:convert';
import 'dart:io';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/json_safe.dart';
import 'models/delivery_model.dart';
import 'models/goods_type_model.dart';
import 'models/parcel_model.dart';

/// Fare breakdown returned by `POST /deliveries/quote`.
class DeliveryQuote {
  final String vehicleTypeId;
  final String vehicleName;
  final double distanceKm;
  final double baseDistanceKm;
  final double subtotal;
  final double serviceTaxPercentage;
  final double serviceTaxAmount;
  final double total;

  const DeliveryQuote({
    required this.vehicleTypeId,
    required this.vehicleName,
    required this.distanceKm,
    required this.baseDistanceKm,
    required this.subtotal,
    required this.serviceTaxPercentage,
    required this.serviceTaxAmount,
    required this.total,
  });

  static double _d(dynamic v) => double.tryParse('${v ?? 0}') ?? 0;

  factory DeliveryQuote.fromJson(Map<String, dynamic> json) {
    return DeliveryQuote(
      vehicleTypeId: (json['vehicleTypeId'] ?? '').toString(),
      vehicleName: (json['vehicleName'] ?? '').toString(),
      distanceKm: _d(json['distanceKm']),
      baseDistanceKm: _d(json['baseDistanceKm']),
      subtotal: _d(json['subtotal']),
      serviceTaxPercentage: _d(json['serviceTaxPercentage']),
      serviceTaxAmount: _d(json['serviceTaxAmount']),
      total: _d(json['total']),
    );
  }
}

class DeliveryRepository {
  final ApiClient api;

  DeliveryRepository(this.api);

  Future<DeliveryModel> createDelivery({
    required List<double> pickup,
    required List<double> drop,
    required String pickupAddress,
    required String dropAddress,
    required double fare,
    required String vehicleTypeId,
    required ParcelModel parcel,
    String paymentMethod = 'cash',
  }) async {
    final data = await api.post(ApiConstants.deliveries, data: {
      'pickup': pickup,
      'drop': drop,
      'pickupAddress': pickupAddress,
      'dropAddress': dropAddress,
      'fare': fare,
      'vehicleTypeId': vehicleTypeId,
      'paymentMethod': paymentMethod,
      'parcel': parcel.toJson(),
    });
    return DeliveryModel.fromJson(Map<String, dynamic>.from(data));
  }

  /// Server-computed fare for a pickup/drop pair.
  ///
  /// Runs the same breakdown the booking uses, so the quoted price is exactly
  /// what gets charged — the app never recomputes pricing locally.
  Future<DeliveryQuote> getQuote({
    required String vehicleTypeId,
    required List<double> pickup,
    required List<double> drop,
    String? category,
  }) async {
    // The Azanto server has no `/deliveries/quote` (it answered 404 and parcel
    // booking could never get past the vehicle step). Parcels are priced by the
    // ride quote with transport_type 'delivery', which is what the booking
    // itself uses (deliveryService.js), so the price matches the charge.
    final data = await api.post('${ApiConstants.rides}/quote', data: {
      'vehicleTypeIds': [vehicleTypeId],
      'pickup': pickup,
      'drop': drop,
      'transport_type': 'delivery',
    });
    final quotes = (data is Map ? data['quotes'] : null) as List? ?? const [];
    final match = quotes.whereType<Map>().firstWhere(
          (q) => q['vehicleTypeId']?.toString() == vehicleTypeId,
          orElse: () => quotes.whereType<Map>().isNotEmpty ? quotes.whereType<Map>().first : const {},
        );
    final fare = match['fare'];
    if (match.isEmpty || match['available'] == false || fare is! Map) {
      throw Exception('This vehicle is not available for this route');
    }
    return DeliveryQuote.fromJson({
      'vehicleTypeId': vehicleTypeId,
      'distanceKm': (double.tryParse('${match['measuredDistanceMeters'] ?? 0}') ?? 0) / 1000,
      'baseDistanceKm': fare['baseDistanceKm'] ?? fare['base_distance'] ?? 0,
      'subtotal': fare['subtotal'],
      'serviceTaxPercentage': fare['serviceTaxPercent'],
      'serviceTaxAmount': fare['serviceTax'],
      'total': fare['total'],
    });
  }

  Future<DeliveryModel?> getActiveDelivery() async {
    final data = await api.get('${ApiConstants.deliveries}/active/me');
    if (data == null) return null;
    return DeliveryModel.fromJson(Map<String, dynamic>.from(data));
  }

  Future<DeliveryModel> getDeliveryDetail(String deliveryId) async {
    final data = await api.get('${ApiConstants.deliveries}/$deliveryId');
    return DeliveryModel.fromJson(Map<String, dynamic>.from(data));
  }

  /// Parcel materials the admin has listed.
  ///
  /// Returns an empty list rather than throwing when the catalog has not been
  /// filled in yet - the details screen falls back to a free-text field, so a
  /// missing catalog delays no one.
  Future<List<GoodsTypeModel>> listGoodsTypes() async {
    final data = await api.get(ApiConstants.goodsTypes);
    return asResults(data)
        .map(GoodsTypeModel.fromJson)
        .where((type) => type.name.isNotEmpty)
        .toList(growable: false);
  }

  /// Uploads one parcel photo and returns its hosted URL.
  ///
  /// Sends a data URL because that is what `/common/upload/image` accepts, and
  /// it keeps this on the same JSON client as every other call rather than
  /// needing a multipart path of its own.
  Future<String> uploadParcelPhoto(File file) async {
    final bytes = await file.readAsBytes();
    final data = await api.post(
      ApiConstants.uploadImage,
      data: {
        'image': 'data:image/jpeg;base64,${base64Encode(bytes)}',
        'folder': 'parcels',
      },
    );
    final result = asMap(data);
    final url = asText(result['url']);
    return url.isNotEmpty ? url : asText(result['secureUrl']);
  }

  Future<List<DeliveryModel>> listMyDeliveries() async {
    // `GET /deliveries` fails on the Azanto server (its list helper filters a
    // paged object as if it were an array); the ride history filtered to
    // parcels returns the same trips.
    final data = await api.get(ApiConstants.rides, query: {'category': 'parcels'});
    final results = (data is Map ? data['results'] as List? : null) ?? const [];
    final out = <DeliveryModel>[];
    for (final e in results.whereType<Map>()) {
      try {
        out.add(DeliveryModel.fromJson(Map<String, dynamic>.from(e)));
      } catch (_) {
        // One odd record must not hide the rest of the history.
      }
    }
    return out;
  }
}
