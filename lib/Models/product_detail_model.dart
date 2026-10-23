import 'package:yi_app/Utils/laravel_image_url.dart';
import 'package:yi_app/Models/product_list_item_model.dart';

class ProductDetailModel {
  const ProductDetailModel({
    required this.id,
    required this.productName,
    required this.productDescription,
    required this.brandName,
    required this.dealerPrice,
    required this.discountPercentage,
    required this.sellingPrice,
    required this.size,
    required this.unitValue,
    required this.unit,
    required this.manufactureDate,
    required this.expiryDate,
    required this.images,
    required this.fashionVariants,
    required this.fashionOptions,
    required this.otherVariants,
    required this.averageRating,
    required this.ratingCount,
    required this.reviews,
    required this.similarProducts,
    this.stock,
    this.shareUrl,
  });

  final int id;
  final String productName;
  final String productDescription;
  final String brandName;
  final String dealerPrice;
  final String discountPercentage;
  final String sellingPrice;
  final String size;
  final String unitValue;
  final String unit;
  final String manufactureDate;
  final String expiryDate;
  final List<ProductDetailImageModel> images;
  final List<ProductDetailVariantModel> fashionVariants;
  final List<ProductFashionOptionModel> fashionOptions;
  final List<ProductDetailVariantModel> otherVariants;
  final double averageRating;
  final int ratingCount;
  final List<ProductReviewModel> reviews;
  final List<ProductListItemModel> similarProducts;
  final int? stock;
  final String? shareUrl;

  List<ProductDetailVariantModel> get variants => [
        ...fashionVariants,
        ...otherVariants,
      ];

  ProductDetailVariantModel? get primaryVariant {
    for (final variant in variants) {
      if (variant.isPrimary) return variant;
    }

    return variants.isEmpty ? null : variants.first;
  }

  ProductDetailVariantModel? variantByKey(String? key) {
    if (key == null) return null;

    for (final variant in variants) {
      if (variant.key == key) return variant;
    }

    return null;
  }

  String? get primaryImageUrl {
    for (final image in images) {
      if (image.isPrimary) return image.url;
    }

    return images.isEmpty ? null : images.first.url;
  }

  List<ProductDetailImageModel> imagesForVariant(
    ProductDetailVariantModel? variant,
  ) {
    if (variant == null) return images;

    if (variant.images.isNotEmpty) return variant.images;

    final exact = images
        .where((image) => image.belongsToVariant(variant))
        .toList(growable: false);
    if (exact.isNotEmpty) return exact;

    final color = variant.color.trim().toLowerCase();
    if (color.isNotEmpty) {
      final byImageColor = images
          .where((image) => image.color.trim().toLowerCase() == color)
          .toList(growable: false);
      if (byImageColor.isNotEmpty) return byImageColor;

      final sameColorIds = fashionVariants
          .where((item) => item.color.trim().toLowerCase() == color)
          .map((item) => item.id)
          .where((id) => id > 0)
          .toSet();
      final bySameColorVariant = images
          .where(
            (image) =>
                image.fashionVariantId != null &&
                sameColorIds.contains(image.fashionVariantId),
          )
          .toList(growable: false);
      if (bySameColorVariant.isNotEmpty) return bySameColorVariant;
    }

    final unassigned =
        images.where((image) => image.isUnassigned).toList(growable: false);
    final hasAssignedImages = images.any((image) => !image.isUnassigned);
    if (hasAssignedImages && unassigned.isNotEmpty) return unassigned;

    if (!hasAssignedImages) return images;

    return const [];
  }

