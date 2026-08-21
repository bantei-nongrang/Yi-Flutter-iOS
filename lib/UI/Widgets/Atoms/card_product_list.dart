import 'package:flutter/material.dart';
import 'package:yi_app/Models/front_page_product_model.dart';
import 'package:yi_app/Models/product_detail_arguments.dart';
import 'package:yi_app/product_image_constants.dart';

import '../Atoms/add_to_cart_button.dart';
import '../Organisms/product_description_modal_opener.dart';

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
    final productName = product?.productName ?? 'Amul Milk';
    final imageUrl = product?.imageUrl;
    final price = product?.price;
    final mrp = product?.mrp;
    final showMrp = mrp != null && mrp.isNotEmpty && mrp != price;
    final discountText = _discountText(price, mrp);

    return GestureDetector(
      onTap: () {
        final product = this.product;
        if (product != null) {
          if (product.productId <= 0) {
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
              productId: product.productId,
              productName: productName,
              price: product.price,
              imageUrl: imageUrl,
              stock: product.stock,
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
        padding: const EdgeInsets.all(5),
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
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: _ProductListImage(
                    index: index,
                    imageUrl: imageUrl,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              productName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  price == null || price.isEmpty
                      ? 'Price unavailable'
                      : '\u20B9$price',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (showMrp)
                  Text(
                    '\u20B9$mrp',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      decoration: TextDecoration.lineThrough,
                      color: Colors.grey.shade600,
                    ),
                  ),
                if (discountText != null)
                  Text(
                    discountText,
                    softWrap: true,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.green.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (product == null)
                  const Text(
                    '300gms',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.black,
                    ),
                  ),
              ],
            ),
            if (product == null) ...[
              const SizedBox(height: 2),
              Row(
                children: const [
                  Text(
                    '\u20B9100',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(width: 2),
                  Text(
                    '\u20B9120',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      decoration: TextDecoration.lineThrough,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: buildAddToCartButton(
                productId: product?.productId ?? index + 1,
                productName: productName,
                price: product?.price ?? '100',
                imageUrl: imageUrl,
                stock: product?.stock,
                size: product == null ? '300gms' : null,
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
        fit: BoxFit.cover,
      );
    }

    return Image.network(
      url,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return const SizedBox(
          width: double.infinity,
          height: double.infinity,
          child: Icon(
            Icons.image_not_supported_outlined,
            color: Colors.grey,
          ),
        );
      },
    );
  }
}
