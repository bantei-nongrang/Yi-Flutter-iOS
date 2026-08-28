import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Models/product_detail_arguments.dart';
import 'package:yi_app/Models/product_detail_model.dart';
import 'package:yi_app/Models/wishlist_item_model.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/Services/auth_api_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/cart_api_service.dart';
import 'package:yi_app/Services/product_api_service.dart';
import 'package:yi_app/Services/wishlist_api_service.dart';
import 'package:yi_app/app_colors.dart';
import 'package:yi_app/product_image_constants.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.arguments,
  });

  final ProductDetailArguments arguments;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  final CartApiService _cartApiService = CartApiService();
  final ProductApiService _productApiService = ProductApiService();
  final WishlistApiService _wishlistApiService = WishlistApiService();

  late Future<ProductDetailModel> _productDetailFuture;
  ProductDetailModel? _productDetail;
  Map<String, dynamic>? _currentUserProfile;
  bool _isAddingToWishlist = false;
  bool _isWishlisted = false;
  int? _wishlistId;

  ProductDetailArguments get arguments => widget.arguments;
  String get _currentProductName =>
      _productDetail?.productName ?? arguments.productName ?? '';
  ProductDetailVariantModel? get _selectedVariant {
    final detail = _productDetail;
    if (detail == null) return null;

    return detail.variantByKey(_selectedVariantKey);
  }

  ProductDetailVariantModel? get _displayVariant {
    final detail = _productDetail;
    if (detail == null) return null;

    return _selectedVariant ?? detail.primaryVariant;
  }

  String get _currentPrice =>
      _displayVariant?.sellingPrice ??
      _productDetail?.sellingPrice ??
      arguments.price ??
      '';
  int? get _currentStock =>
      _displayVariant?.stock ?? _productDetail?.stock ?? arguments.stock;
  String? _selectedVariantKey;
  String? _selectedFallbackSize;

  List<String> get _availableSizes {
    if (!arguments.showSize) return const [];
    final detailSize = _productDetail?.size.trim() ?? '';
    return _parseSizes(detailSize.isNotEmpty ? detailSize : arguments.size);
  }

  List<ProductDetailVariantModel> get _availableVariants {
    return _productDetail?.variants ?? const [];
  }

  List<ProductDetailVariantModel> get _fashionVariants {
    return _availableVariants
        .where((variant) => variant.type == ProductDetailVariantType.fashion)
        .toList(growable: false);
  }

  @override
  void initState() {
    super.initState();
    _productDetailFuture = _fetchProductDetail();
    _loadCurrentUserProfile();
    _syncWishlistState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _loadCurrentUserProfile() async {
    try {
      final sanctumToken = await _authTokenStorage.readSanctumToken();
      if (sanctumToken == null || sanctumToken.isEmpty) return;

      final response = await AuthApiService().profile(
        sanctumToken: sanctumToken,
      );
      final profileData = AuthApiService().extractUserData(response.data);
      if (!mounted || profileData == null) return;

      setState(() {
        _currentUserProfile = profileData;
      });
    } catch (_) {
      // If profile lookup fails, we simply hide edit/delete actions.
    }
  }

  int? get _currentUserId {
    final profile = _currentUserProfile;
    if (profile == null) return null;

    final rawId = profile['id'] ?? profile['user_id'] ?? profile['userId'];
    return int.tryParse(rawId?.toString() ?? '');
  }

  String get _currentUserName {
    final profile = _currentUserProfile;
    if (profile == null) return '';

    final rawName = profile['name'] ?? profile['full_name'] ?? profile['fullName'];
    return rawName?.toString().trim() ?? '';
  }

  bool _isMyReview(ProductReviewModel review) {
    final currentUserId = _currentUserId;
    if (currentUserId != null && review.userId != null) {
      return review.userId == currentUserId;
    }

    final currentUserName = _currentUserName.toLowerCase();
    final reviewName = review.customerName.trim().toLowerCase();
    return currentUserName.isNotEmpty && currentUserName == reviewName;
  }

  Future<void> _reloadProductDetail() async {
    setState(() {
      _productDetailFuture = _fetchProductDetail();
    });
  }

  Future<ProductDetailModel> _fetchProductDetail() async {
    final detail = await _productApiService.fetchProductDetail(
      arguments.productId,
    );

    if (mounted) {
      setState(() {
        _productDetail = detail;
        final variants = detail.variants;
        if (variants.length == 1) {
          _selectedVariantKey = variants.first.key;
        }

        final sizes = _parseSizes(
          detail.size.trim().isNotEmpty ? detail.size : arguments.size,
        );
        if (variants.isEmpty &&
            arguments.showSize &&
            _selectedFallbackSize == null &&
            sizes.length == 1) {
          _selectedFallbackSize = sizes.first;
        }
      });
      _syncWishlistState();
    }

    return detail;
  }

  WishlistItemModel? _findCurrentWishlistItem(List<WishlistItemModel> items) {
    final currentProductId = arguments.productId;
    final currentName = _currentProductName.trim().toLowerCase();

    for (final item in items) {
      if (item.productId == currentProductId && currentProductId > 0) {
        return item;
      }

      final sameName = item.productName.trim().toLowerCase() == currentName;
      final samePrice =
          item.sellingPrice.isEmpty || item.sellingPrice == _currentPrice;

      if (sameName && samePrice) {
        return item;
      }
    }

    return null;
  }

  Future<void> _syncWishlistState() async {
    try {
      final sanctumToken = await _authTokenStorage.readSanctumToken();
      if (sanctumToken == null || sanctumToken.isEmpty) return;

      final wishlistItems = await _wishlistApiService.fetchWishlist(
        sanctumToken: sanctumToken,
      );
      final currentWishlistItem = _findCurrentWishlistItem(wishlistItems);

      if (!mounted) return;
      setState(() {
        _isWishlisted = currentWishlistItem != null;
        _wishlistId = currentWishlistItem?.wishlistId;
      });
    } catch (_) {
      // Keep the default empty-heart state if wishlist status cannot be loaded.
    }
  }

  Future<void> _addToWishlist() async {
    if (_isAddingToWishlist) return;

    setState(() {
      _isAddingToWishlist = true;
    });

    try {
      final sanctumToken = await _authTokenStorage.readSanctumToken();
      if (sanctumToken == null || sanctumToken.isEmpty) {
        throw StateError('Please login to add wishlist');
      }

      await _wishlistApiService.addToWishlist(
        sanctumToken: sanctumToken,
        productId: arguments.productId,
      );

      final wishlistItems = await _wishlistApiService.fetchWishlist(
        sanctumToken: sanctumToken,
      );
      final currentWishlistItem = _findCurrentWishlistItem(wishlistItems);

      if (!mounted) return;
      setState(() {
        _isWishlisted = true;
        _wishlistId = currentWishlistItem?.wishlistId;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Added to wishlist')),
      );
    } on DioException catch (exception) {
      if (!mounted) return;
      final message = exception.response?.data is Map
          ? exception.response?.data['message']?.toString()
          : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message ?? 'Failed to add wishlist')),
      );
    } catch (exception) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.toString())),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isAddingToWishlist = false;
        });
      }
    }
  }

  Future<void> _removeFromWishlist() async {
    if (_isAddingToWishlist) return;

    setState(() {
      _isAddingToWishlist = true;
    });

    try {
      final sanctumToken = await _authTokenStorage.readSanctumToken();
      if (sanctumToken == null || sanctumToken.isEmpty) {
        throw StateError('Please login to update wishlist');
      }

      var wishlistId = _wishlistId;
      if (wishlistId == null) {
        final wishlistItems = await _wishlistApiService.fetchWishlist(
          sanctumToken: sanctumToken,
        );
        final currentWishlistItem = _findCurrentWishlistItem(wishlistItems);
        wishlistId = currentWishlistItem?.wishlistId;
      }

      if (wishlistId == null || wishlistId <= 0) {
        throw StateError('Wishlist item not found');
      }

      await _wishlistApiService.removeFromWishlist(
        sanctumToken: sanctumToken,
        wishlistId: wishlistId,
      );

      if (!mounted) return;
      setState(() {
        _isWishlisted = false;
        _wishlistId = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Removed from wishlist')),
      );
    } on DioException catch (exception) {
      if (!mounted) return;
      final message = exception.response?.data is Map
          ? exception.response?.data['message']?.toString()
          : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message ?? 'Failed to remove wishlist')),
      );
    } catch (exception) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.toString())),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isAddingToWishlist = false;
        });
      }
    }
  }

  Future<void> _toggleWishlist() {
    return _isWishlisted ? _removeFromWishlist() : _addToWishlist();
  }

  Future<void> _editReview(ProductReviewModel review) async {
    final result = await _showReviewEditor(
      title: 'Edit review',
      initialRating: review.rating.round().clamp(1, 5).toInt(),
      initialReview: review.review,
      confirmLabel: 'Update',
    );

    if (result == null) return;

    final sanctumToken = await _authTokenStorage.readSanctumToken();
    if (sanctumToken == null || sanctumToken.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to update a review')),
      );
      return;
    }

    try {
      await _productApiService.updateProductReview(
        sanctumToken: sanctumToken,
        productId: arguments.productId,
        rating: result.rating,
        review: result.review,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Review updated successfully')),
      );
      await _reloadProductDetail();
    } on DioException catch (exception) {
      if (!mounted) return;
      final responseData = exception.response?.data;
      final message =
          responseData is Map ? responseData['message']?.toString() : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message ?? 'Failed to update review')),
      );
    } catch (exception) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.toString())),
      );
    }
  }

  Future<void> _deleteReview(ProductReviewModel review) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete review'),
          content: const Text('Do you want to delete this review?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true) return;

    final sanctumToken = await _authTokenStorage.readSanctumToken();
    if (sanctumToken == null || sanctumToken.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to delete a review')),
      );
      return;
    }

    try {
      await _productApiService.deleteProductReview(
        sanctumToken: sanctumToken,
        reviewId: review.id,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Review deleted successfully')),
      );
      await _reloadProductDetail();
    } on DioException catch (exception) {
      if (!mounted) return;
      final responseData = exception.response?.data;
      final message =
          responseData is Map ? responseData['message']?.toString() : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message ?? 'Failed to delete review')),
      );
    } catch (exception) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.toString())),
      );
    }
  }

  Future<_ReviewEditorResult?> _showReviewEditor({
    required String title,
    required int initialRating,
    required String initialReview,
    required String confirmLabel,
  }) async {
    final reviewController = TextEditingController(text: initialReview);
    var selectedRating = initialRating;

    final result = await showDialog<_ReviewEditorResult>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(title),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: List.generate(5, (index) {
                        final rating = index + 1;
                        final isSelected = rating <= selectedRating;
                        return GestureDetector(
                          onTap: () {
                            setDialogState(() {
                              selectedRating = rating;
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Icon(
                              isSelected ? Icons.star : Icons.star_border,
                              color: Colors.amber,
                              size: 28,
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reviewController,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Review',
                        hintText: 'Write your review',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(null),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop(
                      _ReviewEditorResult(
                        rating: selectedRating,
                        review: reviewController.text.trim(),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreenColor,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(confirmLabel),
                ),
              ],
            );
          },
        );
      },
    );

    reviewController.dispose();
    return result;
  }

  Future<void> _addToCart() async {
    if (_productDetail == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please wait for product details')),
      );
      return;
    }

    final productName = _currentProductName;
    if (productName.isEmpty) return;

    final fashionVariants = _fashionVariants;
    final selectedVariant =
        fashionVariants.length > 1 ? _selectedVariant : _displayVariant;
    if (fashionVariants.length > 1 && selectedVariant == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an option')),
      );
      return;
    }

    final stock = _currentStock;
    if (stock != null && stock <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Out of stock')),
      );
      return;
    }

    final availableSizes = _availableSizes;
    if (_availableVariants.isEmpty &&
        arguments.showSize &&
        availableSizes.isNotEmpty &&
        _selectedFallbackSize == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a size')),
      );
      return;
    }

    final cartProvider = context.read<CartProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final serverAdded = await _addSelectedItemToServerCart(selectedVariant);
    if (!serverAdded || !mounted) return;

    final sanctumToken = await _authTokenStorage.readSanctumToken();
    if (sanctumToken != null && sanctumToken.isNotEmpty) {
      await cartProvider.syncFromServer(
        sanctumToken: sanctumToken,
      );
    }

    messenger.showSnackBar(
      const SnackBar(content: Text('Product Added To Cart')),
    );
  }

  Future<bool> _addSelectedItemToServerCart(
    ProductDetailVariantModel? selectedVariant,
  ) async {
    try {
      final sanctumToken = await _authTokenStorage.readSanctumToken();
      if (sanctumToken == null || sanctumToken.isEmpty) {
        if (!mounted) return false;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please login to add items')),
        );
        return false;
      }

      await _cartApiService.addItem(
        sanctumToken: sanctumToken,
        productId: arguments.productId,
        fashionVariantId:
            selectedVariant?.type == ProductDetailVariantType.fashion
                ? selectedVariant?.id
                : null,
        otherVariantId: selectedVariant?.type == ProductDetailVariantType.other
            ? selectedVariant?.id
            : null,
      );

      return true;
    } on DioException catch (exception) {
      if (!mounted) return false;
      final message = exception.response?.data is Map
          ? exception.response?.data['message']?.toString()
          : null;
      final statusCode = exception.response?.statusCode;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            statusCode == 401 || statusCode == 403
                ? 'Session expired. Please login again.'
                : message ?? 'Could not add item to cart',
          ),
        ),
      );
      return false;
    } catch (_) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not add item to cart')),
      );
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedVariant =
        _fashionVariants.length > 1 ? _selectedVariant : _displayVariant;
    final hasVariantSelectionRequired = _fashionVariants.length > 1;
    final hasFallbackSizeSelectionRequired = _availableVariants.isEmpty &&
        arguments.showSize &&
        _availableSizes.isNotEmpty;
    final isSelectionMissing =
        (hasVariantSelectionRequired && selectedVariant == null) ||
            (hasFallbackSizeSelectionRequired && _selectedFallbackSize == null);
    final isOutOfStock = _currentStock != null && _currentStock! <= 0;
    final disableAddToCart = isOutOfStock || isSelectionMissing;
    final addToCartLabel = isOutOfStock
        ? 'Out of stock'
        : hasVariantSelectionRequired && selectedVariant == null
            ? 'Select option'
            : hasFallbackSizeSelectionRequired && _selectedFallbackSize == null
                ? 'Select size'
                : 'Add to cart';

    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      appBar: AppBar(
        title: const Text('Product Details'),
        actions: [
          IconButton(
            onPressed: () => Navigator.of(context).pushNamed('/wishlist'),
            icon: const Icon(Icons.favorite_border),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pushNamed('/cart'),
            icon: const Icon(Icons.shopping_cart_outlined),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: disableAddToCart ? null : _addToCart,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryGreenColor,
                    side: const BorderSide(
                      color: AppColors.primaryGreenColor,
                    ),
                  ),
                  child: Text(addToCartLabel),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pushNamed('/cart'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreenColor,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Go to cart'),
                ),
              ),
            ],
          ),
        ),
      ),
      body: FutureBuilder<ProductDetailModel>(
        future: _productDetailFuture,
        builder: (context, snapshot) {
          final detail = snapshot.data ?? _productDetail;
          final isLoading = snapshot.connectionState == ConnectionState.waiting;

          if (snapshot.hasError && detail == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Failed to load product'),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _productDetailFuture = _fetchProductDetail();
                      });
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          return _ProductDetailBody(
            detail: detail,
            fallbackName: arguments.productName,
            fallbackPrice: arguments.price,
            fallbackImageUrl: arguments.imageUrl,
            fallbackStock: arguments.stock,
            selectedVariantKey: _selectedVariantKey,
            onVariantSelected: (variant) {
              setState(() {
                _selectedVariantKey = variant.key;
              });
            },
            fashionVariants: detail?.fashionVariants ?? const [],
            showSize: arguments.showSize && (detail?.variants.isEmpty ?? true),
            availableSizes: _availableSizes,
            selectedSize: _selectedFallbackSize,
            onSizeSelected: (size) {
              setState(() {
                _selectedFallbackSize = size;
              });
            },
            isLoading: isLoading,
            isAddingToWishlist: _isAddingToWishlist,
            isWishlisted: _isWishlisted,
            onToggleWishlist: _toggleWishlist,
            isMyReview: _isMyReview,
            onEditReview: _editReview,
            onDeleteReview: _deleteReview,
          );
        },
      ),
    );
  }
}

