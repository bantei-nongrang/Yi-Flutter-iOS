import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Models/cart_checkout_arguments.dart';
import 'package:yi_app/Models/cart_screen_arguments.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Models/user_address.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/Services/address_api_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/cart_api_service.dart';
import 'package:yi_app/app_colors.dart';

import '../UI/Widgets/Atoms/card_cancellation_policy.dart';
import '../UI/Widgets/Atoms/card_product_cart_screen.dart';
import '../UI/Widgets/Organisms/card_apply_coupon.dart';
import '../UI/Widgets/Organisms/card_cart_prices_detail.dart';

class CartReviewScreen extends StatefulWidget {
  const CartReviewScreen({
    super.key,
    required this.arguments,
  });

  final CartCheckoutArguments arguments;

  @override
  State<CartReviewScreen> createState() => _CartReviewScreenState();
}

class _CartReviewScreenState extends State<CartReviewScreen> {
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  final AddressApiService _addressApiService = AddressApiService();
  final CartApiService _cartApiService = CartApiService();

  bool _isLoading = true;
  bool _isUpdatingCart = false;
  String? _errorMessage;
  CartSummaryModel? _summary;
  late UserAddress _address;

  @override
  void initState() {
    super.initState();
    _address = widget.arguments.address;
    _loadSummary();
  }

  Future<void> _loadSummary() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final token = await _authTokenStorage.readSanctumToken();
      if (token == null || token.isEmpty) {
        throw StateError('Please login to view cart.');
      }
      final addressBookId = _address.id;
      if (addressBookId == null) {
        throw StateError('Selected address is missing an id.');
      }

      final summary = await _cartApiService.fetchSummary(
        sanctumToken: token,
        addressBookId: addressBookId,
      );

