import 'package:flutter/foundation.dart';
import 'package:yi_app/Utils/laravel_image_url.dart';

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
    this.variantId,
    this.variantType,
    this.variantName,
    this.size,
    this.color,
    this.averageRating,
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
  /// The ID belongs to the variant table, not to ProductImage or Product.
  final int? variantId;
  /// Laravel returns either `fashion` or `other` for a variant-backed image.
  final String? variantType;
  final String? variantName;
  final String? size;
  final String? color;
  final double? averageRating;

  String? get variantLabel {
    final parts = <String>[
      if ((variantName ?? '').trim().isNotEmpty) variantName!.trim(),
      if ((size ?? '').trim().isNotEmpty) size!.trim(),
      if ((color ?? '').trim().isNotEmpty) color!.trim(),
    ];
    return parts.isEmpty ? null : parts.join(' / ');
  }

  factory FrontPageProductModel.fromJson(Map<dynamic, dynamic> json) {
    final rating = _readAverageRating(json);
    final productId = _readProductId(json);
    debugPrint(
      'Rating badge [front-page] product=$productId raw=${_rawRating(json)} parsed=$rating',
    );
    return FrontPageProductModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      productId: productId,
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
      imageUrl: resolveLaravelImageUrl(json['image_url'] ?? json['image']),
      variantId: _readOptionalInt(json['variant_id']),
      variantType: _readVariantType(json['variant_type']),
      variantName: _readOptionalText(json['variant_name']),
      size: _readOptionalText(json['size']),
      color: _readOptionalText(json['color']),
      averageRating: rating,
    );
  }
}

double? _readAverageRating(Map<dynamic, dynamic> json) {
  final product = json['product'];
  final sources = <Map<dynamic, dynamic>>[
    json,
    if (product is Map) Map<dynamic, dynamic>.from(product),
  ];
  for (final source in sources) {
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
  const keys = [
    'average_rating',
    'avg_rating',
    'averageRating',
    'rating_average',
    'reviews_avg_rating',
    'reviews_average_rating',
    'average_review_rating',
    'rating',
  ];
  for (final source in [json, if (json['product'] is Map) json['product'] as Map]) {
    for (final key in keys) {
      if (source[key] != null) return source[key];
    }
  }
  return null;
}

int? _readOptionalInt(dynamic value) {
  final parsed = int.tryParse(value?.toString() ?? '');
  return parsed != null && parsed > 0 ? parsed : null;
}

String? _readVariantType(dynamic value) {
  final type = value?.toString().trim().toLowerCase();
  return type == 'fashion' || type == 'other' ? type : null;
}

String? _readOptionalText(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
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
