import 'package:material_ui/material_ui.dart';
import 'package:yi_app/UI/Widgets/Atoms/cached_product_image.dart';
import 'package:yi_app/Models/front_page_product_model.dart';
import 'package:yi_app/Models/product_detail_arguments.dart';
import 'package:yi_app/product_image_constants.dart';
import 'package:yi_app/UI/Widgets/Atoms/product_rating_badge.dart';

import '../Organisms/product_description_modal_opener.dart';
import 'add_to_cart_button.dart';

class ProductCardForList extends StatelessWidget {
  const ProductCardForList({
    super.key,
    required this.index,
    this.product,
  });

  final int index;
  final FrontPageProductModel? product;

  @override
  Widget build(BuildContext context) {
    final listedProduct = product;
    final productName = listedProduct?.productName ?? 'Amul Milk';
    final imageUrl = listedProduct?.imageUrl;
    final price = listedProduct?.price;
    final mrp = listedProduct?.mrp;
    final showMrp = mrp != null && mrp.isNotEmpty && mrp != price;
    final discountText = _discountText(price, mrp);

    return GestureDetector(
      onTap: () {
        if (listedProduct != null) {
          if (listedProduct.productId <= 0) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Product id missing. Please update the API.'),
              ),
            );
            return;
          }

          Navigator.of(context).pushNamed(
            '/product/detail',
            arguments: ProductDetailArguments(
              productId: listedProduct.productId,
              productName: productName,
              price: listedProduct.price,
              imageUrl: imageUrl,
              stock: listedProduct.stock,
            ),
          );
          return;
        }

        openProductDescription(
          context,
          index,
          productName: productName,
          imageUrl: imageUrl,
        );
      },
      child: Container(
        width: kFrontPageCardWidth,
        height: kFrontPageCardHeight,
        margin: const EdgeInsets.symmetric(horizontal: 5),
        padding: const EdgeInsets.all(6),
        decoration: const BoxDecoration(
          color: Colors.white,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: kLaravelProductImageAspectRatio,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade200, width: 1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: _ProductListImage(
                          index: index,
                          imageUrl: imageUrl,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: ProductRatingBadge(
                        rating: listedProduct?.averageRating,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              productName,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    price == null || price.isEmpty
                        ? 'Price unavailable'
                        : '\u20B9$price',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (showMrp)
                  Expanded(
                    flex: 2,
                    child: Text(
                      '\u20B9$mrp',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        decoration: TextDecoration.lineThrough,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                if (discountText != null)
                  Expanded(
                    flex: 2,
                    child: Text(
                      discountText,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.green.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const Spacer(),
            if (listedProduct != null && listedProduct.productId > 0)
              Align(
                alignment: Alignment.centerRight,
                child: buildAddToCartButton(
                  productId: listedProduct.productId,
                  productName: productName,
                  price: listedProduct.price,
                  variantId: listedProduct.variantId,
                  variantType: listedProduct.variantType,
                  imageUrl: imageUrl,
                  stock: listedProduct.stock,
                  size: listedProduct.size,
                  compact: true,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String? _discountText(String? price, String? mrp) {
  final sellingPrice = double.tryParse(price ?? '');
  final regularPrice = double.tryParse(mrp ?? '');

  if (sellingPrice == null || regularPrice == null) return null;
  if (regularPrice <= sellingPrice || regularPrice <= 0) return null;

  final discount = ((regularPrice - sellingPrice) / regularPrice) * 100;
  final roundedDiscount = discount.round();
  if (roundedDiscount <= 0) return null;

  return '$roundedDiscount% off';
}

class _ProductListImage extends StatelessWidget {
  const _ProductListImage({
    required this.index,
    required this.imageUrl,
  });

  final int index;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return Image.asset(
        'Assets/Products/${index + 1}.png',
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.contain,
      );
    }

    return CachedProductImage(
      imageUrl: url,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.contain,
    );
  }
}
