import 'package:flutter/material.dart';
import 'package:yi_app/Models/cart_checkout_arguments.dart';
import 'package:yi_app/Models/cart_screen_arguments.dart';
import 'package:yi_app/Models/product_detail_arguments.dart';
import 'package:yi_app/Models/products_route_arguments.dart';
import 'package:yi_app/Models/user_address.dart';
import 'package:yi_app/Screens/Auth/login_screen.dart';
import 'package:yi_app/Screens/Auth/name_entry_screen.dart';
import 'package:yi_app/Screens/Auth/otp_verification_screen.dart';
import 'package:yi_app/Screens/app_about_screen.dart';
import 'package:yi_app/Screens/app_info_screen.dart';
import 'package:yi_app/Screens/all_categories_screen.dart';
import 'package:yi_app/Screens/cart_gift_screen.dart';
import 'package:yi_app/Screens/coupons_screeen.dart';
import 'package:yi_app/Screens/error_screen.dart';
import 'package:yi_app/Screens/home_screen.dart';
import 'package:yi_app/Screens/help_support_screen.dart';
import 'package:yi_app/Screens/grocery_products_screen.dart';
import 'package:yi_app/Screens/order_confirmation_screen.dart';
import 'package:yi_app/Screens/order_summary_screen.dart';
import 'package:yi_app/Screens/order_tracking_screen.dart';
import 'package:yi_app/Screens/pdf_view_screen.dart';
import 'package:yi_app/Screens/cart_review_screen.dart';
import 'package:yi_app/Screens/cart_payment_screen.dart';
import 'package:yi_app/Screens/product_detail_screen.dart';
import 'package:yi_app/Screens/product_search_screen.dart';
import 'package:yi_app/Screens/products_screen.dart';
import 'package:yi_app/Screens/profile_screen.dart';
import 'package:yi_app/Screens/user_address_screen.dart';
import 'package:yi_app/Screens/user_cart_screen.dart';
import 'package:yi_app/Screens/user_orders_screen.dart';
import 'package:yi_app/Screens/wishlist_screen.dart';

import 'constants.dart';

