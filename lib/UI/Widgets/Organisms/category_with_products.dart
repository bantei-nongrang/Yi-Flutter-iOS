import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Models/front_page_product_model.dart';
import 'package:yi_app/Services/front_page_product_api_service.dart';
import 'package:yi_app/product_image_constants.dart';

import '../Atoms/app_loading.dart';
import '../Atoms/card_product_list.dart';

class CatgorywithProducts extends StatefulWidget {
  const CatgorywithProducts({
    super.key,
    this.title = 'Milk and Breads',
    required this.fetchProducts,
    this.onViewAll,
    this.maxProducts = 8,
  });

  final String? title;
  final Future<FeaturedProductsPage> Function() fetchProducts;
  final VoidCallback? onViewAll;
  final int maxProducts;

  @override
  State<CatgorywithProducts> createState() => _CatgorywithProductsState();
}

class _CatgorywithProductsState extends State<CatgorywithProducts> {
  late Future<FeaturedProductsPage> _productsFuture;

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
    return FutureBuilder<FeaturedProductsPage>(
      future: _productsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SliverToBoxAdapter(
            child: HorizontalProductLoading(),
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

        final page = snapshot.data;
        final products = page?.products ?? const <FrontPageProductModel>[];
        // Laravel normally supplies `meta.total`. Some grocery responses only
        // return `data`; in that case this is the untrimmed response count,
        // not the five cards rendered below.
        final totalProducts = page?.total ?? products.length;
        if (products.isEmpty) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }

        return SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title!,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                        ),
                      ),
                    ),
                    if (totalProducts > widget.maxProducts &&
                        widget.onViewAll != null)
                      Material(
                        color: const Color(0xFF15803D),
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          onTap: widget.onViewAll,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFF2B2B2B),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.14),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'See all',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(
                height: kFrontPageCardHeight,
                child: ListView.builder(
                  // This is the visual limit. It intentionally does not rely
                  // on the API page size, which can be ignored by the server.
                  itemCount: products.length > widget.maxProducts
                      ? widget.maxProducts
                      : products.length,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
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
