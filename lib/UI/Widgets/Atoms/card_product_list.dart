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
            SizedBox(
              height: 36,
              child: Text(
                productName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 18,
              child: product == null
                  ? Row(
                      children: [
                        const Expanded(
                          child: Text(
                            '300gms',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.black,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Text(
                              'Rs 100',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(width: 2),
                            Text(
                              'Rs 120',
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
                    )
                  : Text(
                      price == null || price.isEmpty
                          ? 'Price unavailable'
                          : 'Rs $price',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
            const Spacer(),
            buildAddToCartButton(
              productId: product?.productId ?? index + 1,
              productName: productName,
              price: product?.price ?? '100',
              imageUrl: imageUrl,
              stock: product?.stock,
              size: product == null ? '300gms' : null,
            ),
          ],
        ),
      ),
    );
  }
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
