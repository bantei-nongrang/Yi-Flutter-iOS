import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Models/brand_filter_model.dart';
import 'package:yi_app/Models/sub_category_model.dart';
import 'package:yi_app/Models/product_list_item_model.dart';
import 'package:yi_app/Services/product_api_service.dart';

import '../Atoms/app_loading.dart';
import '../Atoms/card_product.dart';

class ProductsGrid extends StatefulWidget {
  const ProductsGrid({
    super.key,
    required this.subCategoryId,
    required this.categoryName,
    this.hasSubCategoryRail = false,
    this.scrollController,
    this.subCategoriesFuture,
    this.onSubCategoriesRetry,
  });

  final int? subCategoryId;
  final VoidCallback? onSubCategoriesRetry;
  final Future<List<SubCategoryModel>>? subCategoriesFuture;
  final String categoryName;
  final bool hasSubCategoryRail;
  final ScrollController? scrollController;

  @override
  State<ProductsGrid> createState() => _ProductsGridState();
}

class _ProductsGridState extends State<ProductsGrid> {
  static const String _latest = 'latest';
  static const String _oldest = 'oldest';
  static const String _priceLowHigh = 'price_low_high';
  static const String _priceHighLow = 'price_high_low';
  static const String _nameAsc = 'name_asc';
  static const String _nameDesc = 'name_desc';

