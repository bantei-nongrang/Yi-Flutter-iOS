import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:yi_app/Models/product_list_item_model.dart';
import 'package:yi_app/Services/product_api_service.dart';
import 'package:yi_app/product_image_constants.dart';

import '../UI/Widgets/Atoms/card_product.dart';
import '../app_colors.dart';

class ProductSearchScreen extends StatefulWidget {
  const ProductSearchScreen({
    super.key,
    this.initialQuery = '',
  });

  final String initialQuery;

  @override
  State<ProductSearchScreen> createState() => _ProductSearchScreenState();
}

class _ProductSearchScreenState extends State<ProductSearchScreen> {
  static const String _latest = 'latest';
  static const String _oldest = 'oldest';
  static const String _priceLowHigh = 'price_low_high';
  static const String _priceHighLow = 'price_high_low';
  static const String _nameAsc = 'name_asc';
  static const String _nameDesc = 'name_desc';

  final ProductApiService _searchApiService = ProductApiService();
  late final TextEditingController _searchController;
  Timer? _debounce;
  int _requestToken = 0;

  List<ProductListItemModel> _products = [];
  List<ProductListItemModel> _suggestions = [];
  bool _isLoading = false;
  String? _errorMessage;
  String _sortBy = _latest;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialQuery);
    _loadProducts();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    final requestToken = ++_requestToken;
    final query = _searchController.text.trim();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final products = query.isNotEmpty
          ? await _searchApiService.searchProducts(query)
          : await _searchApiService.sortProducts(_sortBy);

      if (!mounted || requestToken != _requestToken) return;

      final sortedProducts = query.isNotEmpty
          ? _applyLocalSort(products)
          : _applyLocalSort(products);

      setState(() {
        _products = sortedProducts;
        _suggestions = query.isEmpty ? const [] : sortedProducts.take(5).toList();
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || requestToken != _requestToken) return;

      setState(() {
        _errorMessage = 'Failed to load products';
        _isLoading = false;
        _products = const [];
        _suggestions = const [];
      });
      debugPrint('Product search failed: $error');
    }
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
        sorted.sort((a, b) => _priceValue(a.sellingPrice).compareTo(
              _priceValue(b.sellingPrice),
            ));
        break;
      case _priceHighLow:
        sorted.sort((a, b) => _priceValue(b.sellingPrice).compareTo(
              _priceValue(a.sellingPrice),
            ));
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

  void _onQueryChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _loadProducts);
  }

  void _submitSearch([String? value]) {
    if (value != null && value != _searchController.text) {
      _searchController.text = value;
      _searchController.selection = TextSelection.collapsed(
        offset: value.length,
      );
    }

    FocusScope.of(context).unfocus();
    _loadProducts();
  }

  void _setSort(String? sortBy) {
    if (sortBy == null || sortBy == _sortBy) return;

    setState(() {
      _sortBy = sortBy;
    });
    _loadProducts();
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
    final query = _searchController.text.trim();
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = (screenWidth - 24 - 24 - 8) / 2;
    const textSectionHeight = 92.0;
    final imageHeight = productImageHeightForWidth(cardWidth);
    final childAspectRatio = cardWidth / (imageHeight + textSectionHeight);

    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      appBar: AppBar(
        title: const Text('Search products'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort),
            onSelected: _setSort,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _latest,
                child: const Text('Latest'),
              ),
              PopupMenuItem(
                value: _oldest,
                child: const Text('Oldest'),
              ),
              PopupMenuItem(
                value: _priceLowHigh,
                child: const Text('Price: Low to High'),
              ),
              PopupMenuItem(
                value: _priceHighLow,
                child: const Text('Price: High to Low'),
              ),
              PopupMenuItem(
                value: _nameAsc,
                child: const Text('Name: A to Z'),
              ),
              PopupMenuItem(
                value: _nameDesc,
                child: const Text('Name: Z to A'),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await _loadProducts();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                  child: Material(
                    elevation: 2,
                    borderRadius: BorderRadius.circular(14),
                    color: Colors.white,
                    child: TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      onChanged: _onQueryChanged,
                      onSubmitted: _submitSearch,
                      decoration: InputDecoration(
                        hintText: 'Search products, brands, categories',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchController.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                  _loadProducts();
                                },
                              ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.black12),
                        ),
                        child: Text(
                          _sortLabel,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: _loadProducts,
                        child: const Text('Refresh'),
                      ),
                    ],
                  ),
                ),
              ),
              if (query.isNotEmpty && _suggestions.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: math.min(
                          320.0,
                          MediaQuery.sizeOf(context).height * 0.35,
                        ),
                      ),
                      child: _SuggestionPanel(
                        suggestions: _suggestions,
                        onTapSuggestion: (product) {
                          _searchController.text = product.productName;
                          _searchController.selection =
                              TextSelection.collapsed(
                            offset: product.productName.length,
                          );
                          FocusScope.of(context).unfocus();
                          _loadProducts();
                        },
                      ),
                    ),
                  ),
                ),
              const SliverToBoxAdapter(
                child: SizedBox(height: 8),
              ),
              if (_isLoading && _products.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_errorMessage != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_errorMessage!),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _loadProducts,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (_products.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text('No products found'),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: childAspectRatio,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        return ProductCard(
                          product: _products[index],
                          showSize: false,
                        );
                      },
                      childCount: _products.length,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuggestionPanel extends StatelessWidget {
  const _SuggestionPanel({
    required this.suggestions,
    required this.onTapSuggestion,
  });

  final List<ProductListItemModel> suggestions;
  final ValueChanged<ProductListItemModel> onTapSuggestion;

  @override
  Widget build(BuildContext context) {
    final visibleSuggestions = suggestions.take(5).toList(growable: false);

    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(
              'Suggestions',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.zero,
              itemCount: visibleSuggestions.length,
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final product = visibleSuggestions[index];
                return ListTile(
                  dense: true,
                  leading: _SuggestionThumb(imageUrl: product.imageUrl),
                  title: Text(
                    product.productName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    product.brandName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.north_east, size: 18),
                  onTap: () => onTapSuggestion(product),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionThumb extends StatelessWidget {
  const _SuggestionThumb({required this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return const CircleAvatar(
        backgroundColor: Color(0xffEEF5FF),
        child: Icon(Icons.image_not_supported_outlined, size: 18),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        url,
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return const CircleAvatar(
            backgroundColor: Color(0xffEEF5FF),
            child: Icon(Icons.image_not_supported_outlined, size: 18),
          );
        },
      ),
    );
  }
}
