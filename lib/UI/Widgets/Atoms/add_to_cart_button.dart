import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Models/product_detail_model.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/cart_api_service.dart';
import 'package:yi_app/Services/product_api_service.dart';
import 'package:yi_app/app_colors.dart';

Widget buildAddToCartButton({
  required int productId,
  required String productName,
  required String price,
  int? variantId,
  String? variantType,
  String? imageUrl,
  int? stock,
  String? size,
  bool compact = false,
}) {
  final isOutOfStock = stock != null && stock <= 0;

  return Builder(
    builder: (context) {
      return Consumer<CartProvider>(
        builder: (context, cart, _) {
          final hasStableVariantKey = variantId != null &&
              variantType != null &&
              variantType.trim().isNotEmpty;
          final normalizedSize = size?.trim();
          final cartItem = hasStableVariantKey
              ? cart.itemFor(
                  productId: productId,
                  variantId: variantId,
                  variantType: variantType,
                  size: normalizedSize,
                )
              : (normalizedSize != null && normalizedSize.isNotEmpty
                  ? cart.itemForProductAndSize(productId, normalizedSize) ??
                      cart.itemForProduct(productId)
                  : cart.itemForProduct(productId));
          final quantity = cartItem?.quantity ?? 0;
          final canAddMore = hasStableVariantKey
              ? cart.canAdd(
                  productId: productId,
                  variantId: variantId,
                  variantType: variantType,
                  size: normalizedSize,
                  stock: stock,
                )
              : normalizedSize != null && normalizedSize.isNotEmpty
                  ? cart.canAdd(
                      productId: productId,
                      size: normalizedSize,
                      stock: stock,
                    )
                  : stock == null
                      ? true
                      : stock > quantity;

          final stepperKey = ValueKey(
            'stepper-$productId-${variantId ?? 0}-${variantType ?? ''}-${normalizedSize ?? ''}',
          );
          final addButtonKey = ValueKey(
            'add-$productId-${variantId ?? 0}-${variantType ?? ''}-${normalizedSize ?? ''}',
          );

          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: quantity > 0 && cartItem != null
                ? _QuantityStepper(
                    key: stepperKey,
                    quantity: quantity,
                    canAddMore: canAddMore,
                    isOutOfStock: isOutOfStock,
                    compact: compact,
                    onAdd: () async {
                      await _handleAddToCart(
                        context: context,
                        productId: productId,
                        productName: productName,
                        price: price,
                        variantId: variantId,
                        variantType: variantType,
                        imageUrl: imageUrl,
                        stock: stock,
                        size: normalizedSize,
                      );
                    },
                    onRemove: () {
                      _handleRemoveFromCart(
                        context: context,
                        cartItem: cartItem,
                      );
                    },
                  )
                : _AddButton(
                    key: addButtonKey,
                    isOutOfStock: isOutOfStock,
                    canAddMore: canAddMore,
                    compact: compact,
                    onPressed: () async {
                      await _handleAddToCart(
                        context: context,
                        productId: productId,
                        productName: productName,
                        price: price,
                        variantId: variantId,
                        variantType: variantType,
                        imageUrl: imageUrl,
                        stock: stock,
                        size: normalizedSize,
                      );
                    },
                  ),
          );
        },
      );
    },
  );
}

Future<void> _handleAddToCart({
  required BuildContext context,
  required int productId,
  required String productName,
  required String price,
  required int? variantId,
  required String? variantType,
  required String? imageUrl,
  required int? stock,
  required String? size,
}) async {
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
      fashionVariantId:
          resolvedVariant.type == 'fashion' ? resolvedVariant.id : null,
      otherVariantId:
          resolvedVariant.type == 'other' ? resolvedVariant.id : null,
    );

    if (!context.mounted) return;

    await context.read<CartProvider>().syncFromServer(
          sanctumToken: token,
        );

    Fluttertoast.showToast(
      msg: 'Product Added To Cart',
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
  } catch (_) {
    Fluttertoast.showToast(
      msg: 'Could not add item to cart',
      backgroundColor: Colors.white,
      textColor: Colors.black,
      gravity: ToastGravity.BOTTOM,
    );
  }
}

