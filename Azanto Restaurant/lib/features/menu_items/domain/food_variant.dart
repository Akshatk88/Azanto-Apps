/// One size/portion of a dish (e.g. Half, Full). `otherPrice` is the optional
/// strike price; the server stores it as `basePrice`.
class FoodVariant {
  const FoodVariant({
    this.id,
    required this.name,
    required this.price,
    this.otherPrice = 0,
  });

  factory FoodVariant.fromJson(Map<String, dynamic> json) {
    num? asNum(dynamic v) => v is num ? v : num.tryParse((v ?? '').toString());
    final price = asNum(json['price'])?.toDouble() ?? 0;
    final base = asNum(json['basePrice'] ?? json['otherPrice'])?.toDouble() ?? 0;
    final rawId = json['_id'] ?? json['id'];
    return FoodVariant(
      id: rawId?.toString(),
      name: (json['name'] ?? '').toString(),
      price: price,
      otherPrice: base > price ? base : 0,
    );
  }

  final String? id;
  final String name;
  final double price;
  final double otherPrice;

  Map<String, dynamic> toJson() => {
    if (id != null && id!.isNotEmpty) 'id': id,
    'name': name,
    'price': price,
    if (otherPrice > price) 'basePrice': otherPrice,
  };
}
