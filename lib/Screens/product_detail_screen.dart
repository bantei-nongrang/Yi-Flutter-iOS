import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:yi_app/Models/product_detail_arguments.dart';
import 'package:yi_app/Models/product_detail_model.dart';
import 'package:yi_app/Models/product_list_item_model.dart';
import 'package:yi_app/Models/wishlist_item_model.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/Services/auth_api_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/cart_api_service.dart';
import 'package:yi_app/Services/product_api_service.dart';
import 'package:yi_app/Services/wishlist_api_service.dart';
import 'package:yi_app/app_colors.dart';
import 'package:yi_app/product_image_constants.dart';
import 'package:yi_app/UI/Widgets/Atoms/app_loading.dart';
import 'package:yi_app/UI/Widgets/Atoms/card_product.dart';
import 'package:yi_app/UI/Widgets/Atoms/cached_product_image.dart';
import 'package:yi_app/UI/Widgets/Atoms/scroll_to_top_button.dart';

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
  bool _isAddingToCart = false;
  bool _isWishlisted = false;
  int? _wishlistId;
  List<ProductReviewModel> _reviews = const [];
  double _averageRating = 0;
  int _ratingCount = 0;
  final Set<int> _pendingReviewIds = <int>{};
  final ScrollController _scrollController = ScrollController();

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

  @override
  void initState() {
    super.initState();
    _productDetailFuture = _fetchProductDetail();
    _loadCurrentUserProfile();
    _syncWishlistState();
  }

  @override
  void dispose() {
    _scrollController.dispose();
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

    final rawName =
        profile['name'] ?? profile['full_name'] ?? profile['fullName'];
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
        _reviews = detail.reviews;
        _averageRating = detail.averageRating;
        _ratingCount = detail.ratingCount;
        final variants = detail.variants;
        final requestedVariantKey = _requestedVariantKey;
        if (requestedVariantKey != null &&
            detail.variantByKey(requestedVariantKey) != null) {
          _selectedVariantKey = requestedVariantKey;
        } else if (variants.isNotEmpty) {
          _selectedVariantKey =
              detail.primaryVariant?.key ?? variants.first.key;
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

  String? get _requestedVariantKey {
    final id = arguments.variantId;
    final type = arguments.variantType?.trim().toLowerCase();
    if (id == null || id <= 0 || (type != 'fashion' && type != 'other')) {
      return null;
    }
    return '$type:$id';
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

  Future<void> _shareProduct() async {
    final productName = _currentProductName.trim();
    final productLabel = productName.isEmpty ? 'this product' : productName;
    final price = _currentPrice.trim();
    final productLink = _productDetail?.shareUrl?.trim();
    if (productLink == null || productLink.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Product sharing is unavailable right now.')),
      );
      return;
    }
    final message = price.isEmpty
        ? 'Check out $productLabel on Yi app:\n$productLink'
        : 'Check out $productLabel for ₹$price on Yi app:\n$productLink';

    await Share.share(
      message,
      subject: productName.isEmpty ? 'Yi product' : productName,
    );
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

    final reviewIndex = _reviews.indexWhere((item) => item.id == review.id);
    if (reviewIndex < 0 || _pendingReviewIds.contains(review.id)) return;
    final updatedReview = review.copyWith(
      rating: result.rating.toDouble(),
      review: result.review,
    );
    final previousAverage = _averageRating;
    setState(() {
      _reviews = List<ProductReviewModel>.from(_reviews)
        ..[reviewIndex] = updatedReview;
      if (_ratingCount > 0) {
        _averageRating =
            ((_averageRating * _ratingCount) - review.rating + result.rating) /
                _ratingCount;
      }
      _pendingReviewIds.add(review.id);
    });

    try {
      await _productApiService.updateProductReview(
        sanctumToken: sanctumToken,
        productId: arguments.productId,
        rating: result.rating,
        review: result.review,
      );
      await _productApiService.invalidateProductDetail(arguments.productId);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Review updated successfully')),
      );
    } on DioException catch (exception) {
      if (!mounted) return;
      setState(() {
        _reviews = List<ProductReviewModel>.from(_reviews)
          ..[reviewIndex] = review;
        _averageRating = previousAverage;
      });
      final responseData = exception.response?.data;
      final message =
          responseData is Map ? responseData['message']?.toString() : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message ?? 'Failed to update review')),
      );
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        _reviews = List<ProductReviewModel>.from(_reviews)
          ..[reviewIndex] = review;
        _averageRating = previousAverage;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.toString())),
      );
    } finally {
      if (mounted) setState(() => _pendingReviewIds.remove(review.id));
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

    final reviewIndex = _reviews.indexWhere((item) => item.id == review.id);
    if (reviewIndex < 0 || _pendingReviewIds.contains(review.id)) return;
    final previousReviews = _reviews;
    final previousAverage = _averageRating;
    final previousCount = _ratingCount;
    setState(() {
      _reviews = List<ProductReviewModel>.from(_reviews)..removeAt(reviewIndex);
      _ratingCount = previousCount > 0 ? previousCount - 1 : 0;
      _averageRating = _ratingCount == 0
          ? 0
          : ((previousAverage * previousCount) - review.rating) /
              _ratingCount.toDouble();
      _pendingReviewIds.add(review.id);
    });

    try {
      await _productApiService.deleteProductReview(
        sanctumToken: sanctumToken,
        reviewId: review.id,
      );
      await _productApiService.invalidateProductDetail(arguments.productId);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Review deleted successfully')),
      );
    } on DioException catch (exception) {
      if (!mounted) return;
      setState(() {
        _reviews = previousReviews;
        _averageRating = previousAverage;
        _ratingCount = previousCount;
      });
      final responseData = exception.response?.data;
      final message =
          responseData is Map ? responseData['message']?.toString() : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message ?? 'Failed to delete review')),
      );
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        _reviews = previousReviews;
        _averageRating = previousAverage;
        _ratingCount = previousCount;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(exception.toString())),
      );
    } finally {
      if (mounted) setState(() => _pendingReviewIds.remove(review.id));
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
    if (_isAddingToCart) return;
    if (_productDetail == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please wait for product details')),
      );
      return;
    }

    final productName = _currentProductName;
    if (productName.isEmpty) return;

    final selectedVariant = _displayVariant;
    if (_availableVariants.length > 1 && _selectedVariant == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a variant')),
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
    final variantType = selectedVariant?.type.name;
    final variantId = selectedVariant?.id;
    final existingQuantity = cartProvider.quantityFor(
      productId: arguments.productId,
      variantId: variantId,
      variantType: variantType,
      size: selectedVariant?.size.isNotEmpty == true
          ? selectedVariant!.size
          : _selectedFallbackSize,
    );
    final selectedSize = selectedVariant?.size.isNotEmpty == true
        ? selectedVariant!.size
        : _selectedFallbackSize;
    final addedLocally = cartProvider.addItem(
      productId: arguments.productId,
      productName: productName,
      price: _currentPrice,
      variantId: variantId,
      variantType: variantType,
      imageUrl: _productDetail?.primaryImageUrl ?? arguments.imageUrl,
      stock: stock,
      size: selectedSize,
    );
    if (!addedLocally) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Maximum available quantity reached')),
      );
      return;
    }

    setState(() => _isAddingToCart = true);
    try {
      final serverAdded = await _addSelectedItemToServerCart(selectedVariant);
      if (!mounted) return;

      if (!serverAdded) {
        final optimisticItem = cartProvider.matchingItem(
          productId: arguments.productId,
          variantId: variantId,
          variantType: variantType,
          size: selectedSize,
        );
        if (optimisticItem != null) {
          if (existingQuantity == 0) {
            cartProvider.remove(optimisticItem.cartKey);
          } else {
            cartProvider.decrement(optimisticItem.cartKey);
          }
        }
        return;
      }

      messenger.showSnackBar(
        const SnackBar(content: Text('Product Added To Cart')),
      );

      _authTokenStorage.readSanctumToken().then((sanctumToken) {
        if (sanctumToken == null || sanctumToken.isEmpty) return;
        cartProvider
            .syncFromServer(sanctumToken: sanctumToken)
            .catchError((_) {});
      });
    } finally {
      if (mounted) setState(() => _isAddingToCart = false);
    }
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

      await context.read<CartProvider>().enqueueServerMutation(
            () => _cartApiService.addItem(
              sanctumToken: sanctumToken,
              productId: arguments.productId,
              fashionVariantId:
                  selectedVariant?.type == ProductDetailVariantType.fashion
                      ? selectedVariant?.id
                      : null,
              otherVariantId:
                  selectedVariant?.type == ProductDetailVariantType.other
                      ? selectedVariant?.id
                      : null,
            ),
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
    final selectedVariant = _displayVariant;
    final hasVariantSelectionRequired = _availableVariants.length > 1;
    final hasFallbackSizeSelectionRequired = _availableVariants.isEmpty &&
        arguments.showSize &&
        _availableSizes.isNotEmpty;
    final isSelectionMissing =
        (hasVariantSelectionRequired && selectedVariant == null) ||
            (hasFallbackSizeSelectionRequired && _selectedFallbackSize == null);
    final isOutOfStock = _currentStock != null && _currentStock! <= 0;
    final disableAddToCart =
        _isAddingToCart || isOutOfStock || isSelectionMissing;
    final addToCartLabel = _isAddingToCart
        ? 'Adding...'
        : isOutOfStock
            ? 'Out of stock'
            : hasVariantSelectionRequired && selectedVariant == null
                ? 'Select option'
                : hasFallbackSizeSelectionRequired &&
                        _selectedFallbackSize == null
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
      bottomNavigationBar: Consumer<CartProvider>(
        builder: (context, cart, child) {
          final hasItemsInCart = cart.totalItems > 0;

          return SafeArea(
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
                      child: _isAddingToCart
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : Text(addToCartLabel),
                    ),
                  ),
                  if (hasItemsInCart) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () =>
                            Navigator.of(context).pushNamed('/cart'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryGreenColor,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('View cart'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
      body: SafeArea(
          top: false,
          child: Stack(
            children: [
              FutureBuilder<ProductDetailModel>(
                future: _productDetailFuture,
                builder: (context, snapshot) {
                  final detail = snapshot.data ?? _productDetail;
                  final isLoading =
                      snapshot.connectionState == ConnectionState.waiting;

                  if (isLoading && detail == null) {
                    return const ProductDetailLoading();
                  }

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
                    scrollController: _scrollController,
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
                    fashionOptions: detail?.fashionOptions ?? const [],
                    otherVariants: detail?.otherVariants ?? const [],
                    similarProducts: detail?.similarProducts ?? const [],
                    showSize: arguments.showSize &&
                        (detail?.variants.isEmpty ?? true),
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
                    onShareProduct: _shareProduct,
                    isMyReview: _isMyReview,
                    onEditReview: _editReview,
                    onDeleteReview: _deleteReview,
                    reviews: _reviews,
                    averageRating: _averageRating,
                    ratingCount: _ratingCount,
                    pendingReviewIds: _pendingReviewIds,
                  );
                },
              ),
              ScrollToTopButton(
                controller: _scrollController,
                bottomOffset: 12,
              ),
            ],
          )),
    );
  }
}

