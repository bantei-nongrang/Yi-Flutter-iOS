class CartSummaryModel {
  const CartSummaryModel({
    required this.items,
    required this.summary,
  });

  final List<CartSummaryItemModel> items;
  final CartPriceSummaryModel summary;

  int get totalItems {
    return items.fold(0, (total, item) => total + item.quantity);
  }

  factory CartSummaryModel.fromJson(Map<dynamic, dynamic> json) {
    final rawItems = json['cart_items'] ?? json['items'] ?? json['data'];
    return CartSummaryModel(
      items: CartSummaryItemModel.listFromJson(rawItems),
      summary: CartPriceSummaryModel.fromJson(
        json['summary'] is Map ? json['summary'] as Map : const {},
      ),
    );
  }
}

class CartSummaryItemModel {
  const CartSummaryItemModel({
    required this.cartItemId,
    required this.productId,
    required this.productName,
    required this.brandName,
    required this.size,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    this.stock,
    this.imageUrl,
  });

  final int cartItemId;
  final int productId;
  final String productName;
  final String brandName;
  final String size;
  final int quantity;
  final double unitPrice;
  final double totalPrice;
  final int? stock;
  final String? imageUrl;

  static List<CartSummaryItemModel> listFromJson(dynamic rawItems) {
    return rawItems is List
        ? rawItems.whereType<Map>().map(CartSummaryItemModel.fromJson).toList()
        : const [];
  }

  factory CartSummaryItemModel.fromJson(Map<dynamic, dynamic> json) {
    return CartSummaryItemModel(
      cartItemId: _parseInt(json['cart_item_id']),
      productId: _parseInt(json['product_id']),
      productName: json['product_name']?.toString() ?? '',
      brandName: json['brand_name']?.toString() ?? '',
      size: _readSizeLabel(json),
      quantity: _parseInt(json['quantity']),
      unitPrice: _parseDouble(json['unit_price']),
      totalPrice: _parseDouble(json['total_price'] ?? json['line_total']),
      stock: _parseIntNullable(
        json['stock'] ?? json['stock_quantity'] ?? json['available_stock'],
      ),
      imageUrl: json['image_url']?.toString(),
    );
  }
}

class CartPriceSummaryModel {
  const CartPriceSummaryModel({
    required this.subtotal,
    required this.distanceKm,
    required this.deliveryCharge,
    required this.platformFee,
    required this.carryBagFee,
    required this.lateNightCharge,
    required this.grandTotal,
  });

  final double subtotal;
  final double distanceKm;
  final double deliveryCharge;
  final double platformFee;
  final double carryBagFee;
  final double lateNightCharge;
  final double grandTotal;

  factory CartPriceSummaryModel.fromJson(Map<dynamic, dynamic> json) {
    return CartPriceSummaryModel(
      subtotal: _parseDouble(json['subtotal']),
      distanceKm: _parseDouble(json['distance_km']),
      deliveryCharge: _parseDouble(json['delivery_charge']),
      platformFee: _parseDouble(json['platform_fee']),
      carryBagFee: _parseDouble(json['carry_bag_fee']),
      lateNightCharge: _parseDouble(json['late_night_charge']),
      grandTotal: _parseDouble(json['grand_total']),
    );
  }
}

int _parseInt(dynamic value) {
  if (value is int) return value;
  if (value is double) return value.round();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

int? _parseIntNullable(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is double) return value.round();
  return int.tryParse(value.toString());
}

double _parseDouble(dynamic value) {
  if (value is double) return value;
  if (value is int) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

String _readSizeLabel(Map<dynamic, dynamic> json) {
  const directKeys = [
    'size',
    'variant_name',
    'variant_size',
    'cart_size',
    'label',
  ];

  for (final key in directKeys) {
    final value = json[key]?.toString().trim() ?? '';
    if (value.isNotEmpty) return value;
  }

  final unitValue = json['unit_value']?.toString().trim() ?? '';
  final unit = json['unit']?.toString().trim() ?? '';
  final combinedUnit = [unitValue, unit].where((part) => part.isNotEmpty).join(' ');
  if (combinedUnit.isNotEmpty) return combinedUnit;

  for (final nestedKey in const ['product', 'variant', 'fashion_variant', 'other_variant']) {
    final nested = json[nestedKey];
    if (nested is Map) {
      final nestedSize = _readSizeLabel(Map<dynamic, dynamic>.from(nested));
      if (nestedSize.isNotEmpty) return nestedSize;
    }
  }

  return '';
}
