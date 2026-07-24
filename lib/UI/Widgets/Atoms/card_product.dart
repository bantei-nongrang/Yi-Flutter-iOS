import 'package:flutter/material.dart';
import 'package:yi_app/Models/product_detail_arguments.dart';
import 'package:yi_app/Models/product_list_item_model.dart';
import 'package:yi_app/product_image_constants.dart';

import 'add_to_cart_button.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    this.showSize = false,
  });

  final ProductListItemModel product;
  final bool showSize;

  @override
  Widget build(BuildContext context) {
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
          borderRadius: BorderRadius.circular(10.0),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: kLaravelProductImageAspectRatio,
              child: _ProductCardImage(imageUrl: product.imageUrl),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.productName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  if (showSize && product.size.isNotEmpty)
                    Text(
                      product.size,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          product.sellingPrice.isEmpty
                              ? 'Price unavailable'
                              : 'Rs ${product.sellingPrice}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                      const SizedBox(width: 6),
                      buildAddToCartButton(
                        productId: product.detailProductId,
                        productName: product.productName,
                        price: product.sellingPrice,
                        imageUrl: product.imageUrl,
                        stock: product.stock,
                        size: showSize ? product.size : null,
                      ),
                    ],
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

class _ProductCardImage extends StatelessWidget {
  const _ProductCardImage({required this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return const Icon(
        Icons.image_not_supported_outlined,
        color: Colors.grey,
        size: 36,
      );
    }

    return Image.network(
      url,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return const Icon(
          Icons.image_not_supported_outlined,
          color: Colors.grey,
          size: 36,
        );
      },
    );
  }
}
