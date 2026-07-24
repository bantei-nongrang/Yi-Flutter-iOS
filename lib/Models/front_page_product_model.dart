class FrontPageProductModel {
  const FrontPageProductModel({
    required this.id,
    required this.productId,
    required this.productName,
    required this.price,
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
  final String description;
  final String manufactureDate;
  final String expiryDate;
  final String slug;
  final int? stock;
  final String? imageUrl;

  factory FrontPageProductModel.fromJson(Map<dynamic, dynamic> json) {
    return FrontPageProductModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      productId: int.tryParse(json['product_id']?.toString() ?? '') ?? 0,
      productName: json['product_name']?.toString() ?? '',
      price: json['price']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      manufactureDate: json['manufacture_date']?.toString() ?? '',
      expiryDate: json['expiry_date']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      stock: _readStock(json),
      imageUrl: json['image_url']?.toString(),
    );
  }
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
