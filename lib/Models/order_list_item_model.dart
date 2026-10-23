class OrderListItemModel {
  const OrderListItemModel({
    required this.orderId,
    required this.orderNo,
    required this.totalAmount,
    required this.productCount,
    required this.productImages,
    required this.remainingProducts,
    this.orderStatus,
    this.orderDate,
    this.deliveredDate,
    this.paymentStatusId,
    this.paymentStatus,
    this.paymentMethod,
  });

  final int orderId;
  final String orderNo;
  final String totalAmount;
  final int productCount;
  final List<String> productImages;
  final int remainingProducts;
  final String? orderStatus;
  final String? orderDate;
  final String? deliveredDate;
  final int? paymentStatusId;
  final String? paymentStatus;
  final String? paymentMethod;

  factory OrderListItemModel.fromJson(Map<dynamic, dynamic> json) {
    final productImages = _parseImages(
      json['product_images'] ?? json['productImages'],
    );
    final fallbackImage = json['product_image']?.toString();

    return OrderListItemModel(
      orderId:
          _parseInt(json['order_id'] ?? json['id'] ?? json['orderId']) ?? 0,
      orderNo:
          json['order_no']?.toString() ?? json['orderNo']?.toString() ?? '',
      totalAmount: json['total_amount']?.toString() ?? '',
      productCount:
          _parseInt(json['product_count'] ?? json['productCount']) ?? 0,
      productImages: productImages.isNotEmpty
          ? productImages
          : (fallbackImage == null || fallbackImage.isEmpty
              ? const []
              : [fallbackImage]),
      remainingProducts:
          _parseInt(json['remaining_products'] ?? json['remainingProducts']) ??
              0,
      orderStatus: json['order_status']?.toString() ??
          json['orderStatus']?.toString(),
      orderDate: json['order_date']?.toString() ??
          json['orderDate']?.toString() ??
          json['ordered_at']?.toString() ??
          json['orderedAt']?.toString() ??
          json['created_at']?.toString() ??
          json['createdAt']?.toString(),
      deliveredDate: json['delivered_date']?.toString(),
      paymentStatusId: _parseInt(
        json['payment_status_id'] ?? json['paymentStatusId'],
      ),
      paymentStatus: json['payment_status']?.toString() ??
          json['paymentStatus']?.toString(),
      paymentMethod: json['payment_method']?.toString() ??
          json['paymentMethod']?.toString(),
    );
  }

  static int? _parseInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '');
  }

  static List<String> _parseImages(dynamic value) {
    if (value is List) {
      return value
          .map((item) => item?.toString() ?? '')
          .where((item) => item.isNotEmpty)
          .toList();
    }

    if (value is String && value.isNotEmpty) {
      return [value];
    }

    return const [];
  }
}
