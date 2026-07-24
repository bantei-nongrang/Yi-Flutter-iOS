import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Services/auth_api_service.dart';

class CartApiService {
  CartApiService({Dio? dio}) : _dio = dio ?? Dio();

  static const String cartItemsUrl = String.fromEnvironment(
    'LARAVEL_CART_ITEMS_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/cart-items',
  );

  final Dio _dio;

  Future<List<CartSummaryItemModel>> fetchItems({
    required String sanctumToken,
  }) async {
    final response = await _dio.get(
      cartItemsUrl,
      options: _authOptions(sanctumToken),
    );

    final responseData = response.data;
    if (responseData is Map) {
      final rawItems = responseData['cart_items'] ??
          responseData['items'] ??
          responseData['data'];
      return CartSummaryItemModel.listFromJson(rawItems);
    }

    return CartSummaryItemModel.listFromJson(responseData);
  }

  Future<void> addItem({
    required String sanctumToken,
    required int productId,
    int quantity = 1,
    int? fashionVariantId,
    int? otherVariantId,
  }) async {
    final payload = {
      'product_id': productId,
      'quantity': quantity,
      if (fashionVariantId != null && fashionVariantId > 0)
        'fashion_variant_id': fashionVariantId,
      if (otherVariantId != null && otherVariantId > 0)
        'other_variant_id': otherVariantId,
    };

    debugPrint('Cart add request: $payload');

    try {
      final response = await _dio.post(
        cartItemsUrl,
        data: payload,
        options: _authOptions(sanctumToken),
      );
      debugPrint('Cart add response: ${response.statusCode} ${response.data}');
    } on DioException catch (exception) {
      debugPrint(
        'Cart add failed: ${exception.response?.statusCode} '
        '${exception.response?.data}',
      );
      rethrow;
    }
  }

  Future<void> updateQuantity({
    required String sanctumToken,
    required int cartItemId,
    required int quantity,
  }) async {
    await _dio.put(
      '$cartItemsUrl/$cartItemId',
      data: {
        'quantity': quantity,
      },
      options: _authOptions(sanctumToken),
    );
  }

  Future<void> deleteItem({
    required String sanctumToken,
    required int cartItemId,
  }) async {
    await _dio.delete(
      '$cartItemsUrl/$cartItemId',
      options: _authOptions(sanctumToken),
    );
  }

  Future<CartSummaryModel> fetchSummary({
    required String sanctumToken,
    required int addressBookId,
  }) async {
    final response = await _dio.get(
      cartItemsUrl,
      queryParameters: {
        'address_book_id': addressBookId,
      },
      options: _authOptions(sanctumToken),
    );

    final responseData = response.data;
    if (responseData is Map) {
      return CartSummaryModel.fromJson(responseData);
    }

    return CartSummaryModel.fromJson(const {});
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
