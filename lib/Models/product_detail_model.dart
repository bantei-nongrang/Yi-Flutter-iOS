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
    required this.otherVariants,
    this.stock,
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
  final List<ProductDetailVariantModel> otherVariants;
  final int? stock;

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

  factory ProductDetailModel.fromJson(Map<dynamic, dynamic> json) {
    final rawImages = json['images'];
    final fashionVariants = _readVariants(
      json['fashion_variants'],
      ProductDetailVariantType.fashion,
    );
    final otherVariants = _readVariants(
      json['other_variants'],
      ProductDetailVariantType.other,
    );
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
      images: rawImages is List
          ? rawImages
              .whereType<Map>()
              .map(ProductDetailImageModel.fromJson)
              .toList()
          : const [],
      fashionVariants: fashionVariants,
      otherVariants: otherVariants,
      stock: primaryVariant?.stock ?? _readStock(json),
    );
  }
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

enum ProductDetailVariantType {
  fashion,
  other,
}

class ProductDetailVariantModel {
  const ProductDetailVariantModel({
    required this.id,
    required this.type,
    required this.size,
    required this.unitValue,
    required this.unit,
    required this.sellingPrice,
    required this.discountPercentage,
    required this.stock,
    required this.isPrimary,
  });

  final int id;
  final ProductDetailVariantType type;
  final String size;
  final String unitValue;
  final String unit;
  final String sellingPrice;
  final String discountPercentage;
  final int? stock;
  final bool isPrimary;

  String get key {
    final typeName =
        type == ProductDetailVariantType.fashion ? 'fashion' : 'other';
    if (id > 0) return '$typeName:$id';

    return '$typeName:$label';
  }

  String get label {
    if (type == ProductDetailVariantType.fashion) {
      return size.isEmpty ? 'Default' : size;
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
      size: json['size']?.toString() ?? '',
      unitValue: json['unit_value']?.toString() ?? '',
      unit: json['unit']?.toString() ?? '',
      sellingPrice: json['selling_price']?.toString() ?? '',
      discountPercentage: json['discount_percentage']?.toString() ?? '',
      stock: _readStock(json),
      isPrimary:
          json['is_primary'] == true || json['is_primary']?.toString() == '1',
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
  });

  final String url;
  final bool isPrimary;

  factory ProductDetailImageModel.fromJson(Map<dynamic, dynamic> json) {
    return ProductDetailImageModel(
      url: json['url']?.toString() ?? '',
      isPrimary:
          json['is_primary'] == true || json['is_primary']?.toString() == '1',
    );
  }
}
