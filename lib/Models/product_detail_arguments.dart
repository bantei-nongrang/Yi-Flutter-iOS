class ProductDetailArguments {
  const ProductDetailArguments({
    required this.productId,
    this.productName,
    this.price,
    this.imageUrl,
    this.stock,
    this.size,
    this.showSize = false,
    this.variantId,
    this.variantType,
  });

  final int productId;
  final String? productName;
  final String? price;
  final String? imageUrl;
  final int? stock;
  final String? size;
  final bool showSize;
  final int? variantId;
  final String? variantType;
}
