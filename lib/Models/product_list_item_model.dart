class ProductListItemModel {
  const ProductListItemModel({
    required this.id,
    required this.productId,
    required this.productName,
    required this.brandName,
    required this.sellingPrice,
    required this.discountPercentage,
    required this.size,
    this.stock,
    this.imageUrl,
    this.createdAt,
  });

  final int id;
  final int productId;
  final String productName;
  final String brandName;
  final String sellingPrice;
  final String discountPercentage;
  final String size;
  final int? stock;
  final String? imageUrl;
  final DateTime? createdAt;

  factory ProductListItemModel.fromJson(Map<dynamic, dynamic> json) {
    return ProductListItemModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      productId: _readProductId(json),
      productName: json['product_name']?.toString() ?? '',
      brandName: json['brand_name']?.toString() ?? '',
      sellingPrice: json['selling_price']?.toString() ?? '',
      discountPercentage: json['discount_percentage']?.toString() ?? '',
      size: json['size']?.toString() ?? '',
      stock: _readStock(json),
      imageUrl: _readImageUrl(json),
      createdAt: _readCreatedAt(json),
    );
  }

  int get detailProductId => productId > 0 ? productId : id;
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

int _readProductId(Map<dynamic, dynamic> json) {
  for (final key in [
    'product_id',
    'productId',
    'id',
  ]) {
    final value = json[key];
    if (value == null) continue;

    final parsed = int.tryParse(value.toString());
    if (parsed != null && parsed > 0) {
      return parsed;
    }
  }

  final nestedProduct = json['product'];
  if (nestedProduct is Map) {
    return _readProductId(Map<dynamic, dynamic>.from(nestedProduct));
  }

  return 0;
}

String? _readImageUrl(Map<dynamic, dynamic> json) {
  final nestedProduct = json['product'];
  if (nestedProduct is Map) {
    final nestedImage = _readImageUrl(Map<dynamic, dynamic>.from(nestedProduct));
    if (nestedImage != null) return nestedImage;
  }

  for (final key in [
    'image_url',
    'primary_image',
    'image',
    'product_image',
    'thumbnail',
  ]) {
    final value = json[key];
    if (value == null) continue;

    final text = _extractImageUrl(value.toString().trim());
    if (text.isNotEmpty) return text;
  }

  return null;
}

String _extractImageUrl(String value) {
  if (value.isEmpty) return value;

  final markdownMatch = RegExp(r'^\[(.+)\]\((.+)\)$').firstMatch(value);
  if (markdownMatch != null) {
    final url = markdownMatch.group(2)?.trim() ?? '';
    if (url.isNotEmpty) return url;
  }

  return value;
}

DateTime? _readCreatedAt(Map<dynamic, dynamic> json) {
  for (final key in [
    'created_at',
    'createdAt',
    'created_on',
  ]) {
    final value = json[key];
    if (value == null) continue;

    final parsed = DateTime.tryParse(value.toString());
    if (parsed != null) return parsed;
  }

  return null;
}