  final ProductApiService _productApiService = ProductApiService();
  Future<List<ProductListItemModel>>? _productsFuture;
  Future<List<BrandFilterModel>>? _brandOptionsFuture;
  String _sortBy = _latest;
  int? _selectedBrandId;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void didUpdateWidget(covariant ProductsGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subCategoryId != widget.subCategoryId) {
      _selectedBrandId = null;
      _loadProducts();
    }
  }

  void _loadProducts() {
    final subCategoryId = widget.subCategoryId;
    if (subCategoryId == null || subCategoryId <= 0) {
      _productsFuture = null;
      _brandOptionsFuture = null;
      return;
    }

    _productsFuture = _productApiService.fetchProductsBySubCategory(
      subCategoryId,
      sortBy: _sortBy,
      brandId: _selectedBrandId,
    );
    _brandOptionsFuture =
        _productApiService.fetchBrandsBySubCategory(subCategoryId);
  }

  void _retry() {
    setState(_loadProducts);
  }

  void _setSort(String? sortBy) {
    if (sortBy == null || sortBy == _sortBy) return;

    setState(() {
      _sortBy = sortBy;
      _loadProducts();
    });
  }

  void _setBrand(int? brandId) {
    final newBrandId = brandId == -1 ? null : brandId;

    if (newBrandId == _selectedBrandId) return;

    setState(() {
      _selectedBrandId = newBrandId;
      _loadProducts();
    });
  }

  String get _sortLabel {
    switch (_sortBy) {
      case _oldest:
        return 'Oldest';
      case _priceLowHigh:
        return 'Price: Low to High';
      case _priceHighLow:
        return 'Price: High to Low';
      case _nameAsc:
        return 'Name: A to Z';
      case _nameDesc:
        return 'Name: Z to A';
      case _latest:
      default:
        return 'Latest';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.subCategoriesFuture != null) {
      return FutureBuilder<List<SubCategoryModel>>(
        future: widget.subCategoriesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const ProductGridLoading();
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Failed to load subcategories'),
                  TextButton(
                    onPressed: widget.onSubCategoriesRetry,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          if (snapshot.hasData && snapshot.data!.isEmpty) {
            return const _CollectionEmptyState();
          }
          return _buildProducts(context);
        },
      );
    }
    return _buildProducts(context);
  }

  Widget _buildProducts(BuildContext context) {
    final productsFuture = _productsFuture;
    if (productsFuture == null) {
      return const ProductGridLoading();
    }

    return FutureBuilder<List<ProductListItemModel>>(
      future: productsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const ProductGridLoading();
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

        final products = _applyLocalSort(snapshot.data ?? []);
        final selectedBrandName = _selectedBrandName(products);
        if (products.isEmpty) {
          return Column(
            children: [
              _ProductFilterBar(
                sortLabel: _sortLabel,
                selectedBrandId: _selectedBrandId,
                selectedBrandName: selectedBrandName,
                brandOptionsFuture: _brandOptionsFuture,
                onSortSelected: _setSort,
                onBrandSelected: _setBrand,
              ),
              const Expanded(
                  child: Center(child: Text('No products available'))),
            ],
          );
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
            final textSectionHeight = widget.hasSubCategoryRail ? 72.0 : 76.0;
            final imageHeight = cardWidth / 1.05;
            final childAspectRatio =
                cardWidth / (imageHeight + textSectionHeight);

            return CustomScrollView(
              controller: widget.scrollController,
              shrinkWrap: true,
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: _ProductFilterBar(
                    sortLabel: _sortLabel,
                    selectedBrandId: _selectedBrandId,
                    selectedBrandName: selectedBrandName,
                    brandOptionsFuture: _brandOptionsFuture,
                    onSortSelected: _setSort,
                    onBrandSelected: _setBrand,
                  ),
                ),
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
                        return ProductCard(
                          product: products[index],
                          showSize: _isClothesCategory(widget.categoryName),
                          compact: true,
                        );
                      },
                      childCount: products.length,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 72 + MediaQuery.paddingOf(context).bottom,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String? _selectedBrandName(List<ProductListItemModel> products) {
    final brandId = _selectedBrandId;
    if (brandId == null) return null;

    for (final product in products) {
      if (product.brandId == brandId && product.brandName.isNotEmpty) {
        return product.brandName;
      }
    }

    return null;
  }

  List<ProductListItemModel> _applyLocalSort(
    List<ProductListItemModel> products,
  ) {
    final sorted = List<ProductListItemModel>.from(products);

    switch (_sortBy) {
      case _oldest:
        sorted.sort(_compareByCreatedAtAscending);
        break;
      case _priceLowHigh:
        sorted.sort(
          (a, b) => _priceValue(a.sellingPrice).compareTo(
            _priceValue(b.sellingPrice),
          ),
        );
        break;
      case _priceHighLow:
        sorted.sort(
          (a, b) => _priceValue(b.sellingPrice).compareTo(
            _priceValue(a.sellingPrice),
          ),
        );
        break;
      case _nameAsc:
        sorted.sort((a, b) => a.productName.compareTo(b.productName));
        break;
      case _nameDesc:
        sorted.sort((a, b) => b.productName.compareTo(a.productName));
        break;
      case _latest:
      default:
        sorted.sort(_compareByCreatedAtDescending);
        break;
    }

    return sorted;
  }
}

class _CollectionEmptyState extends StatelessWidget {
  const _CollectionEmptyState();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xffF0F0EE),
                  shape: BoxShape.circle,
                ),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: Icon(Icons.grid_view_outlined,
                      size: 26, color: Color(0xff858580)),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Explore the Collection',
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                    color: const Color(0xff3F3F3B)),
              ),
              const SizedBox(height: 8),
              Text(
                "There's nothing to explore here just yet. Check back soon!",
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    height: 1.5,
                    color: const Color(0xff73736F)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

int _compareByCreatedAtDescending(
  ProductListItemModel a,
  ProductListItemModel b,
) {
  final aDate = a.createdAt;
  final bDate = b.createdAt;

  if (aDate == null && bDate == null) {
    return b.id.compareTo(a.id);
  }
  if (aDate == null) return 1;
  if (bDate == null) return -1;

  return bDate.compareTo(aDate);
}

int _compareByCreatedAtAscending(
  ProductListItemModel a,
  ProductListItemModel b,
) {
  final aDate = a.createdAt;
  final bDate = b.createdAt;

  if (aDate == null && bDate == null) {
    return a.id.compareTo(b.id);
  }
  if (aDate == null) return 1;
  if (bDate == null) return -1;

  return aDate.compareTo(bDate);
}

double _priceValue(String value) {
  final normalized = value.replaceAll(RegExp(r'[^0-9.]'), '');
  return double.tryParse(normalized) ?? 0;
}

class _ProductFilterBar extends StatelessWidget {
  const _ProductFilterBar({
    required this.sortLabel,
    required this.selectedBrandId,
    required this.selectedBrandName,
    required this.brandOptionsFuture,
    required this.onSortSelected,
    required this.onBrandSelected,
  });

  final String sortLabel;
  final int? selectedBrandId;
  final String? selectedBrandName;
  final Future<List<BrandFilterModel>>? brandOptionsFuture;
  final ValueChanged<String?> onSortSelected;
  final ValueChanged<int?> onBrandSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          PopupMenuButton<String>(
            padding: EdgeInsets.zero,
            position: PopupMenuPosition.under,
            onSelected: onSortSelected,
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: _ProductsGridState._latest,
                child: Text('Latest'),
              ),
              PopupMenuItem(
                value: _ProductsGridState._oldest,
                child: Text('Oldest'),
              ),
              PopupMenuItem(
                value: _ProductsGridState._priceLowHigh,
                child: Text('Price: Low to High'),
              ),
              PopupMenuItem(
                value: _ProductsGridState._priceHighLow,
                child: Text('Price: High to Low'),
              ),
              PopupMenuItem(
                value: _ProductsGridState._nameAsc,
                child: Text('Name: A to Z'),
              ),
              PopupMenuItem(
                value: _ProductsGridState._nameDesc,
                child: Text('Name: Z to A'),
              ),
            ],
            child: _FilterChipButton(
              icon: Icons.sort,
              label: sortLabel,
            ),
          ),
          FutureBuilder<List<BrandFilterModel>>(
            future: brandOptionsFuture,
            builder: (context, snapshot) {
              final brands = snapshot.data ?? const <BrandFilterModel>[];

              final brandLabel = selectedBrandName ??
                  _brandNameForId(brands, selectedBrandId) ??
                  'All brands';

              return PopupMenuButton<int?>(
                padding: EdgeInsets.zero,
                position: PopupMenuPosition.under,
                enabled: brands.isNotEmpty,
                onSelected: onBrandSelected,
                itemBuilder: (context) => [
                  const PopupMenuItem<int?>(
                    value: -1,
                    child: Text('All brands'),
                  ),
                  for (final brand in brands)
                    PopupMenuItem<int?>(
                      value: brand.id,
                      child: Text(brand.brandName),
                    ),
                ],
                child: _FilterChipButton(
                  icon: Icons.filter_list,
                  label: brandLabel,
                  isLoading:
                      snapshot.connectionState == ConnectionState.waiting,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

String? _brandNameForId(List<BrandFilterModel> brands, int? brandId) {
  if (brandId == null) return null;

  for (final brand in brands) {
    if (brand.id == brandId) return brand.brandName;
  }

  return null;
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.icon,
    required this.label,
    // required this.maxWidth,
    this.isLoading = false,
  });

  final IconData icon;
  final String label;
  // final double maxWidth;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      constraints: const BoxConstraints(
        minHeight: 34,
        // maxWidth: maxWidth,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xffF3F6FB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xffE7ECF3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 16,
            color: Colors.black87,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              isLoading ? 'Loading...' : label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.1,
              ),
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 16,
            color: Colors.black54,
          ),
        ],
      ),
    );
  }
}

bool _isClothesCategory(String categoryName) {
  final normalized = categoryName.trim().toLowerCase();
  return normalized == 'clothes' ||
      normalized == 'clothing' ||
      normalized.contains('clothes');
}
