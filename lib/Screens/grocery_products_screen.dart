import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Models/front_page_product_model.dart';
import 'package:yi_app/Services/front_page_product_api_service.dart';
import 'package:yi_app/UI/Widgets/Atoms/app_loading.dart';
import 'package:yi_app/UI/Widgets/Atoms/card_product_list.dart';
import 'package:yi_app/UI/Widgets/Atoms/scroll_to_top_button.dart';
import 'package:yi_app/product_image_constants.dart';

class GroceryProductsScreen extends StatefulWidget {
  const GroceryProductsScreen({super.key});

  @override
  State<GroceryProductsScreen> createState() => _GroceryProductsScreenState();
}

class _GroceryProductsScreenState extends State<GroceryProductsScreen> {
  final FrontPageProductApiService _apiService = FrontPageProductApiService();
  final ScrollController _scrollController = ScrollController();
  late Future<List<FrontPageProductModel>> _productsFuture;

  @override
  void initState() {
    super.initState();
    _productsFuture = _apiService.fetchAllGroceryProducts();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _retry() {
    setState(() => _productsFuture = _apiService.fetchAllGroceryProducts());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Groceries')),
      body: SafeArea(
          top: false,
          child: Stack(
            children: [
              FutureBuilder<List<FrontPageProductModel>>(
                future: _productsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const ProductGridLoading();
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: TextButton(
                        onPressed: _retry,
                        child: const Text('Failed to load groceries. Retry'),
                      ),
                    );
                  }

              final products = snapshot.data ?? const [];
              if (products.isEmpty) {
                return const Center(child: Text('No grocery products found'));
              }

                  return GridView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(8, 10, 8, 24),
                    physics: const BouncingScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      mainAxisExtent: kFrontPageCardHeight,
                    ),
                    itemCount: products.length,
                    itemBuilder: (context, index) => Center(
                      child: ProductCardForList(
                        index: index,
                        product: products[index],
                      ),
                    ),
                  );
                },
              ),
              ScrollToTopButton(controller: _scrollController),
            ],
          )),
    );
  }
}
