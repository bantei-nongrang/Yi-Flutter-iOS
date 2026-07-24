import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Models/product_detail_model.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/cart_api_service.dart';
import 'package:yi_app/Services/product_api_service.dart';

Widget buildAddToCartButton({
  required int productId,
  required String productName,
  required String price,
  int? variantId,
  String? variantType,
  String? imageUrl,
  int? stock,
  String? size,
}) {
  final isOutOfStock = stock != null && stock <= 0;

  return Builder(
    builder: (context) {
      final label = isOutOfStock ? 'Out of stock' : 'Add';

      return InkWell(
        splashColor: Colors.black12,
        borderRadius: BorderRadius.circular(8),
        onTap: isOutOfStock
            ? null
            : () async {
                final token = await AuthTokenStorage().readSanctumToken();
                if (token == null || token.isEmpty) {
                  Fluttertoast.showToast(
                    msg: 'Please login to add items',
                    backgroundColor: Colors.white,
                    textColor: Colors.black,
                    gravity: ToastGravity.BOTTOM,
                  );
                  return;
                }

                try {
                  final resolvedVariant = await _resolveCartVariant(
                    productId: productId,
                    variantId: variantId,
                    variantType: variantType,
                    price: price,
                    stock: stock,
                    size: size,
                  );

                  if (resolvedVariant == null) {
                    Fluttertoast.showToast(
                      msg: size == null || size.trim().isEmpty
                          ? 'Please select a size'
                          : 'Variant is required for this product',
                      backgroundColor: Colors.white,
                      textColor: Colors.black,
                      gravity: ToastGravity.BOTTOM,
                    );
                    return;
                  }

                  await CartApiService().addItem(
                    sanctumToken: token,
                    productId: productId,
                    fashionVariantId: resolvedVariant.type == 'fashion'
                        ? resolvedVariant.id
                        : null,
                    otherVariantId: resolvedVariant.type == 'other'
                        ? resolvedVariant.id
                        : null,
                  );

                  if (!context.mounted) return;

                  final added = context.read<CartProvider>().addItem(
                        productId: productId,
                        productName: productName,
                        price: resolvedVariant.price,
                        variantId: resolvedVariant.id,
                        variantType: resolvedVariant.type,
                        imageUrl: imageUrl,
                        stock: resolvedVariant.stock,
                        size: resolvedVariant.size,
                      );

                  Fluttertoast.showToast(
                    msg: added ? 'Product Added To Cart' : 'Out of stock',
                    backgroundColor: Colors.white,
                    textColor: Colors.black,
                    gravity: ToastGravity.BOTTOM,
                  );
                } on DioException catch (exception) {
                  final message = exception.response?.data is Map
                      ? exception.response?.data['message']?.toString()
                      : null;
                  final statusCode = exception.response?.statusCode;

                  Fluttertoast.showToast(
                    msg: statusCode == 401 || statusCode == 403
                        ? 'Session expired. Please login again.'
                        : message ?? 'Could not add item to cart',
                    backgroundColor: Colors.white,
                    textColor: Colors.black,
                    gravity: ToastGravity.BOTTOM,
                  );
                  return;
                } catch (_) {
                  Fluttertoast.showToast(
                    msg: 'Could not add item to cart',
                    backgroundColor: Colors.white,
                    textColor: Colors.black,
                    gravity: ToastGravity.BOTTOM,
                  );
                  return;
                }
              },
        child: Container(
          width: isOutOfStock ? 92 : 52,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isOutOfStock ? Colors.grey : Colors.transparent,
            borderRadius: BorderRadius.circular(8.0),
            border: Border.all(
              color: isOutOfStock ? Colors.grey : Colors.black,
              width: 1,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isOutOfStock ? Colors.white : Colors.black,
            ),
          ),
        ),
      );
    },
  );
}

Future<_ResolvedCartVariant?> _resolveCartVariant({
  required int productId,
  required String price,
  required int? variantId,
  required String? variantType,
  required int? stock,
  required String? size,
}) async {
  if (variantId != null &&
      variantId > 0 &&
      (variantType == 'fashion' || variantType == 'other')) {
    return _ResolvedCartVariant(
      id: variantId,
      type: variantType!,
      price: price,
      stock: stock,
      size: size,
    );
  }

  final detail = await ProductApiService().fetchProductDetail(productId);
  final primaryVariant = detail.primaryVariant;
  if (primaryVariant == null || primaryVariant.id <= 0) return null;

  if ((size == null || size.trim().isEmpty) && _requiresSizeSelection(detail)) {
    return null;
  }

  return _ResolvedCartVariant(
    id: primaryVariant.id,
    type: primaryVariant.type == ProductDetailVariantType.fashion
        ? 'fashion'
        : 'other',
    price: primaryVariant.sellingPrice.isNotEmpty
        ? primaryVariant.sellingPrice
        : price,
    stock: primaryVariant.stock ?? stock,
    size: primaryVariant.cartSizeLabel.isNotEmpty
        ? primaryVariant.cartSizeLabel
        : size,
  );
}

bool _requiresSizeSelection(ProductDetailModel detail) {
  if (detail.variants.length > 1) {
    return true;
  }

  final size = detail.size.trim();
  if (size.isEmpty) return false;

  return _parseSizes(size).length > 1;
}

List<String> _parseSizes(String rawSize) {
  return rawSize
      .split(RegExp(r'[,/|;]'))
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toSet()
      .toList();
}

class _ResolvedCartVariant {
  const _ResolvedCartVariant({
    required this.id,
    required this.type,
    required this.price,
    required this.stock,
    required this.size,
  });

  final int id;
  final String type;
  final String price;
  final int? stock;
  final String? size;
}