class AppRouter {
  static Route<dynamic>? generateRoute(RouteSettings settings) {
    final deepLinkProductId = _productIdFromDeepLink(settings.name);
    if (deepLinkProductId != null) {
      return ScalePageRoute(
        builder: (_) => ProductDetailScreen(
          arguments: ProductDetailArguments(productId: deepLinkProductId),
        ),
        animationDirection: AnimationDirection.rightToLeft,
      );
    }

    switch (settings.name) {
      case '/':
      case '/login':
        return ScalePageRoute(
          builder: (_) => const LoginScreen(),
          animationDirection: AnimationDirection.none,
        );
      case '/otp/verify':
        return ScalePageRoute(
          builder: (_) => OTPVerificationScreen(
            data: settings.arguments,
          ),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/profile/name':
        return ScalePageRoute(
          builder: (_) => NameEntryScreen(
            data: settings.arguments,
          ),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/home':
        return ScalePageRoute(
          builder: (_) => const HomeScreen(),
          animationDirection: AnimationDirection.none,
        );
      case '/categories':
        return ScalePageRoute(
          builder: (_) => const AllCategoriesScreen(),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/groceries':
        return ScalePageRoute(
          builder: (_) => const GroceryProductsScreen(),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/products':
        final arguments = settings.arguments;
        final productArguments = arguments is ProductsRouteArguments
            ? arguments
            : ProductsRouteArguments(
                categoryId: 0,
                categoryName: arguments.toString(),
              );
        return ScalePageRoute(
          builder: (_) => ProductsScreen(
            categoryId: productArguments.categoryId,
            categoryName: productArguments.categoryName,
            initialSubCategoryId: productArguments.initialSubCategoryId,
          ),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/search':
        final arguments = settings.arguments;
        final initialQuery = arguments is String ? arguments : '';
        return ScalePageRoute(
          builder: (_) => ProductSearchScreen(initialQuery: initialQuery),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/product/detail':
        final arguments = settings.arguments;
        if (arguments is ProductDetailArguments) {
          return ScalePageRoute(
            builder: (_) => ProductDetailScreen(arguments: arguments),
            animationDirection: AnimationDirection.rightToLeft,
          );
        }
        return MaterialPageRoute(
          builder: (_) => const ErrorScreem(),
        );
      case '/coupons':
        return ScalePageRoute(
          builder: (_) => const CouponsSelectionScreen(),
          animationDirection: AnimationDirection.rightToLeft,
        );

      case "/cart/gift":
        return ScalePageRoute(
          builder: (_) => const CartGiftScreen(),
        );
      case "/cart":
        final arguments = settings.arguments;
        final cartArguments = arguments is CartScreenArguments
            ? arguments
            : const CartScreenArguments();
        return ScalePageRoute(
          builder: (_) => CartScreen(arguments: cartArguments),
        );
      case "/cart/review":
        final arguments = settings.arguments;
        if (arguments is CartCheckoutArguments) {
          return ScalePageRoute(
            builder: (_) => CartReviewScreen(arguments: arguments),
            animationDirection: AnimationDirection.rightToLeft,
          );
        }
        return MaterialPageRoute(
          builder: (_) => const ErrorScreem(),
        );
      case "/cart/payment":
        final arguments = settings.arguments;
        if (arguments is CartCheckoutArguments) {
          return ScalePageRoute(
            builder: (_) => CartPaymentScreen(arguments: arguments),
            animationDirection: AnimationDirection.rightToLeft,
          );
        }
        return MaterialPageRoute(
          builder: (_) => const ErrorScreem(),
        );
      case "/wishlist":
        return ScalePageRoute(
          builder: (_) => const WishlistScreen(),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case "/orders":
        final arguments = settings.arguments;
        return ScalePageRoute(
          builder: (_) => OrdersScreen(arguments: arguments),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case "/order":
        return ScalePageRoute(
          builder: (_) => OrderSummaryScreen(arguments: settings.arguments),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case "/order/track":
        return ScalePageRoute(
          builder: (_) => OrderTrackingScreen(arguments: settings.arguments),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case "/order/invoice":
        final arguments = settings.arguments;
        final filePath = arguments is Map
            ? (arguments['file_path'] ?? arguments['filePath'])?.toString()
            : arguments is String
                ? arguments
                : null;
        return ScalePageRoute(
          builder: (_) => ViewOrderInvoiceScreen(filePath: filePath),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case "/order/confirm":
        return ScalePageRoute(
          builder: (_) => OrderConfirmationScreen(
            arguments: settings.arguments,
          ),
        );

      case '/profile':
        return ScalePageRoute(
          builder: (_) => const ProfileScreen(),
        );
      case '/user/address':
        return ScalePageRoute(
          builder: (_) => UserAddressScreen(
            initialAddress: settings.arguments is UserAddress
                ? settings.arguments as UserAddress
                : null,
          ),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/app/about':
        return ScalePageRoute(
          builder: (_) => const AppAboutScreen(),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/app/terms':
        return ScalePageRoute(
          builder: (_) => const AppInfoScreen(
            title: 'Terms and Conditions',
            heading: 'Terms and Conditions',
            content: termsAndConditionsContent,
          ),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/app/faq':
        return ScalePageRoute(
          builder: (_) => const AppInfoScreen(
            title: 'FAQ',
            heading: 'FAQ',
            content: faqContent,
          ),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/app/return-policy':
        return ScalePageRoute(
          builder: (_) => const AppInfoScreen(
            title: 'Return Policy',
            heading: 'Return Policy- 24 Hour Return Policy',
            content: returnPolicyContent,
          ),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/app/help-support':
        return ScalePageRoute(
          builder: (_) => const HelpSupportScreen(),
          animationDirection: AnimationDirection.rightToLeft,
        );
      default:
        return MaterialPageRoute(
          builder: (_) => const ErrorScreem(),
        );
    }
  }

  static int? _productIdFromDeepLink(String? routeName) {
    if (routeName == null || routeName.isEmpty) return null;

    final uri = Uri.tryParse(routeName);
    if (uri == null) return null;

    final isProductDetailRoute =
        uri.path == '/product/detail' || uri.path == '/detail';
    final isYiProductLink = uri.scheme == 'yi' && uri.host == 'product';
    final isInternalProductRoute =
        uri.scheme.isEmpty && uri.path == '/product/detail';

    if (!isProductDetailRoute ||
        (!isYiProductLink && !isInternalProductRoute)) {
      return null;
    }

    final rawProductId = uri.queryParameters['productId'] ??
        uri.queryParameters['product_id'] ??
        uri.queryParameters['id'];
    final productId = int.tryParse(rawProductId ?? '');

    return productId != null && productId > 0 ? productId : null;
  }
}

enum AnimationDirection {
  leftToRight,
  rightToLeft,
  center,
  none,
}

class ScalePageRoute extends PageRouteBuilder {
  final WidgetBuilder builder;
  final AnimationDirection animationDirection;

  ScalePageRoute({
    required this.builder,
    this.animationDirection = AnimationDirection.center,
  }) : super(
          transitionDuration: const Duration(milliseconds: 300),
          pageBuilder: (BuildContext context, Animation<double> animation,
              Animation<double> secondaryAnimation) {
            return builder(context);
          },
          transitionsBuilder: (BuildContext context,
              Animation<double> animation,
              Animation<double> secondaryAnimation,
              Widget child) {
            switch (animationDirection) {
              case AnimationDirection.leftToRight:
                return SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(-1.0, 0.0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                );
              case AnimationDirection.rightToLeft:
                return SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(1.0, 0.0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                );
              case AnimationDirection.center:
                return ScaleTransition(
                  scale: Tween<double>(
                    begin: 0.0,
                    end: 1.0,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.fastOutSlowIn,
                    ),
                  ),
                  child: child,
                );
              case AnimationDirection.none:
              default:
                return child;
            }
          },
        );
}
