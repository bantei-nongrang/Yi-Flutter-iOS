import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:yi_app/Models/order_detail_model.dart';
import 'package:yi_app/Models/order_list_item_model.dart';
import 'package:yi_app/Services/auth_api_service.dart';

class OrderApiService {
  OrderApiService({Dio? dio}) : _dio = dio ?? Dio();

  static const String storeOrderUrl = String.fromEnvironment(
    'LARAVEL_STORE_ORDER_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/store/order',
  );

  static const String cancelOrderUrl = String.fromEnvironment(
    'LARAVEL_CANCEL_ORDER_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/orders/cancel',
  );

  static const String ordersUrl = String.fromEnvironment(
    'LARAVEL_ORDERS_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/orders',
  );

  final Dio _dio;

  Future<List<OrderListItemModel>> fetchOrders({
    required String sanctumToken,
  }) async {
    debugPrint('Fetch orders request: $ordersUrl');

    try {
      final response = await _dio.get(
        ordersUrl,
        options: _authOptions(sanctumToken),
      );
      debugPrint(
        'Fetch orders response: ${response.statusCode} ${response.data}',
      );
      return _extractOrders(response.data);
    } on DioException catch (exception) {
      debugPrint(
        'Fetch orders failed: ${exception.response?.statusCode} '
        '${exception.response?.data}',
      );
      rethrow;
    }
  }

  Future<OrderDetailModel> fetchOrderDetail({
    required String sanctumToken,
    required int orderDetailId,
  }) async {
    final url = '${AuthApiService.apiBaseUrl}/orders/$orderDetailId';
    debugPrint('Fetch order detail request: $url');

    try {
      final response = await _dio.get(
        url,
        options: _authOptions(sanctumToken),
      );
      debugPrint(
        'Fetch order detail response: ${response.statusCode} ${response.data}',
      );

      final responseData = response.data;
      if (responseData is Map) {
        final data = responseData['data'];
        if (data is Map) {
          return OrderDetailModel.fromJson(Map<dynamic, dynamic>.from(data));
        }
        return OrderDetailModel.fromJson(Map<dynamic, dynamic>.from(responseData));
      }

      throw StateError('Invalid order detail response');
    } on DioException catch (exception) {
      debugPrint(
        'Fetch order detail failed: ${exception.response?.statusCode} '
        '${exception.response?.data}',
      );
      rethrow;
    }
  }

  Future<Response<dynamic>> placeOrder({
    required String sanctumToken,
    required int addressBookId,
  }) async {
    final payload = {
      'address_book_id': addressBookId,
      'address_id': addressBookId,
    };

    debugPrint('Place order request: $storeOrderUrl $payload');

    try {
      final response = await _dio.post(
        storeOrderUrl,
        data: payload,
        options: _authOptions(sanctumToken),
      );
      debugPrint(
        'Place order response: ${response.statusCode} ${response.data}',
      );
      return response;
    } on DioException catch (exception) {
      debugPrint(
        'Place order failed: ${exception.response?.statusCode} '
        '${exception.response?.data}',
      );
      rethrow;
    }
  }

  Future<Response<dynamic>> cancelOrder({
    required String sanctumToken,
    required int orderId,
    required String reason,
  }) async {
    final payload = {
      'order_id': orderId,
      'reason': reason,
    };

    debugPrint('Cancel order request: $cancelOrderUrl $payload');

    try {
      final response = await _dio.post(
        cancelOrderUrl,
        data: payload,
        options: _authOptions(sanctumToken),
      );
      debugPrint(
        'Cancel order response: ${response.statusCode} ${response.data}',
      );
      return response;
    } on DioException catch (exception) {
      debugPrint(
        'Cancel order failed: ${exception.response?.statusCode} '
        '${exception.response?.data}',
      );
      rethrow;
    }
  }

  Future<Response<dynamic>> createPayment({
    required String sanctumToken,
    required int orderId,
    required String paymentMethod,
  }) async {
    const url = '${AuthApiService.apiBaseUrl}/payment/create-order';
    final payload = {
      'order_id': orderId,
      'payment_method': paymentMethod,
    };

    debugPrint('Create payment request: $url $payload');

    try {
      final response = await _dio.post(
        url,
        data: payload,
        options: _authOptions(sanctumToken),
      );
      debugPrint(
        'Create payment response: ${response.statusCode} ${response.data}',
      );
      return response;
    } on DioException catch (exception) {
      debugPrint(
        'Create payment failed: ${exception.response?.statusCode} '
        '${exception.response?.data}',
      );
      rethrow;
    }
  }

  Future<Response<dynamic>> verifyPayment({
    required String sanctumToken,
    required int paymentId,
    required String razorpayPaymentId,
    required String razorpayOrderId,
    required String razorpaySignature,
  }) async {
    const url = '${AuthApiService.apiBaseUrl}/verify-payment';
    final payload = {
      'payment_id': paymentId,
      'razorpay_payment_id': razorpayPaymentId,
      'razorpay_order_id': razorpayOrderId,
      'razorpay_signature': razorpaySignature,
    };

    debugPrint('Verify payment request: $url $payload');

    try {
      final response = await _dio.post(
        url,
        data: payload,
        options: _authOptions(sanctumToken),
      );
      debugPrint(
        'Verify payment response: ${response.statusCode} ${response.data}',
      );
      return response;
    } on DioException catch (exception) {
      debugPrint(
        'Verify payment failed: ${exception.response?.statusCode} '
        '${exception.response?.data}',
      );
      rethrow;
    }
  }

  Future<Response<dynamic>> failPayment({
    required String sanctumToken,
    required int paymentId,
    String? reason,
  }) async {
    const url = '${AuthApiService.apiBaseUrl}/payment/fail';
    final payload = {
      'payment_id': paymentId,
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    };

    debugPrint('Fail payment request: $url $payload');

    try {
      final response = await _dio.post(
        url,
        data: payload,
        options: _authOptions(sanctumToken),
      );
      debugPrint(
        'Fail payment response: ${response.statusCode} ${response.data}',
      );
      return response;
    } on DioException catch (exception) {
      debugPrint(
        'Fail payment failed: ${exception.response?.statusCode} '
        '${exception.response?.data}',
      );
      rethrow;
    }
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

  List<OrderListItemModel> _extractOrders(dynamic responseData) {
    final rawOrders = _extractOrderListResponse(responseData);
    return rawOrders
        .whereType<Map>()
        .map(
          (order) => OrderListItemModel.fromJson(
            Map<dynamic, dynamic>.from(order),
          ),
        )
        .toList();
  }

  List<dynamic> _extractOrderListResponse(dynamic responseData) {
    if (responseData is List) {
      return responseData;
    }

    if (responseData is Map) {
      final data = responseData['data'];
      if (data is List) return data;

      final orders = responseData['orders'];
      if (orders is List) return orders;

      final payload = responseData['payload'];
      if (payload is List) return payload;
    }

    return const [];
  }
}