  factory ProductDetailModel.fromJson(Map<dynamic, dynamic> json) {
    final rawImages = json['images'] ?? json['product_images'];
    final fashionVariants = _readVariants(
      json['fashion_variants'],
      ProductDetailVariantType.fashion,
    );
    final fashionOptions = _readFashionOptions(
      json['fashion_options'] ?? json['fashionOptions'],
    );
    final otherVariants = _readVariants(
      json['other_variants'],
      ProductDetailVariantType.other,
    );
    final reviews = _readReviews(json['reviews']);
    final variants = [
      ...fashionVariants,
      ...otherVariants,
    ];
    final primaryVariant = _primaryVariant(variants);

    return ProductDetailModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      productName: json['product_name']?.toString() ?? '',
      productDescription: json['product_description']?.toString() ?? '',
      brandName: json['brand_name']?.toString() ?? '',
      dealerPrice: json['dealer_price']?.toString() ?? '',
      discountPercentage: primaryVariant?.discountPercentage ??
          json['discount_percentage']?.toString() ??
          '',
      sellingPrice: primaryVariant?.sellingPrice ??
          json['selling_price']?.toString() ??
          '',
      size: primaryVariant?.size ?? json['size']?.toString() ?? '',
      unitValue:
          primaryVariant?.unitValue ?? json['unit_value']?.toString() ?? '',
      unit: primaryVariant?.unit ?? json['unit']?.toString() ?? '',
      manufactureDate: json['manufacture_date']?.toString() ?? '',
      expiryDate: json['expiry_date']?.toString() ?? '',
      images: _readImages(rawImages),
      fashionVariants: fashionVariants,
      fashionOptions: fashionOptions,
      otherVariants: otherVariants,
      averageRating: double.tryParse(
            json['average_rating']?.toString() ?? '',
          ) ??
          0,
      ratingCount: int.tryParse(json['rating_count']?.toString() ?? '') ?? 0,
      reviews: reviews,
      similarProducts: _readSimilarProducts(
        json['similar_products'] ?? json['similarProducts'],
      ),
      stock: primaryVariant?.stock ?? _readStock(json),
      shareUrl: _readOptionalText(json['share_url'] ?? json['shareUrl']),
    );
  }
}

List<ProductListItemModel> _readSimilarProducts(dynamic rawProducts) {
  if (rawProducts is! List) return const [];

  return rawProducts
      .whereType<Map>()
      .map((json) => ProductListItemModel.fromJson(json))
      .where((product) => product.id > 0)
      .toList();
}

List<ProductDetailVariantModel> _readVariants(
  dynamic rawVariants,
  ProductDetailVariantType type,
) {
  if (rawVariants is! List) return const [];

  return rawVariants
      .whereType<Map>()
      .map((json) => ProductDetailVariantModel.fromJson(json, type))
      .toList();
}

List<ProductFashionOptionModel> _readFashionOptions(dynamic rawOptions) {
  if (rawOptions is! List) return const [];

  return rawOptions
      .whereType<Map>()
      .map(ProductFashionOptionModel.fromJson)
      .where((option) => option.colour.isNotEmpty && option.sizes.isNotEmpty)
      .toList();
}

class ProductFashionOptionModel {
  const ProductFashionOptionModel({
    required this.colour,
    required this.sizes,
  });

  final String colour;
  final List<ProductFashionSizeOptionModel> sizes;

  factory ProductFashionOptionModel.fromJson(Map<dynamic, dynamic> json) {
    return ProductFashionOptionModel(
      colour: (json['colour'] ?? json['color'])?.toString().trim() ?? '',
      sizes: _readFashionSizeOptions(json['sizes']),
    );
  }
}

class ProductFashionSizeOptionModel {
  const ProductFashionSizeOptionModel({
    required this.size,
    required this.fashionVariantId,
  });

  final String size;
  final int fashionVariantId;

  factory ProductFashionSizeOptionModel.fromJson(Map<dynamic, dynamic> json) {
    return ProductFashionSizeOptionModel(
      size: json['size']?.toString().trim() ?? '',
      fashionVariantId: _readInt(
        json,
        const ['fashion_variant_id', 'variant_id', 'id'],
      ),
    );
  }
}

List<ProductFashionSizeOptionModel> _readFashionSizeOptions(dynamic rawSizes) {
  if (rawSizes is! List) return const [];

  return rawSizes
      .whereType<Map>()
      .map(ProductFashionSizeOptionModel.fromJson)
      .where((option) => option.size.isNotEmpty && option.fashionVariantId > 0)
      .toList();
}

