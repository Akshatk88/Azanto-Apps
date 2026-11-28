import 'package:azanto_vendor/features/menu_items/domain/food_variant.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:azanto_vendor/core/network/dio_client.dart';
import 'package:azanto_vendor/features/menu_items/domain/food_item_model.dart';
import 'package:azanto_vendor/features/menu_items/domain/menu_section_model.dart';

class MenuRepository {
  MenuRepository(this._dio);

  final Dio _dio;

  Future<List<MenuSectionModel>> getMenu() async {
    final response = await _dio.get('/food/restaurant/menu');
    final data = Map<String, dynamic>.from(response.data as Map);
    final menu = Map<String, dynamic>.from(data['menu'] as Map);
    final sections = (menu['sections'] as List? ?? []);
    return sections
        .map(
          (e) => MenuSectionModel.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  Future<FoodItemModel> createFood({
    required String name,
    required String foodType,
    String description = '',
    required double price,
    double otherPrice = 0,
    String image = '',
    String? categoryId,
    bool isAvailable = true,
    bool isRecommended = false,
    String preparationTime = '',
    List<FoodVariant>? variants,
    bool? variantsEnabled,
  }) async {
    final response = await _dio.post(
      '/food/restaurant/foods',
      data: {
        'name': name,
        'foodType': foodType,
        'description': description,
        'price': price,
        if (otherPrice > 0) 'otherPrice': otherPrice,
        'image': image,
        if (categoryId != null && categoryId.isNotEmpty)
          'categoryId': categoryId,
        'isAvailable': isAvailable,
        'isRecommended': isRecommended,
        'preparationTime': preparationTime,
        if (variants != null)
          'variants': variants.map((v) => v.toJson()).toList(),
        'variantsEnabled': ?variantsEnabled,
      },
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    return FoodItemModel.fromJson(
      Map<String, dynamic>.from(data['food'] as Map),
    );
  }

  Future<FoodItemModel> updateFood(
    String id, {
    String? name,
    String? foodType,
    String? description,
    double? price,
    double? otherPrice,
    String? image,
    String? categoryId,
    bool? isAvailable,
    bool? isRecommended,
    String? preparationTime,
    List<FoodVariant>? variants,
    bool? variantsEnabled,
  }) async {
    final response = await _dio.patch(
      '/food/restaurant/foods/$id',
      data: {
        'name': ?name,
        'foodType': ?foodType,
        'description': ?description,
        'price': ?price,
        'otherPrice': ?otherPrice,
        'image': ?image,
        'categoryId': ?categoryId,
        'isAvailable': ?isAvailable,
        'isRecommended': ?isRecommended,
        'preparationTime': ?preparationTime,
        if (variants != null)
          'variants': variants.map((v) => v.toJson()).toList(),
        'variantsEnabled': ?variantsEnabled,
      },
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    return FoodItemModel.fromJson(
      Map<String, dynamic>.from(data['food'] as Map),
    );
  }

  /// `DELETE /food/restaurant/foods/:id` — permanently removes a dish.
  ///
  /// The backend does not expose this route yet. Until it does, a 404/405 is
  /// answered by hiding the dish instead (isAvailable false), and
  /// [FoodDeleteResult.hidden] tells the screen to say so honestly.
  Future<FoodDeleteResult> deleteFood(String id) async {
    try {
      await _dio.delete('/food/restaurant/foods/$id');
      return FoodDeleteResult.deleted;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 404 || code == 405) {
        await updateFood(id, isAvailable: false);
        return FoodDeleteResult.hidden;
      }
      rethrow;
    }
  }
}

final menuRepositoryProvider = Provider<MenuRepository>((ref) {
  return MenuRepository(ref.watch(dioProvider));
});

/// Outcome of [MenuRepository.deleteFood].
enum FoodDeleteResult { deleted, hidden }