class _ProductDetailBody extends StatelessWidget {
  const _ProductDetailBody({
    required this.detail,
    required this.fallbackName,
    required this.fallbackPrice,
    required this.fallbackImageUrl,
    required this.fallbackStock,
    required this.selectedVariantKey,
    required this.onVariantSelected,
    required this.fashionVariants,
    required this.showSize,
    required this.availableSizes,
    required this.selectedSize,
    required this.onSizeSelected,
    required this.isLoading,
    required this.isAddingToWishlist,
    required this.isWishlisted,
    required this.onToggleWishlist,
    required this.isMyReview,
    required this.onEditReview,
    required this.onDeleteReview,
  });

  final ProductDetailModel? detail;
  final String? fallbackName;
  final String? fallbackPrice;
  final String? fallbackImageUrl;
  final int? fallbackStock;
  final String? selectedVariantKey;
  final ValueChanged<ProductDetailVariantModel> onVariantSelected;
  final List<ProductDetailVariantModel> fashionVariants;
  final bool showSize;
  final List<String> availableSizes;
  final String? selectedSize;
  final ValueChanged<String> onSizeSelected;
  final bool isLoading;
  final bool isAddingToWishlist;
  final bool isWishlisted;
  final Future<void> Function() onToggleWishlist;
  final bool Function(ProductReviewModel review) isMyReview;
  final Future<void> Function(ProductReviewModel review) onEditReview;
  final Future<void> Function(ProductReviewModel review) onDeleteReview;