ProductDetailVariantModel? _primaryVariant(
  List<ProductDetailVariantModel> variants,
) {
  for (final variant in variants) {
    if (variant.isPrimary) return variant;
  }

  return variants.isEmpty ? null : variants.first;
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

String? _readOptionalText(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

List<ProductReviewModel> _readReviews(dynamic rawReviews) {
  if (rawReviews is! List) return const [];

  return rawReviews
      .whereType<Map>()
      .map((json) => ProductReviewModel.fromJson(json))
      .toList();
}

enum ProductDetailVariantType {
  fashion,
  other,
}

class ProductDetailVariantModel {
  const ProductDetailVariantModel({
    required this.id,
    required this.type,
    required this.variantName,
    required this.size,
    required this.color,
    required this.unitValue,
    required this.unit,
    required this.mrp,
    required this.sellingPrice,
    required this.discountPercentage,
    required this.stock,
    required this.isPrimary,
    this.images = const [],
  });

  final int id;
  final ProductDetailVariantType type;
  final String variantName;
  final String size;
  final String color;
  final String unitValue;
  final String unit;
  final String mrp;
  final String sellingPrice;
  final String discountPercentage;
  final int? stock;
  final bool isPrimary;
  final List<ProductDetailImageModel> images;

  String get key {
    final typeName =
        type == ProductDetailVariantType.fashion ? 'fashion' : 'other';
    if (id > 0) return '$typeName:$id';

    return '$typeName:$label';
  }

  String get label {
    final name = variantName.trim();
    if (name.isNotEmpty) return name;

    if (type == ProductDetailVariantType.fashion) {
      final parts = [
        if (color.isNotEmpty) color,
        if (size.isNotEmpty) size,
      ];
      return parts.isEmpty ? 'Default' : parts.join(' / ');
    }

    final value = [unitValue, unit]
        .where((part) => part.trim().isNotEmpty)
        .join(' ')
        .trim();
    return value.isEmpty ? 'Default' : value;
  }

  String get cartSizeLabel => label == 'Default' ? '' : label;

  factory ProductDetailVariantModel.fromJson(
    Map<dynamic, dynamic> json,
    ProductDetailVariantType type,
  ) {
    final variantId = type == ProductDetailVariantType.fashion
        ? _readInt(json, const [
            'fashion_variant_id',
            'variant_id',
            'id',
          ])
        : _readInt(json, const [
            'other_variant_id',
            'variant_id',
            'id',
          ]);

    return ProductDetailVariantModel(
      id: variantId,
      type: type,
      variantName: json['variant_name']?.toString() ??
          json['variantName']?.toString() ??
          '',
      size: json['size']?.toString() ?? '',
      color: json['color']?.toString() ?? json['colour']?.toString() ?? '',
      unitValue: json['unit_value']?.toString() ?? '',
      unit: json['unit']?.toString() ?? '',
      mrp: json['mrp']?.toString() ?? '',
      sellingPrice: json['selling_price']?.toString() ?? '',
      discountPercentage: json['discount_percentage']?.toString() ?? '',
      stock: _readStock(json),
      isPrimary:
          json['is_primary'] == true || json['is_primary']?.toString() == '1',
      images: _readVariantImages(json, type),
    );
  }
}

int _readInt(Map<dynamic, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];
    if (value == null) continue;

    final parsed = int.tryParse(value.toString());
    if (parsed != null) return parsed;
  }

  return 0;
}

class ProductDetailImageModel {
  const ProductDetailImageModel({
    required this.url,
    required this.isPrimary,
    this.variantId,
    this.variantType,
    this.fashionVariantId,
    this.otherVariantId,
    this.color = '',
  });

  final String url;
  final bool isPrimary;
  final int? variantId;
  final String? variantType;
  final int? fashionVariantId;
  final int? otherVariantId;
  final String color;

  bool get isUnassigned =>
      (variantId == null || variantId! <= 0) &&
      (fashionVariantId == null || fashionVariantId! <= 0) &&
      (otherVariantId == null || otherVariantId! <= 0);

  bool belongsToVariant(ProductDetailVariantModel variant) {
    if (variant.id <= 0) return false;

    if (variant.type == ProductDetailVariantType.fashion) {
      if (fashionVariantId == variant.id) return true;
      if (variantType == 'fashion' && variantId == variant.id) return true;
      return false;
    }

    if (otherVariantId == variant.id) return true;
    if (variantType == 'other' && variantId == variant.id) return true;
    return false;
  }

  factory ProductDetailImageModel.fromJson(Map<dynamic, dynamic> json) {
    final nestedFashion = _asMap(
      json['product_fashion'] ??
          json['productFashion'] ??
          json['fashion_variant'] ??
          json['fashionVariant'],
    );
    final nestedOther = _asMap(
      json['product_other_item'] ??
          json['productOtherItem'] ??
          json['other_variant'] ??
          json['otherVariant'],
    );
    final fashionVariantId = _readOptionalInt(json, const [
          'product_fashion_id',
          'productFashionId',
          'fashion_variant_id',
          'fashionVariantId',
        ]) ??
        _readOptionalInt(nestedFashion ?? const {}, const ['id', 'variant_id']);
    final otherVariantId = _readOptionalInt(json, const [
          'product_other_item_id',
          'productOtherItemId',
          'other_variant_id',
          'otherVariantId',
        ]) ??
        _readOptionalInt(nestedOther ?? const {}, const ['id', 'variant_id']);
    final variantType = _readVariantType(
      json['variant_type'] ?? json['variantType'],
      fashionVariantId: fashionVariantId,
      otherVariantId: otherVariantId,
    );

    return ProductDetailImageModel(
      url: resolveLaravelImageUrl(
            json['url'] ?? json['image_url'] ?? json['image'],
          ) ??
          '',
      isPrimary:
          json['is_primary'] == true || json['is_primary']?.toString() == '1',
      variantId: _readOptionalInt(json, const ['variant_id', 'variantId']) ??
          (variantType == 'fashion' ? fashionVariantId : otherVariantId),
      variantType: variantType,
      fashionVariantId: fashionVariantId,
      otherVariantId: otherVariantId,
      color: (json['color'] ??
                  json['colour'] ??
                  nestedFashion?['color'] ??
                  nestedFashion?['colour'] ??
                  nestedOther?['color'] ??
                  nestedOther?['colour'])
              ?.toString()
              .trim() ??
          '',
    );
  }
}