      if (!mounted) return;
      setState(() {
        _summary = summary;
      });
    } on DioException catch (exception) {
      if (!mounted) return;
      final message = exception.response?.data is Map
          ? exception.response?.data['message']?.toString()
          : null;
      final statusCode = exception.response?.statusCode;
      setState(() {
        _errorMessage = statusCode == 401 || statusCode == 403
            ? 'Session expired. Please login again.'
            : message ?? 'Could not load cart.';
      });
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        _errorMessage = exception.toString().replaceFirst('Bad state: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _updateQuantity(CartSummaryItemModel item, int quantity) async {
    final token = await _authTokenStorage.readSanctumToken();
    if (token == null || token.isEmpty || _isUpdatingCart) return;

    setState(() {
      _isUpdatingCart = true;
    });

    try {
      if (quantity <= 0) {
        await _cartApiService.deleteItem(
          sanctumToken: token,
          cartItemId: item.cartItemId,
        );
      } else {
        await _cartApiService.updateQuantity(
          sanctumToken: token,
          cartItemId: item.cartItemId,
          quantity: quantity,
        );
      }

      if (quantity <= 0) {
        context.read<CartProvider>().removeByIdentity(
              productId: item.productId,
              variantId: item.variantId,
              variantType: item.variantType,
              size: item.variantLabel.isNotEmpty ? item.variantLabel : item.size,
            );
      }

      await _loadSummary();
      if (mounted) {
        await context.read<CartProvider>().syncFromServer(
              sanctumToken: token,
            );
      }
    } on DioException catch (exception) {
      if (!mounted) return;
      final message = exception.response?.data is Map
          ? exception.response?.data['message']?.toString()
          : null;
      final statusCode = exception.response?.statusCode;
      final isMissingCartItem = statusCode == 404 ||
          (message?.toLowerCase().contains('no query results') == true);

      if (isMissingCartItem) {
        if (quantity <= 0) {
          context.read<CartProvider>().removeByIdentity(
                productId: item.productId,
                variantId: item.variantId,
                variantType: item.variantType,
                size: item.variantLabel.isNotEmpty ? item.variantLabel : item.size,
              );
        }
        await _loadSummary();
        if (mounted) {
          await context.read<CartProvider>().syncFromServer(
                sanctumToken: token,
              );
        }
        return;
      }
      _showMessage(
        statusCode == 401 || statusCode == 403
            ? 'Session expired. Please login again.'
            : message ?? 'Could not update cart.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUpdatingCart = false;
        });
      }
    }
  }

  Future<void> _continueToPayment() async {
    final summary = _summary;
    if (summary == null || summary.items.isEmpty) {
      _showMessage('Your cart is empty.');
      return;
    }

    await Navigator.of(context).pushNamed(
      '/cart/payment',
      arguments: CartCheckoutArguments(
        address: _address,
        summary: summary,
      ),
    );
  }

  Future<void> _changeAddress() async {
    final result = await Navigator.of(context).pushNamed(
      '/cart',
      arguments: CartScreenArguments(
        selectedAddress: _address,
        forceSelection: true,
      ),
    );

    if (result is! UserAddress) return;

    final addressId = result.id;
    if (addressId == null) {
      _showMessage('Selected address is missing an id.');
      return;
    }

    final token = await _authTokenStorage.readSanctumToken();
    if (token == null || token.isEmpty) {
      _showMessage('Please login to update delivery address.');
      return;
    }

    try {
      final updatedAddress = await _addressApiService.changeCartAddress(
        sanctumToken: token,
        addressId: addressId,
      );

      if (!mounted) return;
      setState(() {
        _address = updatedAddress;
      });
      await _loadSummary();
    } on DioException catch (exception) {
      if (!mounted) return;
      final message = exception.response?.data is Map
          ? exception.response?.data['message']?.toString()
          : null;
      final statusCode = exception.response?.statusCode;
      _showMessage(
        statusCode == 401 || statusCode == 403
            ? 'Session expired. Please login again.'
            : message ?? 'Could not update delivery address.',
      );
    } catch (exception) {
      if (!mounted) return;
      _showMessage(
        exception.toString().replaceFirst('Bad state: ', ''),
      );
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final cartItems = summary?.items ?? const <CartSummaryItemModel>[];
    final hasOutOfStockItems =
        cartItems.any((item) => item.stock != null && item.stock! <= 0);

    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      appBar: AppBar(
        title: const Text('Cart Review'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadSummary,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          children: [
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_errorMessage != null)
              SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.65,
                child: Center(
                  child: _MessageCard(
                    message: _errorMessage!,
                  ),
                ),
              )
            else if (cartItems.isEmpty)
              SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.65,
                child: const Center(
                  child: _EmptyCartState(),
                ),
              )
            else ...[
              _SelectedAddressSummary(
                address: _address,
                onChange: _changeAddress,
              ),
              const SizedBox(height: 10),
              _CartItemsList(
                summary: summary!,
                isUpdating: _isUpdatingCart,
                onIncrement: (item) => _updateQuantity(item, item.quantity + 1),
                onDecrement: (item) => _updateQuantity(item, item.quantity - 1),
              ),
              const ApplyCouponOnCartCard(),
              CartPriceDetailWidget(summary: summary.summary),
              if (hasOutOfStockItems)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: _MessageCard(
                    message: 'Some items are out of stock',
                  ),
                ),
              const CancellationPolicyCard(),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                color: Colors.white,
                child: ElevatedButton(
                  onPressed: hasOutOfStockItems ? null : _continueToPayment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreenColor,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(
                    hasOutOfStockItems ? 'Out of stock' : 'Continue',
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ],
        ),
      ),
    );
  }
}

class _SelectedAddressSummary extends StatelessWidget {
  const _SelectedAddressSummary({
    required this.address,
    required this.onChange,
  });

  final UserAddress address;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      color: Colors.white,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.home_filled, color: Colors.black),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Delivering to ${address.fullName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  address.summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onChange,
            child: const Text('Change'),
          ),
        ],
      ),
    );
  }
}

class _CartItemsList extends StatelessWidget {
  const _CartItemsList({
    required this.summary,
    required this.isUpdating,
    required this.onIncrement,
    required this.onDecrement,
  });

  final CartSummaryModel summary;
  final bool isUpdating;
  final ValueChanged<CartSummaryItemModel> onIncrement;
  final ValueChanged<CartSummaryItemModel> onDecrement;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      color: Colors.white,
      child: Stack(
        children: [
          ListView.builder(
            itemCount: summary.items.length,
            physics: const NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            itemBuilder: (BuildContext context, int index) {
              final item = summary.items[index];
              return CartProductCard(
                summaryItem: item,
                onIncrement: () => onIncrement(item),
                onDecrement: () => onDecrement(item),
              );
            },
          ),
          if (isUpdating)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0x55FFFFFF),
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.message,
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
      color: Colors.white,
      alignment: Alignment.center,
      child: Text(
        message,
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _EmptyCartState extends StatelessWidget {
  const _EmptyCartState();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.remove_shopping_cart_outlined,
            size: 72,
            color: Colors.black38,
          ),
          const SizedBox(height: 16),
          const Text(
            'Your cart is empty',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add a few items to get started.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }
}
