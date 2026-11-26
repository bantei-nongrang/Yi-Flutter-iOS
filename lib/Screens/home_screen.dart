import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/front_page_product_api_service.dart';
import 'package:yi_app/app_colors.dart';
import 'package:yi_app/navigation_observer.dart';
import '../UI/Widgets/Atoms/cart_badge_icon.dart';
import '../UI/Widgets/Organisms/category_with_products.dart';
import '../UI/Widgets/Organisms/home_screen_app_bar.dart';
import '../UI/Widgets/Organisms/home_screen_category_builder.dart';
import '../UI/Widgets/Organisms/home_screen_search_bar.dart';
import '../UI/Widgets/Organisms/home_screen_carousel.dart';
import '../UI/Widgets/Organisms/home_screen_floating_action_button_widget.dart';
import '../UI/Widgets/Organisms/home_screen_sections.dart';
import '../UI/Widgets/Atoms/scroll_to_top_button.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with RouteAware {
  int _selectedIndex = 0;
  int _refreshVersion = 0;
  final _frontPageProductApiService = FrontPageProductApiService();
  final _authTokenStorage = AuthTokenStorage();
  final ScrollController _scrollController = ScrollController();
  bool _isRouteSubscribed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncCartState();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isRouteSubscribed) return;

    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      routeObserver.subscribe(this, route);
      _isRouteSubscribed = true;
    }
  }

  @override
  void dispose() {
    if (_isRouteSubscribed) {
      routeObserver.unsubscribe(this);
    }
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didPopNext() {
    _syncCartState();
  }

  Future<void> _syncCartState() async {
    final sanctumToken = await _authTokenStorage.readSanctumToken();
    if (sanctumToken == null || sanctumToken.isEmpty || !mounted) return;

    try {
      await context.read<CartProvider>().syncFromServer(
            sanctumToken: sanctumToken,
          );
    } catch (_) {
      // Keep the local cart state if server sync fails.
    }
  }

  void _onNavTap(int index) {
    setState(() {
      _selectedIndex = index;
    });

    switch (index) {
      case 0:
        break;
      case 1:
        _showCategorySheet();
        break;
      case 2:
        Navigator.of(context).pushNamed('/wishlist');
        break;
      case 3:
        Navigator.of(context).pushNamed('/cart');
        break;
    }
  }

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

  Future<void> _refreshHome() async {
    setState(() {
      _refreshVersion++;
    });
    await _syncCartState();
    await Future<void>.delayed(const Duration(milliseconds: 450));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        SystemNavigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.white,
          toolbarHeight: 3,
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
        primary: true,
        body: Stack(
          children: [
            RefreshIndicator(
              onRefresh: _refreshHome,
              color: Colors.black,
              backgroundColor: Colors.white,
              strokeWidth: 2.4,
              displacement: 44,
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
              const HomeScreenAppBar(),
              const HomeScreenSearchBar(),
              HomeScreenCarousel(
                key: ValueKey('carousel-$_refreshVersion'),
              ),
              const SliverToBoxAdapter(
                child: SizedBox(height: 5),
              ),
              HomeScreenCateogoryWidget(
                key: ValueKey('categories-$_refreshVersion'),
                maxItems: 8,
                showHeader: true,
                onSeeAll: () => Navigator.of(context).pushNamed('/categories'),
              ),
              CatgorywithProducts(
                key: ValueKey('groceries-$_refreshVersion'),
                title: 'Groceries',
                maxProducts: 8,
                fetchProducts: () => _frontPageProductApiService
                    // Request one extra item as a look-ahead for APIs that
                    // return `data` without Laravel's `meta.total`.
                    .fetchGroceryProductsPage(perPage: 9),
                onViewAll: () =>
                    Navigator.of(context).pushNamed('/groceries'),
              ),
              HomeScreenSections(
                key: ValueKey('sections-$_refreshVersion'),
              ),
              const SliverToBoxAdapter(
                child: _HomeScreenFooter(),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: MediaQuery.paddingOf(context).bottom + 24,
                ),
              ),
                ],
              ),
            ),
            ScrollToTopButton(controller: _scrollController),
          ],
        ),
      ),
    );
  }
}

class _HomeScreenFooter extends StatelessWidget {
  const _HomeScreenFooter();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 28, 12, 34),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
        decoration: BoxDecoration(
          color: AppColors.greyWhiteColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xffE8EDF5)),
        ),
        child: Column(
          children: [
            Container(
              height: 44,
              width: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x12000000),
                    blurRadius: 12,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: const Text(
                'Yï',
                style: TextStyle(
                  color: Colors.black,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Everything you need, a little easier.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.black87,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            const Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                _FooterChip(
                  icon: Icons.local_shipping_outlined,
                  label: 'Fast delivery',
                ),
                _FooterChip(
                  icon: Icons.verified_outlined,
                  label: 'Fresh picks',
                ),
                _FooterChip(
                  icon: Icons.lock_outline,
                  label: 'Secure checkout',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FooterChip extends StatelessWidget {
  const _FooterChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xffE1E7F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 15,
            color: Colors.black54,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