List<ProductDetailImageModel> _readImages(dynamic rawImages) {
  if (rawImages is! List) return const [];

  return rawImages
      .whereType<Map>()
      .map(ProductDetailImageModel.fromJson)
      .where((image) => image.url.isNotEmpty)
      .toList();
}

List<ProductDetailImageModel> _readVariantImages(
  Map<dynamic, dynamic> json,
  ProductDetailVariantType type,
) {
  final variantId = _readOptionalInt(json, const ['id', 'variant_id']);
  final variantType =
      type == ProductDetailVariantType.fashion ? 'fashion' : 'other';
  final nested = _readImages(json['images'] ?? json['product_images']);
  if (nested.isNotEmpty) {
    return nested
        .map(
          (image) => ProductDetailImageModel(
            url: image.url,
            isPrimary: image.isPrimary,
            variantId: image.variantId ?? variantId,
            variantType: image.variantType ?? variantType,
            fashionVariantId: type == ProductDetailVariantType.fashion
                ? (image.fashionVariantId ?? variantId)
                : image.fashionVariantId,
            otherVariantId: type == ProductDetailVariantType.other
                ? (image.otherVariantId ?? variantId)
                : image.otherVariantId,
            color: image.color.isNotEmpty
                ? image.color
                : json['color']?.toString() ?? json['colour']?.toString() ?? '',
          ),
        )
        .toList();
  }

  final url = resolveLaravelImageUrl(
    json['image_url'] ?? json['image'] ?? json['product_image'],
  );
  if (url == null || url.isEmpty) return const [];

  return [
    ProductDetailImageModel(
      url: url,
      isPrimary: true,
      variantId: variantId,
      variantType: variantType,
      fashionVariantId:
          type == ProductDetailVariantType.fashion ? variantId : null,
      otherVariantId: type == ProductDetailVariantType.other ? variantId : null,
      color: json['color']?.toString() ?? json['colour']?.toString() ?? '',
    ),
  ];
}

Map<dynamic, dynamic>? _asMap(dynamic value) {
  if (value is Map) return Map<dynamic, dynamic>.from(value);
  return null;
}

String? _readVariantType(
  dynamic value, {
  int? fashionVariantId,
  int? otherVariantId,
}) {
  final type = value?.toString().trim().toLowerCase();
  if (type == 'fashion' || type == 'other') return type;
  if (fashionVariantId != null && fashionVariantId > 0) return 'fashion';
  if (otherVariantId != null && otherVariantId > 0) return 'other';
  return null;
}

class ProductReviewModel {
  const ProductReviewModel({
    required this.id,
    required this.userId,
    required this.customerName,
    required this.rating,
    required this.review,
    required this.createdAt,
  });

  final int id;
  final int? userId;
  final String customerName;
  final double rating;
  final String review;
  final String createdAt;

  ProductReviewModel copyWith({
    double? rating,
    String? review,
  }) {
    return ProductReviewModel(
      id: id,
      userId: userId,
      customerName: customerName,
      rating: rating ?? this.rating,
      review: review ?? this.review,
      createdAt: createdAt,
    );
  }

  factory ProductReviewModel.fromJson(Map<dynamic, dynamic> json) {
    return ProductReviewModel(
      id: _readInt(json, const ['id']),
      userId: _readOptionalInt(json, const ['user_id', 'userId']),
      customerName: json['customer_name']?.toString() ?? '',
      rating: double.tryParse(json['rating']?.toString() ?? '') ?? 0,
      review: json['review']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

int? _readOptionalInt(Map<dynamic, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];
    if (value == null) continue;

    final parsed = int.tryParse(value.toString());
    if (parsed != null) return parsed;
  }

  return null;
}
