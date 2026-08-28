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
    required this.variantLabel,
    required this.variantName,
    required this.variantType,
    required this.quantity,
    required this.unitPrice,
    required this.mrp,
    required this.totalPrice,
    this.stock,
    this.imageUrl,
    this.variantId,
  });

  final int cartItemId;
  final int productId;
  final String productName;
  final String brandName;
  final String size;
  final String variantLabel;
  final String variantName;
  final String variantType;
  final int quantity;
  final double unitPrice;
  final double mrp;
  final double totalPrice;
  final int? stock;
  final String? imageUrl;
  final int? variantId;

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
      variantLabel: _readVariantLabel(json),
      variantName: _readVariantName(json),
      variantType: _readVariantType(json),
      variantId: _readVariantId(json),
      quantity: _parseQuantity(json),
      unitPrice: _parseDouble(
        json['unit_price'] ??
            json['price'] ??
            json['selling_price'] ??
            json['unitPrice'],
      ),
      mrp: _parseDouble(
        json['mrp'] ??
            json['regular_price'] ??
            json['price_mrp'] ??
            json['market_price'],
      ),
      totalPrice: _parseDouble(
        json['total_price'] ?? json['line_total'] ?? json['totalPrice'],
      ),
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
    this.distanceKm = 0,
    this.distanceLabel = '',
    required this.deliveryCharge,
    required this.platformFee,
    required this.carryBagFee,
    required this.lateNightCharge,
    required this.grandTotal,
  });

  final double subtotal;
  final double distanceKm;
  final String distanceLabel;
  final double deliveryCharge;
  final double platformFee;
  final double carryBagFee;
  final double lateNightCharge;
  final double grandTotal;

  factory CartPriceSummaryModel.fromJson(Map<dynamic, dynamic> json) {
    final rawDistance = json['distance_km'];
    final rawDistanceLabel = json['distance_label'];
    return CartPriceSummaryModel(
      subtotal: _parseDouble(json['subtotal']),
      distanceKm: _parseDistanceValue(rawDistance),
      distanceLabel: _readDistanceLabel(rawDistanceLabel) ??
          _readDistanceLabel(rawDistance) ??
          '',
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

double _parseDistanceValue(dynamic value) {
  if (value is num) return value.toDouble();

  final text = value?.toString().trim() ?? '';
  if (text.isEmpty) return 0;

  final normalized = text.toUpperCase();
  if (normalized.endsWith('KM')) {
    final kilometers = double.tryParse(
      normalized.substring(0, normalized.length - 2).trim(),
    );
    if (kilometers != null) return kilometers;
  }
  if (normalized.endsWith('M')) {
    final meters = double.tryParse(
      normalized.substring(0, normalized.length - 1).trim(),
    );
    if (meters != null) return meters / 1000;
  }

  return double.tryParse(text) ?? 0;
}

String? _readDistanceLabel(dynamic value) {
  if (value == null) return null;
  if (value is num) {
    return value < 1
        ? '${(value * 1000).round()} M'
        : '${value.toDouble().toStringAsFixed(1)} KM';
  }

  final text = value.toString().trim();
  if (text.isEmpty) return null;

  final normalized = text.toUpperCase();
  if (normalized.endsWith('M') || normalized.endsWith('KM')) {
    return normalized;
  }

  final parsed = double.tryParse(text);
  if (parsed == null) return text;

  return parsed < 1
      ? '${(parsed * 1000).round()} M'
      : '${parsed.toStringAsFixed(1)} KM';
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
    final value = _readScalarLabel(json[key]);
    if (value.isNotEmpty) return value;
  }

  final unitValue = _readScalarLabel(json['unit_value']);
  final unit = _readScalarLabel(json['unit']);
  final combinedUnit =
      [unitValue, unit].where((part) => part.isNotEmpty).join(' ');
  if (combinedUnit.isNotEmpty) return combinedUnit;

  for (final nestedKey in const [
    'product',
    'variant',
    'fashion_variant',
    'other_variant'
  ]) {
    final nested = json[nestedKey];
    if (nested is Map) {
      final nestedSize = _readSizeLabel(Map<dynamic, dynamic>.from(nested));
      if (nestedSize.isNotEmpty) return nestedSize;
    }
  }

  return '';
}

String _readVariantLabel(Map<dynamic, dynamic> json) {
  final labelKeys = [
    'variant_label',
    'unit_label',
    'display_label',
    'pack',
  ];

  for (final key in labelKeys) {
    final value = _readScalarLabel(json[key]);
    if (value.isNotEmpty) return value;
  }

  final directUnit = _readScalarLabel(json['unit']);
  if (directUnit.isNotEmpty) return directUnit;

  final directSize = _readScalarLabel(json['size']);
  if (directSize.isNotEmpty) return directSize;

  for (final nestedKey in const [
    'product',
    'variant',
    'fashion_variant',
    'other_variant'
  ]) {
    final nested = json[nestedKey];
    if (nested is Map) {
      final nestedLabel = _readVariantLabel(Map<dynamic, dynamic>.from(nested));
      if (nestedLabel.isNotEmpty) return nestedLabel;
    }
  }

  return '';
}

String _readVariantName(Map<dynamic, dynamic> json) {
  const directKeys = [
    'variant_name',
    'variantName',
  ];

  for (final key in directKeys) {
    final value = _readScalarLabel(json[key]);
    if (value.isNotEmpty) return value;
  }

  for (final nestedKey in const [
    'product',
    'variant',
    'fashion_variant',
    'other_variant'
  ]) {
    final nested = json[nestedKey];
    if (nested is Map) {
      final nestedName = _readVariantName(Map<dynamic, dynamic>.from(nested));
      if (nestedName.isNotEmpty) return nestedName;
    }
  }

  return '';
}

String _readScalarLabel(dynamic value) {
  if (value == null) return '';
  if (value is Map) {
    const labelKeys = [
      'label',
      'unit',
      'unit_name',
      'unit_label',
      'name',
      'title',
      'value',
      'pack',
    ];

    for (final key in labelKeys) {
      final nestedValue = _readScalarLabel(value[key]);
      if (nestedValue.isNotEmpty) return nestedValue;
    }

    return '';
  }

  final text = value.toString().trim();
  if (text.isEmpty) return '';
  if (text.startsWith('{') && text.endsWith('}')) return '';
  return text;
}

int _parseQuantity(Map<dynamic, dynamic> json) {
  for (final key in const [
    'quantity',
    'qty',
    'cart_quantity',
    'cart_item_quantity',
    'item_quantity',
  ]) {
    final value = json[key];
    final parsed = _parseIntNullable(value);
    if (parsed != null) return parsed;
  }

  return 0;
}

String _readVariantType(Map<dynamic, dynamic> json) {
  const fashionKeys = [
    'fashion_variant',
    'fashion_variant_id',
  ];
  const otherKeys = [
    'other_variant',
    'other_variant_id',
    'unit',
    'unit_value',
  ];

  for (final key in fashionKeys) {
    final value = json[key];
    if (value is Map || (value != null && value.toString().trim().isNotEmpty)) {
      return 'fashion';
    }
  }

  for (final key in otherKeys) {
    final value = json[key];
    if (value is Map || (value != null && value.toString().trim().isNotEmpty)) {
      return 'other';
    }
  }

  for (final nestedKey in const [
    'product',
    'variant',
    'fashion_variant',
    'other_variant'
  ]) {
    final nested = json[nestedKey];
    if (nested is Map) {
      final nestedMap = Map<dynamic, dynamic>.from(nested);
      final nestedVariantType = _readVariantType(nestedMap);
      if (nestedVariantType.isNotEmpty) return nestedVariantType;
    }
  }

  return '';
}

int? _readVariantId(Map<dynamic, dynamic> json) {
  for (final key in const [
    'fashion_variant_id',
    'other_variant_id',
    'variant_id',
  ]) {
    final value = json[key];
    final parsed = _parseIntNullable(value);
    if (parsed != null && parsed > 0) return parsed;
  }

  for (final nestedKey in const [
    'fashion_variant',
    'other_variant',
    'variant'
  ]) {
    final nested = json[nestedKey];
    if (nested is Map) {
      final nestedId = _readVariantId(Map<dynamic, dynamic>.from(nested));
      if (nestedId != null && nestedId > 0) return nestedId;
    }
  }

  return null;
}
