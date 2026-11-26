import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Models/product_detail_arguments.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/UI/Widgets/Atoms/cached_product_image.dart';

import '../../../app_colors.dart';

class CartProductCard extends StatelessWidget {
  const CartProductCard({
    super.key,
    this.item,
    this.summaryItem,
    this.onIncrement,
    this.onDecrement,
    this.onRemove,
    this.onMoveToWishlist,
    this.isMovingToWishlist = false,
  });

  final CartItem? item;
  final CartSummaryItemModel? summaryItem;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;
  final VoidCallback? onRemove;
  final VoidCallback? onMoveToWishlist;
  final bool isMovingToWishlist;

  @override
  Widget build(BuildContext context) {
    final localItem = item;
    final apiItem = summaryItem;
    final productName = apiItem?.productName ?? localItem?.productName ?? '';
    final variantName = apiItem?.variantName ?? '';
    final variantType =
        apiItem?.variantType.trim() ?? localItem?.variantType?.trim() ?? '';
    final variantLabel = apiItem?.variantLabel.trim() ??
        (variantType.trim().toLowerCase() == 'fashion'
            ? ''
            : localItem?.size?.trim() ?? '');
    final size = apiItem?.size.trim() ?? localItem?.size?.trim() ?? '';
    final color = apiItem?.color.trim() ?? '';
    final linePrice = apiItem?.totalSellingPrice ?? apiItem?.totalPrice ?? 0;
    final priceText = apiItem != null
        ? linePrice.toStringAsFixed(0)
        : localItem?.lineTotal.toStringAsFixed(0) ?? localItem?.price ?? '';
    final mrpValue = apiItem?.totalMrp ?? 0;
    final quantity =
        apiItem != null ? apiItem.quantity : localItem?.quantity ?? 0;
    final imageUrl = apiItem?.imageUrl ?? localItem?.imageUrl;
    final stock = apiItem?.stock ?? localItem?.stock;
    final isOutOfStock = stock != null && stock <= 0;
    final productId = apiItem?.productId ?? localItem?.productId ?? 0;
    final attributeLines = _itemAttributes(
      variantName: variantName,
      variantLabel: variantLabel,
      variantType: variantType,
      size: size,
      color: color,
    );
    final showMrp = apiItem != null && mrpValue > linePrice;
    final discountText = _discountText(
      currentPrice: apiItem != null ? linePrice : null,
      mrp: apiItem?.totalMrp,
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
        margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 0),
        padding: const EdgeInsets.only(top: 6),
        color: Colors.white,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              width: 1,
                              color: const Color.fromARGB(255, 223, 222, 222),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: RepaintBoundary(
                            child: _CartProductImage(imageUrl: imageUrl),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                productName,
                                softWrap: true,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 13,
                                    height: 1.2,
                                    fontWeight: FontWeight.bold),
                              ),
                              if (attributeLines.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text.rich(
                                  TextSpan(
                                    children:
                                        _attributeTextSpans(attributeLines),
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 2),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 2,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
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
                                            decoration:
                                                TextDecoration.lineThrough,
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
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        height: 40,
                        // Keep separate tap areas and room for multi-digit quantities.
                        width: 96,
                        decoration: BoxDecoration(
                          color: AppColors.primaryGreenColor,
                          borderRadius: BorderRadius.circular(8.0),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 36,
                              child: IconButton(
                                onPressed: () {
                                  if (onDecrement != null) {
                                    onDecrement!();
                                  } else if (localItem != null) {
                                    context
                                        .read<CartProvider>()
                                        .decrement(localItem.cartKey);
                                  }
                                },
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints.tightFor(
                                  width: 36,
                                  height: 40,
                                ),
                                icon: const Icon(
                                  Icons.remove,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 24,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  quantity.toString(),
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.visible,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 36,
                              child: IconButton(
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
                                constraints: const BoxConstraints.tightFor(
                                  width: 36,
                                  height: 40,
                                ),
                                icon: const Icon(
                                  Icons.add,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            const Divider(height: 1, color: Color(0xffE8EAED)),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: isMovingToWishlist ? null : onRemove,
                      icon: const Icon(Icons.remove_shopping_cart_outlined,
                          size: 16),
                      label: const Text('Remove'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.grey.shade800,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 4),
                        minimumSize: const Size(0, 40),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  Container(
                      width: 1, height: 18, color: const Color(0xffE8EAED)),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: isMovingToWishlist ? null : onMoveToWishlist,
                      icon: isMovingToWishlist
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.favorite_border_rounded, size: 16),
                      label: Text(
                        isMovingToWishlist ? 'Moving...' : 'Move to Wishlist',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primaryGreenColor,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 4),
                        minimumSize: const Size(0, 40),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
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

class _CartItemAttribute {
  const _CartItemAttribute({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;
}

List<_CartItemAttribute> _itemAttributes({
  required String variantName,
  required String variantLabel,
  required String variantType,
  required String size,
  required String color,
}) {
  final attributes = <_CartItemAttribute>[];
  final seenValues = <String>{};
  final normalizedVariantType = variantType.trim().toLowerCase();
  final hasVariant =
      variantName.trim().isNotEmpty || variantLabel.trim().isNotEmpty;
  final hasSizeOrColor = size.trim().isNotEmpty || color.trim().isNotEmpty;

  void add(String label, String value) {
    final normalized = value.trim();
    if (normalized.isEmpty || normalized.toLowerCase() == 'default') return;
    final key = normalized.toLowerCase();
    if (!seenValues.add(key)) {
      return;
    }
    attributes.add(_CartItemAttribute(label: label, value: normalized));
  }

  if (normalizedVariantType == 'other') {
    add('Variant', variantName);
    add('Variant', variantLabel);
    return attributes;
  }

  if (normalizedVariantType == 'fashion') {
    add('Size', size);
    add('Color', color);
    if (attributes.isEmpty) {
      add('Variant', variantName);
      add('Variant', variantLabel);
    }
    return attributes;
  }

  if (hasVariant && !hasSizeOrColor) {
    add('Variant', variantName);
    add('Variant', variantLabel);
  } else {
    add('Size', size);
    add('Color', color);
    if (attributes.isEmpty) {
      add('Variant', variantName);
      add('Variant', variantLabel);
    }
  }

  return attributes;
}

List<InlineSpan> _attributeTextSpans(List<_CartItemAttribute> attributes) {
  final spans = <InlineSpan>[];
  const separatorStyle = TextStyle(fontWeight: FontWeight.normal);

  for (var index = 0; index < attributes.length; index++) {
    if (index > 0) {
      spans.add(const TextSpan(text: '  |  ', style: separatorStyle));
    }

    final attribute = attributes[index];
    spans.add(
      TextSpan(
        text: '${attribute.label}: ',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
    );
    spans.add(TextSpan(text: attribute.value));
  }

  return spans;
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

    return CachedProductImage(
      key: ValueKey(url),
      imageUrl: url,
      fit: BoxFit.contain,
      memCacheWidth: 216,
      memCacheHeight: 216,
      placeholder: const ColoredBox(color: Color(0xffF3F5F7)),
      errorWidget: const Icon(
        Icons.image_not_supported_outlined,
        color: Colors.grey,
      ),
    );
  }
}
