import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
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
    final size = apiItem?.size ?? localItem?.size ?? '';
    final price = apiItem != null
        ? apiItem.unitPrice.toStringAsFixed(0)
        : localItem?.price ?? '';
    final quantity = apiItem?.quantity ?? localItem?.quantity ?? 0;
    final imageUrl = apiItem?.imageUrl ?? localItem?.imageUrl;
    final stock = apiItem?.stock ?? localItem?.stock;
    final isOutOfStock = stock != null && stock <= 0;

    return Container(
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
                      Text(
                        productName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      if (size.isNotEmpty)
                        Text(
                          'Size: $size',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 12,
                          ),
                        ),
                      Text(
                        price.isEmpty ? 'Price unavailable' : 'Rs $price',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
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
                )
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
                )
              ],
            ),
          )
        ],
      ),
    );
  }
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
