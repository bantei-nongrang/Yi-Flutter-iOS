class OrderListItemModel {
  const OrderListItemModel({
    required this.orderId,
    required this.orderNo,
    required this.status,
    required this.totalAmount,
    required this.productCount,
    required this.productImages,
    required this.remainingProducts,
    this.deliveredDate,
  });

  final int orderId;
  final String orderNo;
  final String status;
  final String totalAmount;
  final int productCount;
  final List<String> productImages;
  final int remainingProducts;
  final String? deliveredDate;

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
      status: _extractOrderStatus(
        json['status'] ?? json['order_status'] ?? json['orderStatus'],
      ),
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
      deliveredDate: json['delivered_date']?.toString(),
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

String _extractOrderStatus(dynamic value) {
  final raw = value?.toString().trim() ?? '';
  if (raw.isEmpty) return '';

  return raw.replaceAll('_', ' ').replaceAll('-', ' ');
}
