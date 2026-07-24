import 'package:dio/dio.dart';
import 'package:yi_app/Models/wishlist_item_model.dart';
import 'package:yi_app/Services/auth_api_service.dart';

class WishlistApiService {
  WishlistApiService({Dio? dio}) : _dio = dio ?? Dio();

  static const String wishlistUrl = String.fromEnvironment(
    'LARAVEL_WISHLIST_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/wishlist',
  );

  final Dio _dio;

  Future<void> addToWishlist({
    required String sanctumToken,
    required int productId,
  }) async {
    await _dio.post(
      wishlistUrl,
      data: {
        'product_id': productId,
      },
      options: _authOptions(sanctumToken),
    );
  }

  Future<void> removeFromWishlist({
    required String sanctumToken,
    required int wishlistId,
  }) async {
    await _dio.delete(
      '$wishlistUrl/$wishlistId',
      options: _authOptions(sanctumToken),
    );
  }

  Future<List<WishlistItemModel>> fetchWishlist({
    required String sanctumToken,
  }) async {
    final response = await _dio.get(
      wishlistUrl,
      options: _authOptions(sanctumToken),
    );

    final responseData = response.data;
    final wishlistData = responseData is Map ? responseData['data'] : null;

    if (wishlistData is! List) {
      return [];
    }

    return wishlistData
        .whereType<Map>()
        .map(WishlistItemModel.fromJson)
        .where((item) => item.productName.isNotEmpty)
        .toList();
  }

  Options _authOptions(String sanctumToken) {
    return Options(
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $sanctumToken',
      },
    );
  }
}
