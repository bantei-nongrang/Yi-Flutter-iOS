class OrderDetailModel {
  const OrderDetailModel({
    required this.orderId,
    required this.orderNo,
    required this.orderStatus,
    required this.orderedAt,
    required this.deliveryTime,
    required this.trackOrder,
    required this.paymentMethod,
    required this.productCount,
    required this.product,
    required this.products,
    required this.address,
    required this.summary,
    this.cancelReason,
  });

  final int orderId;
  final String orderNo;
  final String orderStatus;
  final String orderedAt;
  final String deliveryTime;
  final bool trackOrder;
  final String paymentMethod;
  final int productCount;
  final String? cancelReason;
  final OrderDetailProductModel product;
  final List<OrderDetailProductModel> products;
  final OrderDetailAddressModel address;
  final OrderDetailSummaryModel summary;

  factory OrderDetailModel.fromJson(Map<dynamic, dynamic> json) {
    final products = _parseProducts(json['products'] ?? json['items']);
    final fallbackProduct = json['product'] is Map
        ? OrderDetailProductModel.fromJson(
            Map<dynamic, dynamic>.from(json['product']),
          )
        : OrderDetailProductModel.empty();
    final resolvedProducts = products.isNotEmpty ? products : [fallbackProduct];
    final fallbackProductCount = products.isNotEmpty
        ? products.length
        : (fallbackProduct.productId > 0 ? 1 : 0);

    return OrderDetailModel(
      orderId: _parseInt(json['order_id'] ?? json['orderId'] ?? json['id']),
      orderNo: json['order_no']?.toString() ?? json['orderNo']?.toString() ?? '',
      orderStatus: _extractOrderStatus(
        json['order_status'] ??
            json['status'] ??
            json['orderStatus'] ??
            json['order_status_name'] ??
            json['order_status_id'] ??
            json['orderStatusId'],
      ),
      cancelReason: json['cancel_reason']?.toString(),
      orderedAt: json['ordered_at']?.toString() ?? '',
      deliveryTime: json['delivery_time']?.toString() ?? '',
      trackOrder: _parseBool(json['track_order'] ?? json['trackOrder']),
      paymentMethod: json['payment_method']?.toString() ?? '',
      productCount:
          _parseNullableInt(json['product_count'] ?? json['productCount']) ??
              fallbackProductCount,
      product: resolvedProducts.first,
      products: resolvedProducts,
      address: OrderDetailAddressModel.fromJson(
        json['address'] is Map
            ? Map<dynamic, dynamic>.from(json['address'])
            : const <dynamic, dynamic>{},
      ),
      summary: OrderDetailSummaryModel.fromJson(
        json['summary'] is Map
            ? Map<dynamic, dynamic>.from(json['summary'])
            : const <dynamic, dynamic>{},
      ),
    );
  }
}

class OrderDetailProductModel {
  const OrderDetailProductModel({
    required this.orderDetailId,
    required this.productId,
    required this.productName,
    required this.productImage,
    required this.orderStatus,
    required this.deliveredDate,
    required this.deliveryTime,
    required this.trackProduct,
    required this.cancelReason,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    this.fashionVariant,
    this.otherVariant,
  });

  final int? orderDetailId;
  final int productId;
  final String productName;
  final String? productImage;
  final String orderStatus;
  final String? deliveredDate;
  final String? deliveryTime;
  final bool trackProduct;
  final String? cancelReason;
  final int quantity;
  final String unitPrice;
  final String totalPrice;
  final OrderDetailVariantModel? fashionVariant;
  final OrderDetailVariantModel? otherVariant;

  factory OrderDetailProductModel.empty() {
    return const OrderDetailProductModel(
      orderDetailId: null,
      productId: 0,
      productName: '',
      productImage: null,
      orderStatus: '',
      deliveredDate: null,
      deliveryTime: null,
      trackProduct: false,
      cancelReason: null,
      quantity: 0,
      unitPrice: '',
      totalPrice: '',
    );
  }

  factory OrderDetailProductModel.fromJson(Map<dynamic, dynamic> json) {
    return OrderDetailProductModel(
      orderDetailId: _parseNullableInt(
        json['order_detail_id'] ??
            json['orderDetailId'] ??
            json['order_item_id'] ??
            json['orderItemId'],
      ),
      productId: _parseInt(json['product_id'] ?? json['id']),
      productName: json['product_name']?.toString() ?? '',
      productImage: json['product_image']?.toString(),
      orderStatus: _extractOrderStatus(
        json['order_status'] ??
            json['orderStatus'] ??
            json['status'] ??
            json['order_status_id'] ??
            json['orderStatusId'],
      ),
      deliveredDate: json['delivered_date']?.toString(),
      deliveryTime: json['delivery_time']?.toString(),
      trackProduct: _parseBool(json['track_product'] ?? json['trackProduct']),
      cancelReason: json['cancel_reason']?.toString(),
      quantity: _parseInt(json['quantity']),
      unitPrice: json['unit_price']?.toString() ?? '',
      totalPrice: json['total_price']?.toString() ?? '',
      fashionVariant: json['fashion_variant'] is Map
          ? OrderDetailVariantModel.fromJson(
              Map<dynamic, dynamic>.from(json['fashion_variant']),
            )
          : null,
      otherVariant: json['other_variant'] is Map
          ? OrderDetailVariantModel.fromJson(
              Map<dynamic, dynamic>.from(json['other_variant']),
            )
          : null,
    );
  }
}

