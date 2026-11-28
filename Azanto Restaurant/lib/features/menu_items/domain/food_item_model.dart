import 'package:azanto_vendor/features/menu_items/domain/food_variant.dart';

class FoodItemModel {
  FoodItemModel({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.name,
    required this.description,
    required this.price,
    required this.otherPrice,
    required this.image,
    required this.foodType,
    required this.isAvailable,
    required this.isRecommended,
    required this.approvalStatus,
    required this.rejectionReason,
    required this.preparationTime,
    this.variants = const [],
    this.variantsEnabled = false,
  });

  factory FoodItemModel.fromJson(Map<String, dynamic> json) {
    num? asNum(dynamic v) => v is num ? v : num.tryParse((v ?? '').toString());
    return FoodItemModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      categoryId: json['categoryId']?.toString(),
      categoryName: (json['categoryName'] ?? json['category'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      price: asNum(json['price'])?.toDouble() ?? 0,
      otherPrice: asNum(json['otherPrice'])?.toDouble() ?? 0,
      // The server has used image, imageUrl and images[] at different times.
      image: (json['image'] ?? json['imageUrl'] ?? ((json['images'] is List && (json['images'] as List).isNotEmpty) ? (json['images'] as List).first : '')).toString(),
      foodType: (json['foodType'] ?? 'Non-Veg').toString(),
      isAvailable: json['isAvailable'] != false,
      isRecommended: json['isRecommended'] == true,
      approvalStatus: (json['approvalStatus'] ?? 'pending').toString(),
      rejectionReason: (json['rejectionReason'] ?? '').toString(),
      preparationTime: (json['preparationTime'] ?? '').toString(),
      variants: ((json['variations'] is List && (json['variations'] as List).isNotEmpty) ? json['variations'] as List : (json['variants'] is List ? json['variants'] as List : const []))
          .whereType<Map>()
          .map((e) => FoodVariant.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      variantsEnabled: json['variantsEnabled'] == true,
    );
  }

  final String id;
  final String? categoryId;
  final String categoryName;
  final String name;
  final String description;
  final double price;
  final double otherPrice;
  final String image;
  final String foodType; // Veg | Non-Veg
  final bool isAvailable;
  final bool isRecommended;
  final String approvalStatus; // pending | approved | rejected
  final String rejectionReason;
  final String preparationTime;
  final List<FoodVariant> variants;
  final bool variantsEnabled;

  bool get isVeg => foodType == 'Veg';
  bool get isPending => approvalStatus == 'pending';
  bool get isApproved => approvalStatus == 'approved';
}
