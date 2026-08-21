import 'package:flutter/material.dart';
import 'package:yi_app/Models/front_page_product_model.dart';
import 'package:yi_app/product_image_constants.dart';

import '../Atoms/card_product_list.dart';

class CatgorywithProducts extends StatefulWidget {
  const CatgorywithProducts({
    super.key,
    this.title = 'Milk and Breads',
    required this.fetchProducts,
  });

  final String? title;
  final Future<List<FrontPageProductModel>> Function() fetchProducts;

  @override
  State<CatgorywithProducts> createState() => _CatgorywithProductsState();
}

class _CatgorywithProductsState extends State<CatgorywithProducts> {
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
    return FutureBuilder<List<FrontPageProductModel>>(
      future: _productsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        if (snapshot.hasError) {
          debugPrint('Front page products fetch failed: ${snapshot.error}');
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: Column(
                children: [
                  Text('${widget.title} failed to load'),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _retry,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        final products = snapshot.data ?? [];
        if (products.isEmpty) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }

        return SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(
                  widget.title!,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 25,
                  ),
                ),
              ),
              SizedBox(
                height: kFrontPageCardHeight,
                child: ListView.builder(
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
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
