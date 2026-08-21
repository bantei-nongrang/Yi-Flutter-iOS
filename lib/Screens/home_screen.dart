import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/front_page_product_api_service.dart';
import 'package:yi_app/navigation_observer.dart';
import '../UI/Widgets/Organisms/category_with_products.dart';
import '../UI/Widgets/Organisms/home_screen_app_bar.dart';
import '../UI/Widgets/Organisms/home_screen_category_builder.dart';
import '../UI/Widgets/Organisms/home_screen_search_bar.dart';
import '../UI/Widgets/Organisms/home_screen_carousel.dart';
import '../UI/Widgets/Organisms/home_screen_floating_action_button_widget.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with RouteAware {
  int _selectedIndex = 0;
  final _frontPageProductApiService = FrontPageProductApiService();
  final _authTokenStorage = AuthTokenStorage();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
            icon: Icon(Icons.shopping_cart_outlined),
            activeIcon: Icon(Icons.shopping_cart),
            label: 'Cart',
          ),
        ],
      ),
      primary: true,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          const HomeScreenAppBar(),
          const HomeScreenSearchBar(),
          const HomeScreenCarousel(),
          const SliverToBoxAdapter(
            child: SizedBox(
              height: 5,
            ),
          ),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(8.0),
              child: Text(
                'Categories',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 25,
                ),
              ),
            ),
          ),
          const HomeScreenCateogoryWidget(),
          CatgorywithProducts(
            title: 'Groceries',
            fetchProducts: _frontPageProductApiService.fetchGroceryProducts,
          ),
          CatgorywithProducts(
            title: 'Featured Products',
            fetchProducts: _frontPageProductApiService.fetchFrontPageProducts,
          ),
          CatgorywithProducts(
            title: 'Top Picks',
            fetchProducts: _frontPageProductApiService.fetchTopPickProducts,
          ),
          CatgorywithProducts(
            title: 'New Arrivals',
            fetchProducts: _frontPageProductApiService.fetchNewArrivalProducts,
          ),
          CatgorywithProducts(
            title: 'Special Offers',
            fetchProducts:
                _frontPageProductApiService.fetchSpecialOfferProducts,
          ),
          const SliverToBoxAdapter(
            child: SizedBox(
              height: 24,
            ),
          ),
        ],
      ),
    );
  }
}
