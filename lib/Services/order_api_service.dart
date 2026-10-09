import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:yi_app/Models/order_detail_model.dart';
import 'package:yi_app/Models/order_list_item_model.dart';
import 'package:yi_app/Services/auth_api_service.dart';

class OrderApiService {
  OrderApiService({Dio? dio}) : _dio = dio ?? Dio();

  static const String cancelOrderUrl = String.fromEnvironment(
    'LARAVEL_CANCEL_ORDER_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/orders/cancel',
  );

  static const String ordersUrl = String.fromEnvironment(
    'LARAVEL_ORDERS_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/orders',
  );

  static const String orderTrackingUrl = String.fromEnvironment(
    'LARAVEL_ORDER_TRACKING_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/all_orders',
  );

  static const String singleOrderTrackingUrl = String.fromEnvironment(
    'LARAVEL_SINGLE_ORDER_TRACKING_URL',
    defaultValue: '${AuthApiService.apiBaseUrl}/single_orders',
  );

  final Dio _dio;

  Future<OrderListResponseModel> fetchOrders({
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

  Future<OrderTrackingModel> fetchOrderTracking({
    required String sanctumToken,
    required int trackingId,
    bool isOrderTracking = true,
  }) async {
    final baseUrl = isOrderTracking ? orderTrackingUrl : singleOrderTrackingUrl;
    final url = '$baseUrl/$trackingId/courier-location';
    debugPrint('Fetch order tracking request: $url');

    try {
      final response = await _dio.get(
        url,
        options: _authOptions(sanctumToken),
      );
      debugPrint(
        'Fetch order tracking response: ${response.statusCode} ${response.data}',
      );

      final responseData = response.data;
      if (responseData is Map) {
        final data = responseData['data'];
        if (data is Map) {
          return OrderTrackingModel.fromJson(Map<dynamic, dynamic>.from(data));
        }
        return OrderTrackingModel.fromJson(
          Map<dynamic, dynamic>.from(responseData),
        );
      }

      throw StateError('Invalid order tracking response');
    } on DioException catch (exception) {
      debugPrint(
        'Fetch order tracking failed: ${exception.response?.statusCode} '
        '${exception.response?.data}',
      );
      rethrow;
    }
  }

  Future<Response<dynamic>> cancelOrder({
    required String sanctumToken,
    required int orderDetailId,
    required String reason,
  }) async {
    final payload = {
      'order_detail_id': orderDetailId,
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
    required String paymentMethod,
  }) async {
    const url = '${AuthApiService.apiBaseUrl}/payment/create-order';
    final payload = {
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

  OrderListResponseModel _extractOrders(dynamic responseData) {
    final emptyState = _extractEmptyOrderState(responseData);
    final rawOrders = _extractOrderListResponse(responseData);
    final orders = rawOrders
        .whereType<Map>()
        .map(
          (order) => OrderListItemModel.fromJson(
            Map<dynamic, dynamic>.from(order),
          ),
        )
        .toList();

    return OrderListResponseModel(
      orders: orders,
      emptyOrderLogo: emptyState.emptyOrderLogo,
      message: emptyState.message,
    );
  }

  List<dynamic> _extractOrderListResponse(dynamic responseData) {
    if (responseData is List) {
      return responseData;
    }

    if (responseData is Map) {
      final data = responseData['data'];
      if (data is List) return data;
      if (data is Map) {
        final dataOrders = data['orders'];
        if (dataOrders is List) return dataOrders;

        final dataPayload = data['payload'];
        if (dataPayload is List) return dataPayload;
      }

      final orders = responseData['orders'];
      if (orders is List) return orders;

      final payload = responseData['payload'];
      if (payload is List) return payload;
    }

    return const [];
  }

  _EmptyOrderState _extractEmptyOrderState(dynamic responseData) {
    if (responseData is! Map) return const _EmptyOrderState();

    final data = responseData['data'];
    final source = data is Map ? data : responseData;
    final isEmpty = source['is_empty'] == true ||
        source['isEmpty'] == true ||
        source['empty'] == true;
    if (!isEmpty) return const _EmptyOrderState();

    return _EmptyOrderState(
      emptyOrderLogo: source['empty_order_logo']?.toString() ??
          source['emptyOrderLogo']?.toString(),
      message: source['message']?.toString(),
    );
  }
}

class OrderListResponseModel {
  const OrderListResponseModel({
    required this.orders,
    this.emptyOrderLogo,
    this.message,
  });

  final List<OrderListItemModel> orders;
  final String? emptyOrderLogo;
  final String? message;
}

class _EmptyOrderState {
  const _EmptyOrderState({
    this.emptyOrderLogo,
    this.message,
  });

  final String? emptyOrderLogo;
  final String? message;
}

class OrderTrackingModel {
  const OrderTrackingModel({
    required this.courierName,
    required this.courierPhone,
    required this.locations,
  });

  final String courierName;
  final String courierPhone;
  final List<OrderTrackingLocationModel> locations;

  OrderTrackingLocationModel? get latestLocation {
    if (locations.isEmpty) return null;
    return locations.last;
  }

  factory OrderTrackingModel.fromJson(Map<dynamic, dynamic> json) {
    final rawLocations = json['locations'];
    final locations = rawLocations is List
        ? rawLocations
            .whereType<Map>()
            .map(
              (location) => OrderTrackingLocationModel.fromJson(
                Map<dynamic, dynamic>.from(location),
              ),
            )
            .toList()
        : const <OrderTrackingLocationModel>[];

    return OrderTrackingModel(
      courierName: json['courier_name']?.toString() ?? '',
      courierPhone: json['courier_phone']?.toString() ?? '',
      locations: locations,
    );
  }
}

class OrderTrackingLocationModel {
  const OrderTrackingLocationModel({
    required this.latitude,
    required this.longitude,
    required this.createdAt,
  });

  final double latitude;
  final double longitude;
  final String createdAt;

  factory OrderTrackingLocationModel.fromJson(Map<dynamic, dynamic> json) {
    return OrderTrackingLocationModel(
      latitude: _parseDouble(json['latitude']),
      longitude: _parseDouble(json['longitude']),
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

double _parseDouble(dynamic value) {
  if (value is double) return value;
  if (value is int) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}
