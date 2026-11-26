import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yi_app/Models/product_detail_arguments.dart';
import 'package:yi_app/Models/wishlist_item_model.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/wishlist_api_service.dart';
import 'package:yi_app/app_colors.dart';
import 'package:yi_app/navigation_observer.dart';
import 'package:yi_app/UI/Widgets/Atoms/app_loading.dart';
import 'package:yi_app/UI/Widgets/Atoms/cart_badge_icon.dart';
import 'package:yi_app/UI/Widgets/Atoms/add_to_cart_button.dart';
import 'package:yi_app/UI/Widgets/Atoms/cached_product_image.dart';
import 'package:yi_app/UI/Widgets/Atoms/product_rating_badge.dart';
import 'package:yi_app/UI/Widgets/Atoms/scroll_to_top_button.dart';
import 'package:yi_app/UI/Widgets/Organisms/home_screen_floating_action_button_widget.dart';

class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> with RouteAware {
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  final WishlistApiService _wishlistApiService = WishlistApiService();
  late Future<List<WishlistItemModel>> _wishlistFuture;
  PageRoute<dynamic>? _observedRoute;
  int _selectedIndex = 2;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _wishlistFuture = _fetchWishlist();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic> && route != _observedRoute) {
      if (_observedRoute != null) {
        routeObserver.unsubscribe(this);
      }
      _observedRoute = route;
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _scrollController.dispose();
    super.dispose();
  }

  /// Refresh data after returning from another screen (for example, Cart
  /// Review), while FutureBuilder keeps the already rendered wishlist visible.
  @override
  void didPopNext() {
    _refreshWishlist();
  }

  Future<List<WishlistItemModel>> _fetchWishlist() async {
    final sanctumToken = await _authTokenStorage.readSanctumToken();
    if (sanctumToken == null || sanctumToken.isEmpty) {
      throw StateError('Please login to view wishlist');
    }

    return _wishlistApiService.fetchWishlist(sanctumToken: sanctumToken);
  }

  void _refreshWishlist() {
    setState(() {
      _wishlistFuture = _fetchWishlist();
    });
  }

  void _retry() => _refreshWishlist();

  void _showCategorySheet() {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      enableDrag: true,
      showDragHandle: true,
      isScrollControlled: true,
      elevation: 10,
      builder: (BuildContext context) {
        return const FloatingActionButtonWidget();
      },
    );
  }

  void _onNavTap(int index) {
    setState(() {
      _selectedIndex = index;
    });

    switch (index) {
      case 0:
        Navigator.of(context).pushNamed('/home');
        break;
      case 1:
        _showCategorySheet();
        break;
      case 2:
        _refreshWishlist();
        break;
      case 3:
        Navigator.of(context).pushNamed('/cart');
        break;
    }
  }

  Future<void> _removeWishlistItem(int wishlistId) async {
    try {
      final sanctumToken = await _authTokenStorage.readSanctumToken();
      if (sanctumToken == null || sanctumToken.isEmpty) {
        throw StateError('Please login to update wishlist');
      }

      await _wishlistApiService.removeFromWishlist(
        sanctumToken: sanctumToken,
        wishlistId: wishlistId,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Removed from wishlist')),
      );
      _refreshWishlist();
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
    }
  }

  void _openWishlistItem(WishlistItemModel item) {
    if (item.productId <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product details are unavailable')),
      );
      return;
    }

    Navigator.of(context).pushNamed(
      '/product/detail',
      arguments: ProductDetailArguments(
        productId: item.productId,
        productName: item.productName,
        price: item.sellingPrice,
        imageUrl: item.imageUrl,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      appBar: AppBar(
        title: const Text('Wishlist'),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onNavTap,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Colors.black,
        unselectedItemColor: Colors.black54,
        showUnselectedLabels: true,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.category_outlined),
            activeIcon: Icon(Icons.category),
            label: 'Category',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.favorite_border),
            activeIcon: Icon(Icons.favorite),
            label: 'Wishlist',
          ),
          BottomNavigationBarItem(
            icon: CartBadgeIcon(
              icon: Icons.shopping_cart_outlined,
              iconColor: Colors.black54,
            ),
            activeIcon: CartBadgeIcon(
              icon: Icons.shopping_cart,
              iconColor: Colors.black,
            ),
            label: 'Cart',
          ),
        ],
      ),
      body: Stack(
        children: [
          FutureBuilder<List<WishlistItemModel>>(
            future: _wishlistFuture,
            builder: (context, snapshot) {
              // A refresh keeps existing products on screen, avoiding a loading
              // flash whenever users return to the Wishlist tab.
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const AppListLoading();
              }

              if (snapshot.hasError && !snapshot.hasData) {
                final message = snapshot.error is DioException
                    ? 'Failed to load wishlist'
                    : snapshot.error.toString();

                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          message,
                          textAlign: TextAlign.center,
                        ),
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

              final items = snapshot.data ?? [];
              if (items.isEmpty) {
                return const _EmptyWishlistState();
              }

              return ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 80),
                physics: const BouncingScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  return _WishlistItemCard(
                    item: items[index],
                    onRemove: () =>
                        _removeWishlistItem(items[index].wishlistId),
                    onTap: () => _openWishlistItem(items[index]),
                  );
                },
              );
            },
          ),
          ScrollToTopButton(controller: _scrollController),
        ],
      ),
    );
  }
}

