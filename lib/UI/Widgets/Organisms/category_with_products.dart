import 'package:flutter/material.dart';
import 'package:yi_app/Models/front_page_product_model.dart';
import 'package:yi_app/product_image_constants.dart';

import '../Atoms/card_product_list.dart';

class CatgorywithProducts extends StatelessWidget {
  CatgorywithProducts({
    super.key,
    this.title = 'Milk and Breads',
    required this.fetchProducts,
  });

  final String? title;
  final Future<List<FrontPageProductModel>> Function() fetchProducts;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Text(
              title!,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 25,
              ),
            ),
          ),
          _FrontPageProductsList(
            fetchProducts: fetchProducts,
          ),
        ],
      ),
    );
  }
}

class _FrontPageProductsList extends StatefulWidget {
  const _FrontPageProductsList({
    required this.fetchProducts,
  });

  final Future<List<FrontPageProductModel>> Function() fetchProducts;

  @override
  State<_FrontPageProductsList> createState() => _FrontPageProductsListState();
}

class _FrontPageProductsListState extends State<_FrontPageProductsList> {
  late Future<List<FrontPageProductModel>> _productsFuture;

  @override
  void initState() {
    super.initState();
    _productsFuture = widget.fetchProducts();
  }

  void _retry() {
    setState(() {
      _productsFuture = widget.fetchProducts();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: kFrontPageCardHeight,
      child: FutureBuilder<List<FrontPageProductModel>>(
        future: _productsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            debugPrint('Front page products fetch failed: ${snapshot.error}');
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

          return ListView.builder(
            itemCount: products.length,
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const BouncingScrollPhysics(),
            scrollDirection: Axis.horizontal,
            itemBuilder: (BuildContext context, int index) {
              return ProductCardForList(
                index: index,
                product: products[index],
              );
            },
          );
        },
      ),
    );
  }
}
