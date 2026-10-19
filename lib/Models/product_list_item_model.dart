import 'package:flutter/foundation.dart';
import 'package:yi_app/Utils/laravel_image_url.dart';

class ProductListItemModel {
  const ProductListItemModel({
    required this.id,
    required this.productName,
    required this.brandName,
    required this.mrp,
    required this.sellingPrice,
    required this.discountPercentage,
    required this.size,
    this.brandId,
    this.stock,
    this.imageUrl,
    this.createdAt,
    this.averageRating,
    this.ratingCount,
  });

  final int id;
  final String productName;
  final String brandName;
  final String mrp;
  final String sellingPrice;
  final String discountPercentage;
  final String size;
  final int? brandId;
  final int? stock;
  final String? imageUrl;
  final DateTime? createdAt;
  final double? averageRating;
  final int? ratingCount;

  factory ProductListItemModel.fromJson(Map<dynamic, dynamic> json) {
    final productName = _readProductName(json);
    final rating = _readRating(json);
    final productId = _readProductId(json);
    debugPrint(
      'Rating badge [product-list] product=$productId raw=${_rawRating(json)} parsed=$rating',
    );
    return ProductListItemModel(
      id: productId,
      productName: productName,
      brandName: json['brand_name']?.toString() ?? '',
      mrp: _readPrice(json, ['mrp', 'regular_price', 'price_mrp']),
      sellingPrice:
          _readPrice(json, ['selling_price', 'sellingPrice', 'price']),
      discountPercentage: _readPrice(
        json,
        ['discount_percentage', 'discountPercentage'],
      ),
      size: _readSize(json),
      brandId: _readBrandId(json),
      stock: _readStock(json),
      imageUrl: _readImageUrl(json),
      createdAt: _readCreatedAt(json),
      averageRating: rating,
      ratingCount: _readInt(json, const ['rating_count', 'reviews_count']),
    );
  }

  int get detailProductId => id;
}

double? _readRating(Map<dynamic, dynamic> json) {
  for (final source in [json, if (json['product'] is Map) json['product'] as Map]) {
    for (final key in const [
      'average_rating',
      'avg_rating',
      'averageRating',
      'rating_average',
      'reviews_avg_rating',
      'reviews_average_rating',
      'average_review_rating',
      'rating',
    ]) {
      final value = double.tryParse(source[key]?.toString() ?? '');
      if (value != null && value > 0) return value;
    }
  }
  return null;
}

dynamic _rawRating(Map<dynamic, dynamic> json) {
  for (final source in [json, if (json['product'] is Map) json['product'] as Map]) {
    for (final key in const [
      'average_rating',
      'avg_rating',
      'averageRating',
      'rating_average',
      'reviews_avg_rating',
      'reviews_average_rating',
      'average_review_rating',
      'rating',
    ]) {
      if (source[key] != null) return source[key];
    }
  }
  return null;
}

int? _readInt(Map<dynamic, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = int.tryParse(json[key]?.toString() ?? '');
    if (value != null) return value;
  }
  return null;
}

int? _readBrandId(Map<dynamic, dynamic> json) {
  for (final key in const [
    'brand_id',
    'brandId',
  ]) {
    final parsed = int.tryParse(json[key]?.toString() ?? '');
    if (parsed != null && parsed > 0) return parsed;
  }

  final nestedBrand = json['brand'];
  if (nestedBrand is Map) {
    final parsed = int.tryParse(nestedBrand['id']?.toString() ?? '');
    if (parsed != null && parsed > 0) return parsed;
  }

  final nestedProduct = json['product'];
  if (nestedProduct is Map) {
    return _readBrandId(Map<dynamic, dynamic>.from(nestedProduct));
  }

  return null;
}

int _readProductId(Map<dynamic, dynamic> json) {
  for (final key in const [
    'product_detail_id',
    'productDetailId',
    'detail_product_id',
    'detail_id',
    'detailId',
    'product_id',
    'productId',
    'id',
  ]) {
    final value = json[key];
    final parsed = int.tryParse(value?.toString() ?? '');
    if (parsed != null && parsed > 0) return parsed;
  }

  final nestedProduct = json['product'];
  if (nestedProduct is Map) {
    final nestedId = _readProductId(Map<dynamic, dynamic>.from(nestedProduct));
    if (nestedId > 0) return nestedId;
  }

  return 0;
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

String _readPrice(Map<dynamic, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];
    if (value == null) continue;

    final text = value.toString().trim();
    if (text.isNotEmpty) return _normalizeNumberText(text);
  }

  return '';
}

String _readProductName(Map<dynamic, dynamic> json) {
  final baseName = json['product_name']?.toString().trim() ?? '';
  final variantName = [
    json['variant_name']?.toString(),
    json['other_variant_name']?.toString(),
    json['fashion_size']?.toString(),
    json['size']?.toString(),
  ]
      .where((value) {
        final text = value?.trim() ?? '';
        return text.isNotEmpty;
      })
      .map((value) => value!.trim())
      .join(' ');

  if (baseName.isNotEmpty) return baseName;
  return variantName;
}

String _readSize(Map<dynamic, dynamic> json) {
  final direct = json['size']?.toString().trim() ?? '';
  if (direct.isNotEmpty) return direct;

  final variant = json['variant'];
  if (variant is Map) {
    final variantMap = Map<dynamic, dynamic>.from(variant);
    final size = variantMap['size']?.toString().trim() ?? '';
    if (size.isNotEmpty) return size;

    final variantName = variantMap['variant_name']?.toString().trim() ?? '';
    if (variantName.isNotEmpty) return variantName;

    final unit = variantMap['unit']?.toString().trim() ?? '';
    if (unit.isNotEmpty) return unit;
  }

  return '';
}

String _normalizeNumberText(String text) {
  final parsed = double.tryParse(text.replaceAll(',', ''));
  if (parsed == null) return text;

  if (parsed == parsed.roundToDouble()) {
    return parsed.toStringAsFixed(0);
  }

  return parsed.toStringAsFixed(2);
}

String? _readImageUrl(Map<dynamic, dynamic> json) {
  final nestedProduct = json['product'];
  if (nestedProduct is Map) {
    final nestedImage =
        _readImageUrl(Map<dynamic, dynamic>.from(nestedProduct));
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
    if (url.isNotEmpty) return resolveLaravelImageUrl(url) ?? '';
  }

  return resolveLaravelImageUrl(value) ?? '';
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