  @override
  Widget build(BuildContext context) {
    final explicitSelectedVariant = detail?.variantByKey(selectedVariantKey);
    final displayVariant = explicitSelectedVariant ?? detail?.primaryVariant;
    final productName = detail?.productName ?? fallbackName ?? '';
    final isFashionVariant =
        displayVariant?.type == ProductDetailVariantType.fashion;
    final price = displayVariant?.sellingPrice ??
        detail?.sellingPrice ??
        fallbackPrice ??
        '';
    final variantLabel = isFashionVariant
        ? ''
        : displayVariant?.variantName.trim() ?? '';
    final mrp = displayVariant?.mrp ?? '';
    final discountPercentage =
        displayVariant?.discountPercentage ?? detail?.discountPercentage ?? '';
    final images = detail?.images ?? const <ProductDetailImageModel>[];
    final description = detail?.productDescription ?? '';
    final manufactureDate = detail?.manufactureDate ?? '';
    final expiryDate = detail?.expiryDate ?? '';
    final averageRating = detail?.averageRating ?? 0;
    final ratingCount = detail?.ratingCount ?? 0;
    final reviews = detail?.reviews ?? const <ProductReviewModel>[];
    final stock = fashionVariants.length > 1 && explicitSelectedVariant == null
        ? null
        : displayVariant?.stock ?? detail?.stock ?? fallbackStock;

    return ListView(
      physics: const BouncingScrollPhysics(),
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: kLaravelProductImageAspectRatio,
                child: Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    Center(
                      child: _ProductImageGallery(
                        images: images,
                        fallbackImageUrl: fallbackImageUrl,
                      ),
                    ),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Material(
                        color: Colors.white,
                        shape: const CircleBorder(),
                        elevation: 2,
                        child: IconButton(
                          onPressed:
                              isAddingToWishlist ? null : onToggleWishlist,
                          icon: isAddingToWishlist
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  isWishlisted
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: isWishlisted
                                      ? AppColors.redAccentColor
                                      : Colors.black87,
                                ),
                        ),
                      ),
                    ),
                    if (isLoading)
                      const Positioned(
                        left: 0,
                        bottom: 0,
                        child: SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text.rich(
                TextSpan(
                  text: productName.isEmpty ? 'Product' : productName,
                  children: [
                    if (variantLabel.isNotEmpty)
                      TextSpan(
                        text: ' $variantLabel',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                      ),
                  ],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      price.isEmpty ? 'Price unavailable' : '₹$price',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (mrp.isNotEmpty && mrp != price) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'MRP ₹$mrp',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
                          decoration: TextDecoration.lineThrough,
                          decorationThickness: 1.5,
                        ),
                      ),
                    ),
                  ],
                  if (discountPercentage.isNotEmpty &&
                      discountPercentage != '0') ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '$discountPercentage% off',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.green,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (ratingCount > 0) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.star,
                      size: 18,
                      color: Colors.amber,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      averageRating.toStringAsFixed(1),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '($ratingCount reviews)',
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              if (stock != null) ...[
                Text(
                  stock <= 0 ? 'Out of stock' : 'In stock: $stock',
                  style: TextStyle(
                    color:
                        stock <= 0 ? Colors.red : AppColors.primaryGreenColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (fashionVariants.isNotEmpty)
                _VariantSelector(
                  variants: fashionVariants,
                  selectedVariantKey: selectedVariantKey,
                  onVariantSelected: onVariantSelected,
                )
              else if (showSize && availableSizes.isNotEmpty)
                _SizeSelector(
                  availableSizes: availableSizes,
                  selectedSize: selectedSize,
                  onSizeSelected: onSizeSelected,
                ),
              if (manufactureDate.isNotEmpty || expiryDate.isNotEmpty)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (manufactureDate.isNotEmpty)
                      Text(
                        'Manufacture date: $manufactureDate',
                        style: Theme.of(context).textTheme.displaySmall,
                      ),
                    if (expiryDate.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Expiry date: $expiryDate',
                          style: Theme.of(context).textTheme.displaySmall,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Product Details',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description.isEmpty ? 'Description unavailable' : description,
                style: const TextStyle(
                  height: 1.4,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 20),
              if (reviews.isNotEmpty) ...[
                const SizedBox(height: 20),
                const Text(
                  'Reviews',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: reviews.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final review = reviews[index];
                    return _ReviewCard(
                      review: review,
                      canEdit: false,
                      onEdit: () {},
                      onDelete: () {},
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _VariantSelector extends StatelessWidget {
  const _VariantSelector({
    required this.variants,
    required this.selectedVariantKey,
    required this.onVariantSelected,
  });

  final List<ProductDetailVariantModel> variants;
  final String? selectedVariantKey;
  final ValueChanged<ProductDetailVariantModel> onVariantSelected;

  @override
  Widget build(BuildContext context) {
    final hasFashionVariant = variants.any(
      (variant) => variant.type == ProductDetailVariantType.fashion,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          hasFashionVariant ? 'Select size' : 'Select option',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final variant in variants)
              ChoiceChip(
                label: Text(variant.label),
                selected: selectedVariantKey == variant.key,
                selectedColor: AppColors.primaryGreenColor.withOpacity(0.15),
                labelStyle: TextStyle(
                  color: selectedVariantKey == variant.key
                      ? AppColors.primaryGreenColor
                      : Colors.black87,
                  fontWeight: FontWeight.w600,
                ),
                side: BorderSide(
                  color: selectedVariantKey == variant.key
                      ? AppColors.primaryGreenColor
                      : Colors.grey.shade300,
                ),
                onSelected: (_) => onVariantSelected(variant),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _SizeSelector extends StatelessWidget {
  const _SizeSelector({
    required this.availableSizes,
    required this.selectedSize,
    required this.onSizeSelected,
  });

  final List<String> availableSizes;
  final String? selectedSize;
  final ValueChanged<String> onSizeSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Select size',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final size in availableSizes)
              ChoiceChip(
                label: Text(size),
                selected: selectedSize == size,
                selectedColor: AppColors.primaryGreenColor.withOpacity(0.15),
                labelStyle: TextStyle(
                  color: selectedSize == size
                      ? AppColors.primaryGreenColor
                      : Colors.black87,
                  fontWeight: FontWeight.w600,
                ),
                side: BorderSide(
                  color: selectedSize == size
                      ? AppColors.primaryGreenColor
                      : Colors.grey.shade300,
                ),
                onSelected: (_) => onSizeSelected(size),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _ProductImageGallery extends StatefulWidget {
  const _ProductImageGallery({
    required this.images,
    required this.fallbackImageUrl,
  });

  final List<ProductDetailImageModel> images;
  final String? fallbackImageUrl;

  @override
  State<_ProductImageGallery> createState() => _ProductImageGalleryState();
}

class _ProductImageGalleryState extends State<_ProductImageGallery> {
  final PageController _pageController = PageController();
  int _selectedIndex = 0;

  List<String> get _imageUrls {
    final urls = widget.images
        .map((image) => image.url)
        .where((url) => url.isNotEmpty)
        .toList();

    final fallback = widget.fallbackImageUrl;
    if (urls.isEmpty && fallback != null && fallback.isNotEmpty) {
      return [fallback];
    }

    return urls;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final imageUrls = _imageUrls;
    if (imageUrls.isEmpty) {
      return const Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Colors.grey,
          size: 54,
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: imageUrls.length,
            onPageChanged: (index) {
              setState(() {
                _selectedIndex = index;
              });
            },
            itemBuilder: (context, index) {
              return _ProductDetailImage(imageUrl: imageUrls[index]);
            },
          ),
        ),
        if (imageUrls.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              imageUrls.length,
              (index) => GestureDetector(
                onTap: () {
                  _pageController.animateToPage(
                    index,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOut,
                  );
                },
                child: Container(
                  height: 7,
                  width: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: index == _selectedIndex
                        ? AppColors.primaryGreenColor
                        : Colors.grey.shade300,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ProductDetailImage extends StatelessWidget {
  const _ProductDetailImage({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Image.network(
      imageUrl,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return const Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            color: Colors.grey,
            size: 54,
          ),
        );
      },
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.review,
    required this.canEdit,
    required this.onEdit,
    required this.onDelete,
  });

  final ProductReviewModel review;
  final bool canEdit;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final customerName =
        review.customerName.isEmpty ? 'Customer' : review.customerName;
    final reviewText =
        review.review.isEmpty ? 'No review text provided.' : review.review;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xffF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  customerName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star, size: 14, color: Colors.amber),
                  const SizedBox(width: 2),
                  Text(
                    review.rating.toStringAsFixed(1),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (canEdit) ...[
                    const SizedBox(width: 4),
                    PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      iconSize: 18,
                      onSelected: (value) {
                        switch (value) {
                          case 'edit':
                            onEdit();
                            break;
                          case 'delete':
                            onDelete();
                            break;
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem<String>(
                          value: 'edit',
                          child: Text('Edit'),
                        ),
                        PopupMenuItem<String>(
                          value: 'delete',
                          child: Text('Delete'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
          if (review.createdAt.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              review.createdAt,
              style: Theme.of(context).textTheme.displaySmall,
            ),
          ],
          const SizedBox(height: 8),
          Text(
            reviewText,
            style: const TextStyle(height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _ReviewEditorResult {
  const _ReviewEditorResult({
    required this.rating,
    required this.review,
  });

  final int rating;
  final String review;
}

List<String> _parseSizes(String? rawSize) {
  final size = rawSize?.trim() ?? '';
  if (size.isEmpty) return const [];

  final values = size
      .split(RegExp(r'[,/|;]'))
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toSet()
      .toList();

  return values.isEmpty ? [size] : values;
}
