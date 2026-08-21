class FrontPageProductModel {
  const FrontPageProductModel({
    required this.id,
    required this.productId,
    required this.productName,
    required this.price,
    required this.mrp,
    required this.description,
    required this.manufactureDate,
    required this.expiryDate,
    required this.slug,
    this.stock,
    this.imageUrl,
  });

  final int id;
  final int productId;
  final String productName;
  final String price;
  final String mrp;
  final String description;
  final String manufactureDate;
  final String expiryDate;
  final String slug;
  final int? stock;
  final String? imageUrl;

  factory FrontPageProductModel.fromJson(Map<dynamic, dynamic> json) {
    return FrontPageProductModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      productId: _readProductId(json),
      productName: json['product_name']?.toString() ?? '',
      price: _readPrice(json),
      mrp: _readMrp(json),
      description: json['description']?.toString() ??
          json['product_description']?.toString() ??
          '',
      manufactureDate: json['manufacture_date']?.toString() ?? '',
      expiryDate: json['expiry_date']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      stock: _readStock(json),
      imageUrl: json['image_url']?.toString() ?? json['image']?.toString(),
    );
  }
}

int _readProductId(Map<dynamic, dynamic> json) {
  for (final key in ['product_id', 'productId']) {
    final value = json[key];
    if (value == null) continue;

    final parsed = int.tryParse(value.toString());
    if (parsed != null) return parsed;
  }

  return 0;
}

String _readPrice(Map<dynamic, dynamic> json) {
  for (final key in ['price', 'selling_price', 'sellingPrice']) {
    final value = json[key];
    if (value == null) continue;

    final text = value.toString().trim();
    if (text.isNotEmpty) return text;
  }

  return '';
}

String _readMrp(Map<dynamic, dynamic> json) {
  for (final key in ['mrp', 'regular_price', 'price_mrp', 'market_price']) {
    final value = json[key];
    if (value == null) continue;

    final text = value.toString().trim();
    if (text.isNotEmpty) return text;
  }

  return '';
}

int? _readStock(Map<dynamic, dynamic> json) {
  for (final key in [
    'stock',
    'stock_quantity',
    'quantity',
    'available_stock',
    'available_quantity',
  ]) {
    final value = json[key];
    if (value == null) continue;

    final stock = int.tryParse(value.toString());
    if (stock != null) return stock;
  }

  return null;
}