List<OrderDetailProductModel> _parseProducts(dynamic value) {
  if (value is List) {
    return value
        .whereType<Map>()
        .map(
          (item) => OrderDetailProductModel.fromJson(
            Map<dynamic, dynamic>.from(item),
          ),
        )
        .toList();
  }

  if (value is Map) {
    return [
      OrderDetailProductModel.fromJson(Map<dynamic, dynamic>.from(value)),
    ];
  }

  return const [];
}

class OrderDetailVariantModel {
  const OrderDetailVariantModel({
    required this.id,
    required this.label,
    required this.unitValue,
    required this.unit,
  });

  final int id;
  final String label;
  final String unitValue;
  final String unit;

  factory OrderDetailVariantModel.fromJson(Map<dynamic, dynamic> json) {
    return OrderDetailVariantModel(
      id: _parseInt(json['id'] ?? json['variant_id']),
      label: json['size']?.toString() ??
          json['variant_name']?.toString() ??
          '',
      unitValue: json['unit_value']?.toString() ?? '',
      unit: json['unit']?.toString() ?? '',
    );
  }
}

class OrderDetailAddressModel {
  const OrderDetailAddressModel({
    required this.fullName,
    required this.mobileNumber,
    required this.addressLine1,
    required this.addressLine2,
    required this.locality,
    required this.district,
    required this.pinCode,
  });

  final String fullName;
  final String mobileNumber;
  final String addressLine1;
  final String addressLine2;
  final String locality;
  final String district;
  final String pinCode;

  factory OrderDetailAddressModel.fromJson(Map<dynamic, dynamic> json) {
    return OrderDetailAddressModel(
      fullName: json['full_name']?.toString() ?? '',
      mobileNumber: json['mobile_number']?.toString() ??
          json['phone_number']?.toString() ??
          '',
      addressLine1: json['address_line_1']?.toString() ?? '',
      addressLine2: json['address_line_2']?.toString() ?? '',
      locality: json['locality']?.toString() ?? '',
      district: json['district']?.toString() ?? '',
      pinCode: json['pin_code']?.toString() ?? '',
    );
  }
}

class OrderDetailSummaryModel {
  const OrderDetailSummaryModel({
    required this.subtotal,
    required this.deliveryCharge,
    required this.platformFee,
    required this.carryBagFee,
    required this.lateNightCharge,
    required this.totalAmount,
  });

  final String subtotal;
  final String deliveryCharge;
  final String platformFee;
  final String carryBagFee;
  final String lateNightCharge;
  final String totalAmount;

  factory OrderDetailSummaryModel.fromJson(Map<dynamic, dynamic> json) {
    return OrderDetailSummaryModel(
      subtotal: json['subtotal']?.toString() ?? '',
      deliveryCharge: json['delivery_charge']?.toString() ?? '',
      platformFee: json['platform_fee']?.toString() ?? '',
      carryBagFee: json['carry_bag_fee']?.toString() ?? '',
      lateNightCharge: json['late_night_charge']?.toString() ?? '',
      totalAmount: json['total_amount']?.toString() ?? '',
    );
  }
}

int _parseInt(dynamic value) {
  if (value is int) return value;
  if (value is double) return value.round();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

int? _parseNullableInt(dynamic value) {
  if (value is int) return value;
  if (value is double) return value.round();
  return int.tryParse(value?.toString() ?? '');
}

bool _parseBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;

  final normalized = value?.toString().trim().toLowerCase() ?? '';
  return normalized == 'true' || normalized == '1' || normalized == 'yes';
}

String _extractOrderStatus(dynamic value) {
  final resolvedValue = value is Map
      ? value['order_status'] ??
          value['status'] ??
          value['name'] ??
          value['label'] ??
          value['id']
      : value;
  final raw = resolvedValue?.toString().trim() ?? '';
  if (raw.isEmpty) return '';

  if (raw == '5') return 'Delivered';
  if (raw == '6') return 'Cancelled';

  return raw.replaceAll('_', ' ').replaceAll('-', ' ');
}
