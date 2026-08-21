import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Models/product_detail_arguments.dart';
import 'package:yi_app/Providers/cart_provider.dart';

import '../../../app_colors.dart';

class CartProductCard extends StatelessWidget {
  const CartProductCard({
    super.key,
    this.item,
    this.summaryItem,
    this.onIncrement,
    this.onDecrement,
  });

  final CartItem? item;
  final CartSummaryItemModel? summaryItem;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  @override
  Widget build(BuildContext context) {
    final localItem = item;
    final apiItem = summaryItem;
    final productName = apiItem?.productName ?? localItem?.productName ?? '';
    final variantName = apiItem?.variantName ?? '';
    final priceText = apiItem != null
        ? apiItem.totalPrice.toStringAsFixed(0)
        : localItem?.lineTotal.toStringAsFixed(0) ?? localItem?.price ?? '';
    final mrpValue = apiItem?.mrp ?? 0;
    final quantity =
        apiItem != null ? apiItem.quantity : localItem?.quantity ?? 0;
    final imageUrl = apiItem?.imageUrl ?? localItem?.imageUrl;
    final stock = apiItem?.stock ?? localItem?.stock;
    final isOutOfStock = stock != null && stock <= 0;
    final productId = apiItem?.productId ?? localItem?.productId ?? 0;
    final showVariantName = variantName.trim().isNotEmpty;
    final showMrp = mrpValue > 0 && apiItem != null;
    final discountText = _discountText(
      currentPrice: apiItem?.totalPrice,
      mrp: apiItem != null ? apiItem.mrp * quantity : null,
    );

    void openProductPage() {
      if (productId <= 0) return;

      Navigator.of(context).pushNamed(
        '/product/detail',
        arguments: ProductDetailArguments(
          productId: productId,
          productName: productName.isNotEmpty ? productName : null,
          price: priceText.isNotEmpty ? priceText : null,
          imageUrl: imageUrl,
          stock: stock,
          size: showVariantName ? variantName : null,
          showSize: (apiItem?.variantType ?? localItem?.variantType ?? '')
                  .trim()
                  .toLowerCase() ==
              'fashion',
        ),
      );
    }

    return GestureDetector(
      onTap: openProductPage,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 0),
        padding: const EdgeInsets.symmetric(vertical: 10),
        color: Colors.white,
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(2),
                      border: Border.all(
                        width: 1,
                        color: const Color.fromARGB(255, 223, 222, 222),
                      ),
                    ),
                    child: _CartProductImage(imageUrl: imageUrl),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            text: productName,
                            children: [
                              if (showVariantName)
                                TextSpan(
                                  text: ' $variantName',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                            ],
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  priceText.isEmpty
                                      ? 'Price unavailable'
                                      : '₹$priceText',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (showMrp)
                                  Text(
                                    '₹${mrpValue.toStringAsFixed(0)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 12,
                                      decoration: TextDecoration.lineThrough,
                                    ),
                                  ),
                              ],
                            ),
                            if (discountText != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                discountText,
                                softWrap: true,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.green,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (isOutOfStock)
                          const Text(
                            'Out of stock',
                            style: TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              height: 30,
              width: 105,
              padding: const EdgeInsets.symmetric(horizontal: 0),
              decoration: BoxDecoration(
                color: AppColors.primaryGreenColor,
                borderRadius: BorderRadius.circular(8.0),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () {
                      if (onDecrement != null) {
                        onDecrement!();
                      } else if (localItem != null) {
                        context.read<CartProvider>().decrement(localItem.cartKey);
                      }
                    },
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.remove,
                      color: Colors.white,
                      size: 10,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      quantity.toString(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  IconButton(
                    onPressed: localItem?.stock != null &&
                            localItem!.quantity >= localItem.stock!
                        ? null
                        : isOutOfStock
                            ? null
                            : () {
                                if (onIncrement != null) {
                                  onIncrement!();
                                } else if (localItem != null) {
                                  context
                                      .read<CartProvider>()
                                      .increment(localItem.cartKey);
                                }
                              },
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.add,
                      color: Colors.white,
                      size: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String? _discountText({
  required double? currentPrice,
  required double? mrp,
}) {
  if (currentPrice == null || mrp == null) return null;
  if (currentPrice <= 0 || mrp <= 0 || mrp <= currentPrice) return null;

  final discount = ((mrp - currentPrice) / mrp) * 100;
  final roundedDiscount = discount.round();
  if (roundedDiscount <= 0) return null;

  return '$roundedDiscount% off';
}

class _CartProductImage extends StatelessWidget {
  const _CartProductImage({required this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return const Icon(
        Icons.image_not_supported_outlined,
        color: Colors.grey,
      );
    }

    return Image.network(
      url,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return const Icon(
          Icons.image_not_supported_outlined,
          color: Colors.grey,
        );
      },
    );
  }
}
