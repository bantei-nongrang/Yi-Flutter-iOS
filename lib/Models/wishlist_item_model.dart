import 'package:yi_app/Utils/laravel_image_url.dart';

class WishlistItemModel {
  const WishlistItemModel({
    required this.wishlistId,
    required this.productId,
    required this.productName,
    required this.productDescription,
    required this.brandName,
    required this.sellingPrice,
    required this.discountPercentage,
    this.imageUrl,
  });

  final int wishlistId;
  final int productId;
  final String productName;
  final String productDescription;
  final String brandName;
  final String sellingPrice;
  final String discountPercentage;
  final String? imageUrl;

  factory WishlistItemModel.fromJson(Map<dynamic, dynamic> json) {
    final product = _asMap(json['product']);

    return WishlistItemModel(
      wishlistId: int.tryParse(json['wishlist_id']?.toString() ?? '') ?? 0,
      productId: _parseInt(
        json['product_id'] ??
            json['productId'] ??
            json['id'] ??
            product['product_id'] ??
            product['productId'] ??
            product['id'],
      ),
      productName: json['product_name']?.toString() ??
          product['product_name']?.toString() ??
          '',
      productDescription: json['product_description']?.toString() ??
          product['product_description']?.toString() ??
          '',
      brandName: json['brand_name']?.toString() ??
          product['brand_name']?.toString() ??
          '',
      sellingPrice: json['selling_price']?.toString() ??
          product['selling_price']?.toString() ??
          '',
      discountPercentage: json['discount_percentage']?.toString() ??
          product['discount_percentage']?.toString() ??
          '',
      imageUrl: resolveLaravelImageUrl(
        json['image'] ??
            json['image_url'] ??
            product['image'] ??
            product['image_url'] ??
            product['primary_image'],
      ),
    );
  }

  static Map<dynamic, dynamic> _asMap(dynamic value) {
    if (value is Map) {
      return Map<dynamic, dynamic>.from(value);
    }

    return const <dynamic, dynamic>{};
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