class _ProductDetailBody extends StatelessWidget {
  const _ProductDetailBody({
    required this.scrollController,
    required this.detail,
    required this.fallbackName,
    required this.fallbackPrice,
    required this.fallbackImageUrl,
    required this.fallbackStock,
    required this.selectedVariantKey,
    required this.onVariantSelected,
    required this.fashionVariants,
    required this.fashionOptions,
    required this.otherVariants,
    required this.similarProducts,
    required this.showSize,
    required this.availableSizes,
    required this.selectedSize,
    required this.onSizeSelected,
    required this.isLoading,
    required this.isAddingToWishlist,
    required this.isWishlisted,
    required this.onToggleWishlist,
    required this.onShareProduct,
    required this.isMyReview,
    required this.onEditReview,
    required this.onDeleteReview,
    required this.reviews,
    required this.averageRating,
    required this.ratingCount,
    required this.pendingReviewIds,
  });

  final ProductDetailModel? detail;
  final ScrollController scrollController;
  final String? fallbackName;
  final String? fallbackPrice;
  final String? fallbackImageUrl;
  final int? fallbackStock;
  final String? selectedVariantKey;
  final ValueChanged<ProductDetailVariantModel> onVariantSelected;
  final List<ProductDetailVariantModel> fashionVariants;
  final List<ProductFashionOptionModel> fashionOptions;
  final List<ProductDetailVariantModel> otherVariants;
  final List<ProductListItemModel> similarProducts;
  final bool showSize;
  final List<String> availableSizes;
  final String? selectedSize;
  final ValueChanged<String> onSizeSelected;
  final bool isLoading;
  final bool isAddingToWishlist;
  final bool isWishlisted;
  final Future<void> Function() onToggleWishlist;
  final VoidCallback onShareProduct;
  final bool Function(ProductReviewModel review) isMyReview;
  final Future<void> Function(ProductReviewModel review) onEditReview;
  final Future<void> Function(ProductReviewModel review) onDeleteReview;
  final List<ProductReviewModel> reviews;
  final double averageRating;
  final int ratingCount;
  final Set<int> pendingReviewIds;

