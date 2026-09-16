import 'package:flutter/material.dart';
import 'package:yi_app/Models/product_list_item_model.dart';
import 'package:yi_app/Services/product_api_service.dart';

import '../Atoms/card_product.dart';

class ProductsGrid extends StatefulWidget {
  const ProductsGrid({
    super.key,
    required this.subCategoryId,
    required this.categoryName,
    this.hasSubCategoryRail = false,
  });

  final int? subCategoryId;
  final String categoryName;
  final bool hasSubCategoryRail;

  @override
  State<ProductsGrid> createState() => _ProductsGridState();
}

class _ProductsGridState extends State<ProductsGrid> {
  final ProductApiService _productApiService = ProductApiService();
  Future<List<ProductListItemModel>>? _productsFuture;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void didUpdateWidget(covariant ProductsGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subCategoryId != widget.subCategoryId) {
      _loadProducts();
    }
  }

  void _loadProducts() {
    final subCategoryId = widget.subCategoryId;
    if (subCategoryId == null || subCategoryId <= 0) {
      _productsFuture = null;
      return;
    }

    _productsFuture =
        _productApiService.fetchProductsBySubCategory(subCategoryId);
  }

  void _retry() {
    setState(_loadProducts);
  }

  @override
  Widget build(BuildContext context) {
    final productsFuture = _productsFuture;
    if (productsFuture == null) {
      return const Center(
        child: Text('Select a subcategory'),
      );
    }

    return FutureBuilder<List<ProductListItemModel>>(
      future: productsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          debugPrint('Products fetch failed: ${snapshot.error}');
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Failed to load products'),
                TextButton(
                  onPressed: _retry,
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }

        final products = snapshot.data ?? [];
        if (products.isEmpty) {
          return const Center(child: Text('No products found'));
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final availableWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
            const horizontalPadding = 8.0;
            const gridSpacing = 8.0;
            final cardWidth = (availableWidth -
                    horizontalPadding -
                    horizontalPadding -
                    gridSpacing) /
                2;
            final textSectionHeight =
                widget.hasSubCategoryRail ? 72.0 : 76.0;
            final imageHeight = cardWidth / 1.05;
            final childAspectRatio =
                cardWidth / (imageHeight + textSectionHeight);

            return CustomScrollView(
              shrinkWrap: true,
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                  ),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: gridSpacing,
                      crossAxisSpacing: gridSpacing,
                      childAspectRatio: childAspectRatio,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (BuildContext context, int index) {
                        if (index == products.length) {
                          return const SizedBox(height: 50);
                        }

                        return ProductCard(
                          product: products[index],
                          showSize: _isClothesCategory(widget.categoryName),
                          compact: true,
                        );
                      },
                      childCount: products.length + 1,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

bool _isClothesCategory(String categoryName) {
  final normalized = categoryName.trim().toLowerCase();
  return normalized == 'clothes' ||
      normalized == 'clothing' ||
      normalized.contains('clothes');
}