Future<void> _handleRemoveFromCart({
  required BuildContext context,
  required CartItem? cartItem,
}) async {
  final item = cartItem;
  if (item == null) return;

  final token = await AuthTokenStorage().readSanctumToken();
  if (token == null || token.isEmpty) return;

  final cart = context.read<CartProvider>();
  final currentQuantity = item.quantity;

  if (currentQuantity <= 1) {
    cart.remove(item.cartKey);
  } else {
    cart.decrement(item.cartKey);
  }

  try {
    final cartApiService = CartApiService();

    if (item.cartItemId != null && item.cartItemId! > 0) {
      if (currentQuantity <= 1) {
        await cartApiService.deleteItem(
          sanctumToken: token,
          cartItemId: item.cartItemId!,
        );
      } else {
        await cartApiService.updateQuantity(
          sanctumToken: token,
          cartItemId: item.cartItemId!,
          quantity: currentQuantity - 1,
        );
      }
    } else {
      await cart.syncFromServer(
            sanctumToken: token,
          );
      return;
    }

    await cart.syncFromServer(
          sanctumToken: token,
        );
  } on DioException catch (exception) {
    final message = exception.response?.data is Map
        ? exception.response?.data['message']?.toString()
        : null;
    final statusCode = exception.response?.statusCode;
    final isMissingCartItem = statusCode == 404 ||
        (message?.toLowerCase().contains('no query results') == true);

    if (isMissingCartItem) {
      cart.remove(item.cartKey);
      return;
    }

    Fluttertoast.showToast(
      msg: statusCode == 401 || statusCode == 403
          ? 'Session expired. Please login again.'
          : message ?? 'Could not update cart item',
      backgroundColor: Colors.white,
      textColor: Colors.black,
      gravity: ToastGravity.BOTTOM,
    );
  } catch (_) {
    Fluttertoast.showToast(
      msg: 'Could not update cart item',
      backgroundColor: Colors.white,
      textColor: Colors.black,
      gravity: ToastGravity.BOTTOM,
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({
    super.key,
    required this.isOutOfStock,
    required this.canAddMore,
    required this.compact,
    required this.onPressed,
  });

  final bool isOutOfStock;
  final bool canAddMore;
  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = !isOutOfStock && canAddMore;

    return InkWell(
      splashColor: Colors.black12,
      borderRadius: BorderRadius.circular(8),
      onTap: enabled ? onPressed : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: isOutOfStock ? (compact ? 76 : 92) : (compact ? 44 : 52),
        height: compact ? 24 : 28,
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
          isOutOfStock ? 'Out of stock' : 'Add',
          maxLines: 1,
          style: TextStyle(
            fontSize: compact ? 11.5 : 14,
            fontWeight: FontWeight.w600,
            color: isOutOfStock ? Colors.white : Colors.black,
          ),
        ),
      ),
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({
    super.key,
    required this.quantity,
    required this.canAddMore,
    required this.isOutOfStock,
    required this.compact,
    required this.onAdd,
    required this.onRemove,
  });

  final int quantity;
  final bool canAddMore;
  final bool isOutOfStock;
  final bool compact;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: compact ? 74 : 88,
      height: compact ? 24 : 28,
      decoration: BoxDecoration(
        color: AppColors.primaryGreenColor,
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _StepperActionButton(
            icon: Icons.remove,
            onPressed: onRemove,
            compact: compact,
          ),
          Text(
            quantity.toString(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          _StepperActionButton(
            icon: Icons.add,
            onPressed: isOutOfStock || !canAddMore ? null : onAdd,
            compact: compact,
          ),
        ],
      ),
    );
  }
}

class _StepperActionButton extends StatelessWidget {
  const _StepperActionButton({
    required this.icon,
    required this.onPressed,
    this.compact = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: compact ? 20 : 24,
      height: compact ? 24 : 28,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(8),
          child: Icon(
            icon,
            size: compact ? 12 : 14,
            color: onPressed == null ? Colors.white54 : Colors.white,
          ),
        ),
      ),
    );
  }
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