  @override
  Widget build(BuildContext context) {
    final explicitSelectedVariant = detail?.variantByKey(selectedVariantKey);
    final displayVariant = explicitSelectedVariant ?? detail?.primaryVariant;
    final productName = detail?.productName ?? fallbackName ?? '';
    final productTitle = _productTitleWithVariant(productName, displayVariant);
    final price = displayVariant?.sellingPrice ??
        detail?.sellingPrice ??
        fallbackPrice ??
        '';
    final mrp = displayVariant?.mrp ?? '';
    final discountPercentage =
        displayVariant?.discountPercentage ?? detail?.discountPercentage ?? '';
    final images = detail?.imagesForVariant(displayVariant) ??
        const <ProductDetailImageModel>[];
    final description = detail?.productDescription ?? '';
    final size = _displaySize(
      displayVariant: displayVariant,
      detail: detail,
      selectedSize: selectedSize,
    );
    final manufactureDate = detail?.manufactureDate ?? '';
    final expiryDate = detail?.expiryDate ?? '';
    final hasMultipleVariants =
        fashionVariants.length + otherVariants.length > 1;
    final stock = hasMultipleVariants && explicitSelectedVariant == null
        ? null
        : displayVariant?.stock ?? detail?.stock ?? fallbackStock;

    return ListView(
      controller: scrollController,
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
                    Positioned.fill(
                      child: _ProductImageGallery(
                        key: ValueKey(displayVariant?.key ?? 'product'),
                        images: images,
                        fallbackImageUrl: fallbackImageUrl,
                      ),
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Material(
                            color: Colors.white,
                            shape: const CircleBorder(),
                            elevation: 2,
                            child: IconButton(
                              tooltip: 'Share product',
                              onPressed: onShareProduct,
                              iconSize: 18,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints.tightFor(
                                height: 36,
                                width: 36,
                              ),
                              icon: const Icon(
                                Icons.share_outlined,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: Colors.white,
                            shape: const CircleBorder(),
                            elevation: 2,
                            child: IconButton(
                              tooltip: isWishlisted
                                  ? 'Remove from wishlist'
                                  : 'Add to wishlist',
                              onPressed:
                                  isAddingToWishlist ? null : onToggleWishlist,
                              iconSize: 18,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints.tightFor(
                                height: 36,
                                width: 36,
                              ),
                              icon: isAddingToWishlist
                                  ? const AppInlineLoader(size: 16)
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
                        ],
                      ),
                    ),
                    if (isLoading)
                      const Positioned(
                        left: 0,
                        bottom: 0,
                        child: AppInlineLoader(size: 20),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                productTitle.isEmpty ? 'Product' : productTitle,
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
                  stock <= 0
                      ? 'Out of stock'
                      : stock <= 5
                          ? 'Only $stock left in stock'
                          : 'In stock',
                  style: TextStyle(
                    color: stock <= 0
                        ? Colors.red
                        : stock <= 5
                            ? Colors.orange.shade800
                            : AppColors.primaryGreenColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (fashionVariants.isNotEmpty)
                _FashionVariantSelector(
                  variants: fashionVariants,
                  options: fashionOptions,
                  selectedVariantKey: selectedVariantKey,
                  onVariantSelected: onVariantSelected,
                )
              else if (otherVariants.isNotEmpty)
                _VariantSelector(
                  title: 'Select variant',
                  variants: otherVariants,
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
              if (size.isNotEmpty) ...[
                Text(
                  'Size: $size',
                  style: const TextStyle(
                    height: 1.4,
                    color: Colors.black87,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              _ProductDescriptionCard(
                description: description,
              ),
              if (reviews.isNotEmpty) ...[
                const SizedBox(height: 20),
                _ReviewsSection(
                  reviews: reviews,
                  isMyReview: isMyReview,
                  onEditReview: onEditReview,
                  onDeleteReview: onDeleteReview,
                  pendingReviewIds: pendingReviewIds,
                ),
              ],
              if (similarProducts.isNotEmpty) ...[
                const SizedBox(height: 20),
                _SimilarProductsSection(products: similarProducts),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ReviewsSection extends StatefulWidget {
  const _ReviewsSection({
    required this.reviews,
    required this.isMyReview,
    required this.onEditReview,
    required this.onDeleteReview,
    required this.pendingReviewIds,
  });

  final List<ProductReviewModel> reviews;
  final bool Function(ProductReviewModel review) isMyReview;
  final Future<void> Function(ProductReviewModel review) onEditReview;
  final Future<void> Function(ProductReviewModel review) onDeleteReview;
  final Set<int> pendingReviewIds;

  @override
  State<_ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends State<_ReviewsSection> {
  static const int _collapsedReviewCount = 2;
  bool _showAllReviews = false;

  @override
  Widget build(BuildContext context) {
    final reviews = widget.reviews;
    final hasMoreReviews = reviews.length > _collapsedReviewCount;
    final visibleReviews = _showAllReviews || !hasMoreReviews
        ? reviews
        : reviews.take(_collapsedReviewCount).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
          itemCount: visibleReviews.length,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final review = visibleReviews[index];
            return _ReviewCard(
              review: review,
              canEdit: widget.isMyReview(review),
              isPending: widget.pendingReviewIds.contains(review.id),
              onEdit: () => widget.onEditReview(review),
              onDelete: () => widget.onDeleteReview(review),
            );
          },
        ),
        if (hasMoreReviews) ...[
          const SizedBox(height: 10),
          TextButton(
            onPressed: () {
              setState(() {
                _showAllReviews = !_showAllReviews;
              });
            },
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primaryColor,
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(_showAllReviews ? 'View less' : 'View more'),
          ),
        ],
      ],
    );
  }
}

class _SimilarProductsSection extends StatelessWidget {
  const _SimilarProductsSection({required this.products});

  final List<ProductListItemModel> products;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        const gridSpacing = 8.0;
        final cardWidth = (availableWidth - gridSpacing) / 2;
        final imageHeight = cardWidth / 1.05;
        final childAspectRatio = cardWidth / (imageHeight + 76.0);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Similar Products',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: products.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: gridSpacing,
                crossAxisSpacing: gridSpacing,
                childAspectRatio: childAspectRatio,
              ),
              itemBuilder: (context, index) {
                return ProductCard(
                  product: products[index],
                  compact: true,
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _ProductDescriptionCard extends StatefulWidget {
  const _ProductDescriptionCard({required this.description});

  final String description;

  @override
  State<_ProductDescriptionCard> createState() =>
      _ProductDescriptionCardState();
}

class _ProductDescriptionCardState extends State<_ProductDescriptionCard>
    with SingleTickerProviderStateMixin {
  static const int _collapsedLines = 4;

  bool _isExpanded = false;

  @override
  void didUpdateWidget(covariant _ProductDescriptionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.description != widget.description) {
      _isExpanded = false;
    }
  }

  bool _exceedsCollapsedLines({
    required BuildContext context,
    required BoxConstraints constraints,
    required String text,
    required TextStyle style,
  }) {
    if (text.isEmpty || constraints.maxWidth <= 0) return false;

    final textPainter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: _collapsedLines,
      textDirection: Directionality.of(context),
    )..layout(maxWidth: constraints.maxWidth);

    return textPainter.didExceedMaxLines;
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.description.trim();
    final displayText = text.isEmpty ? 'Description unavailable' : text;
    final textStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
              height: 1.45,
              color: Colors.black87,
            ) ??
        const TextStyle(
          height: 1.45,
          color: Colors.black87,
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final hasToggle = _exceedsCollapsedLines(
            context: context,
            constraints: constraints,
            text: displayText,
            style: textStyle,
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                alignment: Alignment.topCenter,
                child: Text(
                  displayText,
                  maxLines: hasToggle && !_isExpanded ? _collapsedLines : null,
                  overflow: hasToggle && !_isExpanded
                      ? TextOverflow.ellipsis
                      : TextOverflow.visible,
                  style: textStyle,
                ),
              ),
              if (hasToggle) ...[
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () {
                    setState(() {
                      _isExpanded = !_isExpanded;
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      _isExpanded ? 'View details less' : 'View details more',
                      style: const TextStyle(
                        color: AppColors.primaryGreenColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _FashionVariantSelector extends StatelessWidget {
  const _FashionVariantSelector({
    required this.variants,
    required this.options,
    required this.selectedVariantKey,
    required this.onVariantSelected,
  });

  final List<ProductDetailVariantModel> variants;
  final List<ProductFashionOptionModel> options;
  final String? selectedVariantKey;
  final ValueChanged<ProductDetailVariantModel> onVariantSelected;

  @override
  Widget build(BuildContext context) {
    ProductDetailVariantModel? selected;
    for (final variant in variants) {
      if (variant.key == selectedVariantKey) {
        selected = variant;
        break;
      }
    }
    selected ??= variants.isEmpty ? null : variants.first;

    if (options.isNotEmpty) {
      ProductFashionOptionModel? selectedOption;
      for (final option in options) {
        if (option.sizes.any((size) => size.fashionVariantId == selected?.id)) {
          selectedOption = option;
          break;
        }
      }
      selectedOption ??= options.first;

      return _VariantSection(
        children: [
          _VariantOptionGroup(
            title: 'Colour',
            children: [
              for (final option in options)
                _VariantOptionChip(
                  label: option.colour,
                  selected: _sameOption(selectedOption.colour, option.colour),
                  onTap: () {
                    final match = _variantById(
                      option.sizes.first.fashionVariantId,
                    );
                    if (match != null) onVariantSelected(match);
                  },
                ),
            ],
          ),
          _VariantOptionGroup(
            title: 'Size',
            children: [
              for (final sizeOption in selectedOption.sizes)
                _VariantOptionChip(
                  label: sizeOption.size,
                  selected: selected?.id == sizeOption.fashionVariantId,
                  onTap: () {
                    final match = _variantById(sizeOption.fashionVariantId);
                    if (match != null) onVariantSelected(match);
                  },
                ),
            ],
          ),
        ],
      );
    }

    final colors = _uniqueValues(variants.map((variant) => variant.color));
    final sizesForColor = variants
        .where((variant) =>
            colors.length <= 1 ||
            _sameOption(variant.color, selected?.color ?? ''))
        .map((variant) => variant.size);
    final sizes = _uniqueValues(sizesForColor);

    if (colors.length <= 1 && sizes.length <= 1) {
      return _VariantSelector(
        title: 'Select variant',
        variants: variants,
        selectedVariantKey: selectedVariantKey,
        onVariantSelected: onVariantSelected,
      );
    }

    return _VariantSection(
      children: [
        if (colors.length > 1)
          _VariantOptionGroup(
            title: 'Select color',
            children: [
              for (final color in colors)
                _VariantOptionChip(
                  label: color,
                  selected: _sameOption(selected?.color ?? '', color),
                  onTap: () {
                    final match = _matchVariant(
                      color: color,
                      size: selected?.size ?? '',
                    );
                    if (match != null) onVariantSelected(match);
                  },
                ),
            ],
          ),
        if (sizes.length > 1)
          _VariantOptionGroup(
            title: 'Select size',
            children: [
              for (final size in sizes)
                _VariantOptionChip(
                  label: size,
                  selected: _sameOption(selected?.size ?? '', size),
                  onTap: () {
                    final match = _matchVariant(
                      color: selected?.color ?? '',
                      size: size,
                    );
                    if (match != null) onVariantSelected(match);
                  },
                ),
            ],
          ),
      ],
    );
  }

  ProductDetailVariantModel? _matchVariant({
    required String color,
    required String size,
  }) {
    for (final variant in variants) {
      final colorMatches =
          color.trim().isEmpty || _sameOption(variant.color, color);
      final sizeMatches =
          size.trim().isEmpty || _sameOption(variant.size, size);
      if (colorMatches && sizeMatches) return variant;
    }

    for (final variant in variants) {
      if (color.trim().isEmpty || _sameOption(variant.color, color)) {
        return variant;
      }
    }

    return variants.isEmpty ? null : variants.first;
  }

  ProductDetailVariantModel? _variantById(int id) {
    for (final variant in variants) {
      if (variant.id == id) return variant;
    }

    return null;
  }
}

List<String> _uniqueValues(Iterable<String> values) {
  final unique = <String>[];
  final seen = <String>{};

  for (final value in values) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) continue;
    if (seen.add(trimmed.toLowerCase())) {
      unique.add(trimmed);
    }
  }

  return unique;
}

bool _sameOption(String left, String right) {
  return left.trim().toLowerCase() == right.trim().toLowerCase();
}

class _VariantSection extends StatelessWidget {
  const _VariantSection({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var index = 0; index < children.length; index++) ...[
            if (index > 0) const SizedBox(height: 14),
            children[index],
          ],
        ],
      ),
    );
  }
}

class _VariantOptionGroup extends StatelessWidget {
  const _VariantOptionGroup({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: children,
        ),
      ],
    );
  }
}

class _VariantOptionChip extends StatelessWidget {
  const _VariantOptionChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground =
        selected ? AppColors.primaryGreenColor : Colors.grey.shade800;
    final background =
        selected ? AppColors.primaryGreenColor.withValues(alpha: 0.12) : Colors.white;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color:
                selected ? AppColors.primaryGreenColor : Colors.grey.shade300,
            width: selected ? 1.3 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primaryGreenColor.withValues(alpha: 0.12),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 8,
              width: 8,
              decoration: BoxDecoration(
                color:
                    selected ? AppColors.primaryGreenColor : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? AppColors.primaryGreenColor
                      : Colors.grey.shade400,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: foreground,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VariantSelector extends StatelessWidget {
  const _VariantSelector({
    required this.title,
    required this.variants,
    required this.selectedVariantKey,
    required this.onVariantSelected,
  });

  final String title;
  final List<ProductDetailVariantModel> variants;
  final String? selectedVariantKey;
  final ValueChanged<ProductDetailVariantModel> onVariantSelected;

  @override
  Widget build(BuildContext context) {
    return _VariantSection(
      children: [
        _VariantOptionGroup(
          title: title,
          children: [
            for (final variant in variants)
              _VariantOptionChip(
                label: variant.label,
                selected: selectedVariantKey == variant.key,
                onTap: () => onVariantSelected(variant),
              ),
          ],
        ),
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
    return _VariantSection(
      children: [
        _VariantOptionGroup(
          title: 'Select size',
          children: [
            for (final size in availableSizes)
              _VariantOptionChip(
                label: size,
                selected: selectedSize == size,
                onTap: () => onSizeSelected(size),
              ),
          ],
        ),
      ],
    );
  }
}

class _ProductImageGallery extends StatefulWidget {
  const _ProductImageGallery({
    super.key,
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
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: PageView.builder(
                controller: _pageController,
                itemCount: imageUrls.length,
                onPageChanged: (index) {
                  setState(() {
                    _selectedIndex = index;
                  });
                },
                itemBuilder: (context, index) {
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: _ProductDetailImage(
                      key: ValueKey(imageUrls[index]),
                      imageUrl: imageUrls[index],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        if (imageUrls.length > 1) ...[
          const SizedBox(height: 10),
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
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 7,
                  width: index == _selectedIndex ? 20 : 7,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: index == _selectedIndex
                        ? AppColors.primaryGreenColor
                        : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(8),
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
  const _ProductDetailImage({
    super.key,
    required this.imageUrl,
  });

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: CachedProductImage(
          imageUrl: imageUrl,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.contain,
          placeholder: const AppLoadingBox(
            width: double.infinity,
            height: double.infinity,
            radius: 12,
          ),
          errorWidget: const Center(
            child: Icon(Icons.image_not_supported_outlined,
                color: Colors.grey, size: 54),
          ),
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.review,
    required this.canEdit,
    required this.isPending,
    required this.onEdit,
    required this.onDelete,
  });

  final ProductReviewModel review;
  final bool canEdit;
  final bool isPending;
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
                  if (isPending)
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else if (canEdit) ...[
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

String _productTitleWithVariant(
  String productName,
  ProductDetailVariantModel? variant,
) {
  final name = productName.trim();
  final variantLabel = variant?.label.trim() ?? '';
  if (variantLabel.isEmpty || variantLabel == 'Default') return name;
  if (name.toLowerCase().contains('(${variantLabel.toLowerCase()})')) {
    return name;
  }

  return name.isEmpty ? variantLabel : '$name ($variantLabel)';
}

String _displaySize({
  required ProductDetailVariantModel? displayVariant,
  required ProductDetailModel? detail,
  required String? selectedSize,
}) {
  final variantSize = displayVariant?.size.trim() ?? '';
  if (variantSize.isNotEmpty) return variantSize;

  final selected = selectedSize?.trim() ?? '';
  if (selected.isNotEmpty) return selected;

  return detail?.size.trim() ?? '';
}