class _EmptyWishlistState extends StatelessWidget {
  const _EmptyWishlistState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 96,
              width: 96,
              decoration: BoxDecoration(
                color: AppColors.redAccentColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.favorite_border_rounded,
                size: 48,
                color: AppColors.redAccentColor,
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Your wishlist is empty',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Found something you love? Tap the heart to save it here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                fontWeight: FontWeight.w500,
                color: Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WishlistItemCard extends StatelessWidget {
  const _WishlistItemCard({
    required this.item,
    required this.onRemove,
    required this.onTap,
  });

  final WishlistItemModel item;
  final VoidCallback onRemove;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 1,
      shadowColor: const Color(0x14000000),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xffE8ECEF)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: const BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Color(0x0D000000),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 80,
                height: 80,
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: _WishlistItemImage(imageUrl: item.imageUrl),
                    ),
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: ProductRatingBadge(rating: item.averageRating),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                            child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.productName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                height: 1.2,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (item.brandName.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                item.brandName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xff6B7280),
                                ),
                              ),
                            ],
                          ],
                        )),
                        IconButton(
                          onPressed: onRemove,
                          tooltip: 'Remove from wishlist',
                          constraints:
                              const BoxConstraints(minWidth: 48, minHeight: 48),
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.favorite,
                              size: 20, color: AppColors.redAccentColor),
                        ),
                      ],
                    ),
                    if (item.sellingPrice.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '₹${item.sellingPrice}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    if (item.productId > 0)
                      Align(
                        alignment: Alignment.centerRight,
                        child: SizedBox(
                          width: 100,
                          height: 36,
                          child: FittedBox(
                            fit: BoxFit.contain,
                            alignment: Alignment.centerRight,
                            child: buildAddToCartButton(
                              productId: item.productId,
                              productName: item.productName,
                              price: item.sellingPrice,
                              imageUrl: item.imageUrl,
                              compact: true,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WishlistItemImage extends StatelessWidget {
  const _WishlistItemImage({required this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return const SizedBox(
        height: 80,
        width: 80,
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Colors.grey,
        ),
      );
    }

    return CachedProductImage(
      imageUrl: url,
      height: 80,
      width: 80,
      memCacheWidth: 160,
      memCacheHeight: 160,
      fit: BoxFit.contain,
      errorWidget: const SizedBox(
        height: 80,
        width: 80,
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Colors.grey,
        ),
      ),
    );
  }
}
