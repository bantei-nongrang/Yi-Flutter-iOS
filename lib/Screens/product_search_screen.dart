import 'dart:async';

import 'package:flutter/material.dart';
import 'package:yi_app/Models/product_detail_arguments.dart';
import 'package:yi_app/Models/product_list_item_model.dart';
import 'package:yi_app/Services/product_api_service.dart';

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
  late final FocusNode _searchFocusNode;
  Timer? _debounce;
  int _requestToken = 0;

  List<ProductListItemModel> _products = [];
  List<ProductListItemModel> _suggestions = [];
  final List<String> _recentSearches = [];
  bool _isLoading = false;
  String? _errorMessage;
  String _sortBy = _latest;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialQuery);
    _searchFocusNode = FocusNode()..addListener(_onSearchFocusChanged);
    _loadProducts();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocusNode
      ..removeListener(_onSearchFocusChanged)
      ..dispose();
    super.dispose();
  }

  void _onSearchFocusChanged() {
    if (mounted) setState(() {});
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
        _suggestions =
            query.isEmpty ? const [] : sortedProducts.take(5).toList();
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
    _requestToken++;
    setState(() {
      _suggestions = const [];
      _isLoading = value.trim().isNotEmpty;
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _loadProducts);
  }

  void _openSuggestedProduct(ProductListItemModel product) {
    final query = _searchController.text.trim();
    if (query.isNotEmpty) _addRecentSearch(query);

    FocusScope.of(context).unfocus();
    Navigator.of(context).pushNamed(
      '/product/detail',
      arguments: ProductDetailArguments(
        productId: product.detailProductId,
        productName: product.productName,
        price: product.sellingPrice,
        imageUrl: product.imageUrl,
        stock: product.stock,
        size: product.size,
      ),
    );
  }

  void _submitSearch([String? value]) {
    final submitted = (value ?? _searchController.text).trim();
    if (submitted.isNotEmpty) {
      _addRecentSearch(submitted);
    }

    if (value != null && value != _searchController.text) {
      _searchController.text = value;
      _searchController.selection = TextSelection.collapsed(
        offset: value.length,
      );
    }

    FocusScope.of(context).unfocus();
    _loadProducts();
  }

  void _acceptInlineSuggestion(String value) {
    _searchController.text = value;
    _searchController.selection = TextSelection.collapsed(
      offset: value.length,
    );
    _submitSearch(value);
  }

  void _addRecentSearch(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty) return;

    setState(() {
      _recentSearches.removeWhere(
        (item) => item.toLowerCase() == normalized.toLowerCase(),
      );
      _recentSearches.insert(0, normalized);
      if (_recentSearches.length > 5) {
        _recentSearches.removeLast();
      }
    });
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

  String? get _inlineSuggestion {
    final query = _searchController.text.trim();
    if (query.isEmpty || _suggestions.isEmpty) return null;

    final lowerQuery = query.toLowerCase();
    for (final product in _suggestions) {
      final name = product.productName.trim();
      if (name.length <= query.length) continue;
      if (name.toLowerCase().startsWith(lowerQuery)) return name;
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim();
    const searchCardHeight = 250.0;
    final inlineSuggestion = _inlineSuggestion;
    final showRecentSearches = query.isEmpty && _recentSearches.isNotEmpty;
    final showSuggestionMode = query.isNotEmpty && _searchFocusNode.hasFocus;
    final showSuggestions =
        showSuggestionMode && _suggestions.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      appBar: AppBar(
        title: const Text('Search products'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort),
            onSelected: _setSort,
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: _latest,
                child: Text('Latest'),
              ),
              const PopupMenuItem(
                value: _oldest,
                child: Text('Oldest'),
              ),
              const PopupMenuItem(
                value: _priceLowHigh,
                child: Text('Price: Low to High'),
              ),
              const PopupMenuItem(
                value: _priceHighLow,
                child: Text('Price: High to Low'),
              ),
              const PopupMenuItem(
                value: _nameAsc,
                child: Text('Name: A to Z'),
              ),
              const PopupMenuItem(
                value: _nameDesc,
                child: Text('Name: Z to A'),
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
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.black12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        if (inlineSuggestion != null)
                          IgnorePointer(
                            child: Padding(
                              padding: const EdgeInsets.only(
                                left: 64,
                                right: 86,
                              ),
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: query,
                                      style: const TextStyle(
                                        color: Colors.transparent,
                                      ),
                                    ),
                                    TextSpan(
                                      text: inlineSuggestion.substring(
                                        query.length,
                                      ),
                                      style: TextStyle(
                                        color: Colors.grey.shade400,
                                      ),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: const TextStyle(fontSize: 16),
                              ),
                            ),
                          ),
                        TextField(
                          autofocus: true,
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          textInputAction: TextInputAction.search,
                          onChanged: _onQueryChanged,
                          onSubmitted: _submitSearch,
                          decoration: InputDecoration(
                            hintText: 'Search for milk, bread, chips...',
                            hintStyle: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 14,
                            ),
                            prefixIcon: Icon(
                              Icons.search,
                              color: Colors.grey.shade600,
                            ),
                            suffixIcon: _searchController.text.isEmpty
                                ? null
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (inlineSuggestion != null)
                                        IconButton(
                                          tooltip: 'Use suggestion',
                                          icon: const Icon(Icons.north_east),
                                          onPressed: () =>
                                              _acceptInlineSuggestion(
                                            inlineSuggestion,
                                          ),
                                        ),
                                      IconButton(
                                        icon: const Icon(Icons.clear),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() {});
                                          _loadProducts();
                                        },
                                      ),
                                    ],
                                  ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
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
                      if (query.isNotEmpty)
                        TextButton(
                          onPressed: _loadProducts,
                          child: const Text('Refresh'),
                        ),
                    ],
                  ),
                ),
              ),
              if (showRecentSearches)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: _RecentSearchPanel(
                      items: _recentSearches,
                      onTapItem: (value) {
                        _searchController.text = value;
                        _searchController.selection = TextSelection.collapsed(
                          offset: value.length,
                        );
                        _addRecentSearch(value);
                        FocusScope.of(context).unfocus();
                        _loadProducts();
                      },
                      onClearAll: () {
                        setState(() {
                          _recentSearches.clear();
                        });
                      },
                    ),
                  ),
                ),
              if (showSuggestions)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: _SearchSuggestionsPanel(
                      query: query,
                      products: _suggestions,
                      onSearch: () => _submitSearch(query),
                      onSelectProduct: _openSuggestedProduct,
                    ),
                  ),
                ),
              const SliverToBoxAdapter(
                child: SizedBox(height: 8),
              ),
              if (showSuggestionMode && _isLoading)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                )
              else if (showSuggestionMode && _suggestions.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: Text('No matching products found')),
                  ),
                )
              else if (showSuggestions)
                const SliverToBoxAdapter(child: SizedBox.shrink())
              else if (_isLoading && _products.isEmpty)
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
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      mainAxisExtent: searchCardHeight,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        return ProductCard(
                          product: _products[index],
                          showSize: false,
                          compact: true,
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

class _RecentSearchPanel extends StatelessWidget {
  const _RecentSearchPanel({
    required this.items,
    required this.onTapItem,
    required this.onClearAll,
  });

  final List<String> items;
  final ValueChanged<String> onTapItem;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xffE6E8EE)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Recent searches',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: items.isEmpty ? null : onClearAll,
                  child: const Text('Clear all'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final item in items)
                  ActionChip(
                    label: Text(item),
                    backgroundColor: const Color(0xffF6F8FB),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                      side: const BorderSide(color: Color(0xffE6E8EE)),
                    ),
                    onPressed: () => onTapItem(item),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchSuggestionsPanel extends StatelessWidget {
  const _SearchSuggestionsPanel({
    required this.query,
    required this.products,
    required this.onSearch,
    required this.onSelectProduct,
  });

  final String query;
  final List<ProductListItemModel> products;
  final VoidCallback onSearch;
  final ValueChanged<ProductListItemModel> onSelectProduct;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: Color(0xffE6E8EE)),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(10),
            ),
            onTap: onSearch,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  const Icon(Icons.search, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Search for "$query"',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios, size: 14),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          for (var index = 0; index < products.length; index++) ...[
            _ProductSuggestionTile(
              product: products[index],
              onTap: () => onSelectProduct(products[index]),
            ),
            if (index < products.length - 1)
              const Divider(height: 1, indent: 72),
          ],
        ],
      ),
    );
  }
}

class _ProductSuggestionTile extends StatelessWidget {
  const _ProductSuggestionTile({
    required this.product,
    required this.onTap,
  });

  final ProductListItemModel product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final details = [product.brandName, product.size]
        .where((item) => item.trim().isNotEmpty)
        .join(' - ');

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: 46,
                height: 46,
                child: product.imageUrl == null || product.imageUrl!.isEmpty
                    ? const ColoredBox(
                        color: Color(0xffF3F6FB),
                        child: Icon(Icons.shopping_bag_outlined),
                      )
                    : Image.network(
                        product.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(
                          color: Color(0xffF3F6FB),
                          child: Icon(Icons.shopping_bag_outlined),
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.productName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward_ios, size: 14),
          ],
        ),
      ),
    );
  }
}
