import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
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

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim();
    const searchCardHeight = 250.0;
    final showSuggestions = query.isNotEmpty && _suggestions.isNotEmpty;
    final showRecentSearches = query.isEmpty && _recentSearches.isNotEmpty;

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
                    child: TextField(
                      autofocus: true,
                      controller: _searchController,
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
                          vertical: 14,
                        ),
                      ),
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
              if (showSuggestions)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: math.min(
                          380.0,
                          MediaQuery.sizeOf(context).height * 0.46,
                        ),
                      ),
                      child: _SuggestionPanel(
                        suggestions: _suggestions,
                        query: query,
                        onTapSuggestion: (product) {
                          _searchController.text = product.productName;
                          _searchController.selection =
                              TextSelection.collapsed(
                            offset: product.productName.length,
                          );
                          _addRecentSearch(product.productName);
                          FocusScope.of(context).unfocus();
                          _loadProducts();
                        },
                      ),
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

class _SuggestionPanel extends StatelessWidget {
  const _SuggestionPanel({
    required this.suggestions,
    required this.query,
    required this.onTapSuggestion,
  });

  final List<ProductListItemModel> suggestions;
  final String query;
  final ValueChanged<ProductListItemModel> onTapSuggestion;

  @override
  Widget build(BuildContext context) {
    final visibleSuggestions = suggestions.take(5).toList(growable: false);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xffE6E8EE)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              decoration: const BoxDecoration(
                color: Color(0xffFAFBFD),
                border: Border(
                  bottom: BorderSide(color: Color(0xffECEFF4)),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    height: 30,
                    width: 30,
                    decoration: BoxDecoration(
                      color: const Color(0xffF2F5F9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.trending_up, size: 18),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Top matches',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  Text(
                    '${visibleSuggestions.length}',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            if (visibleSuggestions.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'No suggestions yet',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              )
            else if (visibleSuggestions.length == 1)
              ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 6),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: visibleSuggestions.length,
                separatorBuilder: (context, index) => const Divider(
                  height: 1,
                  indent: 72,
                  endIndent: 16,
                  color: Color(0xffECEFF4),
                ),
                itemBuilder: (context, index) {
                  final product = visibleSuggestions[index];
                  return InkWell(
                    onTap: () => onTapSuggestion(product),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          _SuggestionThumb(imageUrl: product.imageUrl),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _SuggestionTitle(
                                  text: product.productName,
                                  query: query,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  product.brandName.isNotEmpty
                                      ? '${product.brandName}${product.sellingPrice.isNotEmpty ? '  -  \u20B9${product.sellingPrice}' : ''}'
                                      : (product.sellingPrice.isNotEmpty
                                          ? '\u20B9${product.sellingPrice}'
                                          : 'Tap to search'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            height: 32,
                            width: 32,
                            decoration: BoxDecoration(
                              color: const Color(0xffF2F5F9),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.north_east,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              )
              else
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  itemCount: visibleSuggestions.length,
                  separatorBuilder: (context, index) => const Divider(
                    height: 1,
                    indent: 72,
                    endIndent: 16,
                    color: Color(0xffECEFF4),
                  ),
                  itemBuilder: (context, index) {
                    final product = visibleSuggestions[index];
                    return InkWell(
                      onTap: () => onTapSuggestion(product),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            _SuggestionThumb(imageUrl: product.imageUrl),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _SuggestionTitle(
                                    text: product.productName,
                                    query: query,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    product.brandName.isNotEmpty
                                        ? '${product.brandName}${product.sellingPrice.isNotEmpty ? '  -  \u20B9${product.sellingPrice}' : ''}'
                                        : (product.sellingPrice.isNotEmpty
                                            ? '\u20B9${product.sellingPrice}'
                                            : 'Tap to search'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              height: 32,
                              width: 32,
                              decoration: BoxDecoration(
                                color: const Color(0xffF2F5F9),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.north_east,
                                size: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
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
      borderRadius: BorderRadius.circular(18),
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

class _SuggestionTitle extends StatelessWidget {
  const _SuggestionTitle({
    required this.text,
    required this.query,
  });

  final String text;
  final String query;

  @override
  Widget build(BuildContext context) {
    if (query.isEmpty) {
      return Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      );
    }

    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final matchIndex = lowerText.indexOf(lowerQuery);

    if (matchIndex < 0) {
      return Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      );
    }

    final before = text.substring(0, matchIndex);
    final match = text.substring(matchIndex, matchIndex + query.length);
    final after = text.substring(matchIndex + query.length);

    return RichText(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: DefaultTextStyle.of(context).style.copyWith(
              fontWeight: FontWeight.w600,
              color: Colors.black,
            ),
        children: [
          TextSpan(text: before),
          TextSpan(
            text: match,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          TextSpan(text: after),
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
