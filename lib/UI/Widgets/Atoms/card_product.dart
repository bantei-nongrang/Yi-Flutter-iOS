import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Models/product_detail_arguments.dart';
import 'package:yi_app/Models/product_list_item_model.dart';
import 'package:yi_app/product_image_constants.dart';
import 'package:yi_app/UI/Widgets/Atoms/cached_product_image.dart';
import 'package:yi_app/UI/Widgets/Atoms/product_rating_badge.dart';

import 'add_to_cart_button.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    this.showSize = false,
    this.compact = false,
  });

  final ProductListItemModel product;
  final bool showSize;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final discountText = _discountText(
      product.discountPercentage,
      product.sellingPrice,
      product.mrp,
    );

    return GestureDetector(
      onTap: () {
        Navigator.of(context).pushNamed(
          '/product/detail',
          arguments: ProductDetailArguments(
            productId: product.detailProductId,
            productName: product.productName,
            price: product.sellingPrice,
            imageUrl: product.imageUrl,
            stock: product.stock,
            size: product.size,
            showSize: showSize,
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(compact ? 8.0 : 10.0),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: compact ? 1.05 : kLaravelProductImageAspectRatio,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(compact ? 8.0 : 10.0),
                      ),
                      child: _ProductCardImage(imageUrl: product.imageUrl),
                    ),
                  ),
                  Positioned(
                    left: 6,
                    bottom: 6,
                    child: ProductRatingBadge(rating: product.averageRating),
                  ),
                ],
              ),
            ),
            SizedBox(height: compact ? 4.0 : 6.0),
            Expanded(
              child: ClipRect(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 5.0 : 8.0,
                    compact ? 0.0 : 4.0,
                    compact ? 5.0 : 8.0,
                    compact ? 4.0 : 8.0,
                  ),
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      product.productName,
                      maxLines: compact ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: compact ? 11.0 : 15,
                      ),
                    ),
                    if (!compact && showSize && product.size.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(
                        product.size,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.displaySmall,
                      ),
                    ],
                    const SizedBox(height: 1),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  product.sellingPrice.isEmpty
                                      ? 'Price unavailable'
                                      : '\u20B9${product.sellingPrice}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: compact ? 10.0 : 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (product.mrp.isNotEmpty &&
                                  product.mrp != product.sellingPrice) ...[
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    '\u20B9${product.mrp}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: compact ? 9.0 : 11,
                                      color: Colors.grey.shade600,
                                      decoration: TextDecoration.lineThrough,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (discountText != null) ...[
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              discountText,
                              maxLines: 1,
                              textAlign: TextAlign.right,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: compact ? 9.0 : 10.0,
                                color: Colors.green,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    SizedBox(height: compact ? 3.0 : 6.0),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: EdgeInsets.only(top: compact ? 0.0 : 2.0),
                        child: buildAddToCartButton(
                          productId: product.detailProductId,
                          productName: product.productName,
                          price: product.sellingPrice,
                          imageUrl: product.imageUrl,
                          stock: product.stock,
                          size: showSize ? product.size : null,
                          compact: compact,
                        ),
                      ),
                    ),
                  ],
                ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String? _discountText(
  String discountPercentage,
  String sellingPrice,
  String mrp,
) {
  final normalizedDiscount = discountPercentage.trim();
  if (normalizedDiscount.isNotEmpty && normalizedDiscount != '0') {
    return '$normalizedDiscount% off';
  }

  final selling = double.tryParse(sellingPrice);
  final regular = double.tryParse(mrp);

  if (selling == null || regular == null) return null;
  if (regular <= selling || regular <= 0) return null;

  final discount = ((regular - selling) / regular) * 100;
  final roundedDiscount = discount.round();
  if (roundedDiscount <= 0) return null;

  return '$roundedDiscount% off';
}

class _ProductCardImage extends StatelessWidget {
  const _ProductCardImage({required this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return const Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Colors.grey,
          size: 32,
        ),
      );
    }

    return CachedProductImage(
      imageUrl: url,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
    );
  }
}
