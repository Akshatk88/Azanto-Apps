/// Result of `GET /food/zones/detect`.
///
/// Out-of-coverage is still HTTP 200 with `status: "OUT_OF_SERVICE"` — always
/// branch on [isInService], never on the status code.
class ZoneModel {
  final String status;
  final String? zoneId;
  final String? name;

  const ZoneModel({required this.status, this.zoneId, this.name});

  bool get isInService => status == 'IN_SERVICE' && (zoneId?.isNotEmpty ?? false);

  /// Definite "we do not serve this point" answer from the backend. Anything
  /// else that is not in service (UNKNOWN: no location, no network, guest
  /// 401) is just "not known yet" and must not block the app.
  bool get isOutOfService => status == 'OUT_OF_SERVICE';

  static const ZoneModel unknown = ZoneModel(status: 'UNKNOWN');

  factory ZoneModel.fromApi(Map<String, dynamic> json) {
    final zone = json['zone'];
    return ZoneModel(
      status: (json['status'] ?? 'UNKNOWN').toString(),
      zoneId: json['zoneId']?.toString(),
      name: zone is Map ? (zone['zoneName'] ?? zone['name'])?.toString() : null,
    );
  }
}
