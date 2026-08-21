import 'package:flutter/material.dart';
import 'package:yi_app/Models/category_model.dart';
import 'package:yi_app/Models/products_route_arguments.dart';

class CategoryWidget extends StatelessWidget {
  const CategoryWidget({
    super.key,
    required this.category,
  });

  final CategoryModel category;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => {
        Navigator.pushNamed(
          context,
          '/products',
          arguments: ProductsRouteArguments(
            categoryId: category.id,
            categoryName: category.categoryName,
          ),
        ),
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            decoration: BoxDecoration(
              color: const Color(0xffEEF5FF),
              borderRadius: BorderRadius.circular(10.0),
            ),
            child: AspectRatio(
              aspectRatio: 1,
              child: _CategoryImage(imageUrl: category.imageUrl),
            ),
          ),
          Text(
            category.categoryName,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              textBaseline: TextBaseline.alphabetic,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryImage extends StatelessWidget {
  const _CategoryImage({required this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return const Center(
        child: Icon(
          Icons.category_outlined,
          color: Colors.grey,
          size: 34,
        ),
      );
    }

    return SizedBox.expand(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10.0),
        child: Image.network(
          url,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return const Center(
              child: Icon(
                Icons.category_outlined,
                color: Colors.grey,
                size: 34,
              ),
            );
          },
        ),
      ),
    );
  }
}
