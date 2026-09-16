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
    try {
      final response = await _dio.get(
        cartItemsUrl,
        options: _authOptions(sanctumToken),
      );

      if (_isEmptyBasketResponse(response.statusCode, response.data)) {
        return const [];
      }

      final responseData = response.data;
      if (responseData is Map) {
        final rawItems = responseData['cart_items'] ??
            responseData['items'] ??
            responseData['data'];
        return CartSummaryItemModel.listFromJson(rawItems);
      }

      return CartSummaryItemModel.listFromJson(responseData);
    } on DioException catch (exception) {
      if (_isEmptyBasket(exception)) return const [];
      rethrow;
    }
  }

  static String messageFor(
    DioException exception, {
    String fallback = 'Could not complete cart request.',
  }) {
    final data = exception.response?.data;
    if (data is Map) {
      for (final key in const ['message', 'error', 'exception']) {
        final text = data[key]?.toString().trim() ?? '';
        if (text.isNotEmpty) return text;
      }
    }

    final statusCode = exception.response?.statusCode;
    if (statusCode == 401 || statusCode == 403) {
      return 'Session expired. Please login again.';
    }
    if (statusCode == 500) {
      return fallback;
    }

    return fallback;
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

    final response = await _dio.post(
      cartItemsUrl,
      data: payload,
      options: _authOptions(sanctumToken),
    );
    debugPrint('Cart add response: ${response.statusCode} ${response.data}');

    if (response.statusCode != null && response.statusCode! >= 400) {
      throw DioException(
        requestOptions: response.requestOptions,
        response: response,
        type: DioExceptionType.badResponse,
      );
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
    int? addressBookId,
  }) async {
    try {
      final response = await _dio.get(
        cartItemsUrl,
        options: _authOptions(sanctumToken),
      );

      final responseData = response.data;
      if (_isEmptyBasketResponse(response.statusCode, responseData)) {
        return CartSummaryModel.emptyBasket(
          message: responseData is Map ? responseData['message']?.toString() : null,
          logoUrl: responseData is Map ? responseData['logo']?.toString() : null,
        );
      }

      if (responseData is Map) {
        return CartSummaryModel.fromJson(responseData);
      }

      return CartSummaryModel.fromJson(const {});
    } on DioException catch (exception) {
      if (_isEmptyBasket(exception)) {
        final data = exception.response?.data;
        return CartSummaryModel.emptyBasket(
          message: data is Map ? data['message']?.toString() : null,
          logoUrl: data is Map ? data['logo']?.toString() : null,
        );
      }
      rethrow;
    }
  }

  bool _isEmptyBasket(DioException exception) {
    return _isEmptyBasketResponse(
      exception.response?.statusCode,
      exception.response?.data,
    );
  }

  bool _isEmptyBasketResponse(int? statusCode, dynamic data) {
    if (data is Map) {
      final message = data['message']?.toString().toLowerCase() ?? '';
      final hasLogo = data['logo'] != null;
      if (hasLogo || message.contains('basket is empty')) return true;
    }

    return statusCode == 400;
  }

  Options _authOptions(String sanctumToken) {
    return Options(
      validateStatus: (status) => status != null && status < 500,
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $sanctumToken',
      },
    );
  }
}
