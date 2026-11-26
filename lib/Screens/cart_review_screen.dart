import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yi_app/UI/Widgets/Atoms/delivery_area_notice.dart';
import 'package:provider/provider.dart';
import 'package:yi_app/Models/cart_checkout_arguments.dart';
import 'package:yi_app/Models/cart_screen_arguments.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Models/user_address.dart';
import 'package:yi_app/Providers/cart_provider.dart';
import 'package:yi_app/Services/address_api_service.dart';
import 'package:yi_app/Services/auth_token_storage.dart';
import 'package:yi_app/Services/cart_api_service.dart';
import 'package:yi_app/Services/wishlist_api_service.dart';
import 'package:yi_app/app_colors.dart';

import '../UI/Widgets/Atoms/card_cancellation_policy.dart';
import '../UI/Widgets/Atoms/app_loading.dart';
import '../UI/Widgets/Atoms/card_product_cart_screen.dart';
import '../UI/Widgets/Atoms/scroll_to_top_button.dart';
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

class _PendingQuantityUpdate {
  const _PendingQuantityUpdate({
    required this.item,
    required this.quantity,
    required this.revision,
  });

  final CartSummaryItemModel item;
  final int quantity;
  final int revision;
}

class _CartReviewScreenState extends State<CartReviewScreen> {
  final AuthTokenStorage _authTokenStorage = AuthTokenStorage();
  final AddressApiService _addressApiService = AddressApiService();
  final CartApiService _cartApiService = CartApiService();
  final WishlistApiService _wishlistApiService = WishlistApiService();

  bool _isLoading = true;
  final Map<int, Timer> _quantityDebounces = <int, Timer>{};
  final Map<int, _PendingQuantityUpdate> _pendingQuantityUpdates =
      <int, _PendingQuantityUpdate>{};
  final Map<int, int> _quantityRevisions = <int, int>{};
  final Map<int, CartItem> _pendingOriginalCartItems = <int, CartItem>{};
  final Set<int> _itemsMovingToWishlist = <int>{};
  CartSummaryModel? _lastConfirmedSummary;
  String? _errorMessage;
  String? _emptyStateLogoUrl;
  CartSummaryModel? _summary;
  late UserAddress _address;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _address = widget.arguments.address;
    _loadSummary();
  }

  @override
  void dispose() {
    for (final timer in _quantityDebounces.values) {
      timer.cancel();
    }
    _pendingQuantityUpdates.clear();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadSummary() async {
    final cart = context.read<CartProvider>();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _emptyStateLogoUrl = null;
    });

    try {
      // Home/category changes are optimistic but their Laravel request may be
      // queued. Do not render an older server snapshot while that work exists.
      await cart.waitForServerMutations();
      final cartStateVersion = cart.stateVersion;
      final token = await _authTokenStorage.readSanctumToken();
      if (token == null || token.isEmpty) {
        throw StateError('Please login to view cart.');
      }

      final addressId = _address.id;
      if (addressId == null) {
        throw StateError('Please choose a saved delivery address.');
      }
      var summary = await _cartApiService.fetchSummary(
        sanctumToken: token,
        addressBookId: _address.id,
      );
      // Only update a non-empty cart when its address actually changes.
      if (summary.items.isNotEmpty &&
          summary.deliveryAddress?.id != addressId) {
        await _addressApiService.changeCartAddress(
          sanctumToken: token,
          addressId: addressId,
        );
        summary = await _cartApiService.fetchSummary(
          sanctumToken: token,
          addressBookId: addressId,
        );
      }

      if (!mounted) return;
      final deliveryAddress = summary.deliveryAddress;
      setState(() {
        _summary = summary;
        _lastConfirmedSummary = summary;
        _emptyStateLogoUrl = summary.emptyLogoUrl;
        if (deliveryAddress != null) {
          _address = _preserveAddressFlags(deliveryAddress, _address);
        }
      });
      cart.applyConfirmedServerItems(
        summary.items,
        expectedVersion: cartStateVersion,
      );
    } on DioException catch (exception) {
      if (!mounted) return;
      final message = exception.response?.data is Map
          ? exception.response?.data['message']?.toString()
          : null;
      final logoUrl = exception.response?.data is Map
          ? exception.response?.data['logo']?.toString()
          : null;
      final statusCode = exception.response?.statusCode;
      final isBasketEmpty = statusCode == 400 &&
          (message?.toLowerCase().contains('basket is empty') == true ||
              logoUrl != null);
      setState(() {
        if (isBasketEmpty) {
          _errorMessage = null;
          _emptyStateLogoUrl = logoUrl;
          _summary = null;
        } else {
          _errorMessage = statusCode == 401 || statusCode == 403
              ? 'Session expired. Please login again.'
              : message ?? 'Could not load cart.';
        }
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

  void _updateQuantity(CartSummaryItemModel item, int quantity) {
    final currentSummary = _summary;
    if (currentSummary == null) return;
    // A fast second tap can arrive before its ListView callback is rebuilt.
    // Always calculate from the current summary, not that stale callback item.
    CartSummaryItemModel? currentItem;
    for (final candidate in currentSummary.items) {
      if (candidate.cartItemId == item.cartItemId) {
        currentItem = candidate;
        break;
      }
    }
    final resolvedItem = currentItem;
    if (resolvedItem == null) return;
    final delta = quantity - item.quantity;
    final requestedQuantity = resolvedItem.quantity + delta;
    final safeQuantity = requestedQuantity.clamp(
      0,
      resolvedItem.stock ?? requestedQuantity,
    );
    if (safeQuantity == resolvedItem.quantity) return;

    _applyOptimisticQuantity(resolvedItem, safeQuantity);
    final revision = (_quantityRevisions[item.cartItemId] ?? 0) + 1;
    _quantityRevisions[item.cartItemId] = revision;
    _quantityDebounces.remove(item.cartItemId)?.cancel();
    _pendingQuantityUpdates[item.cartItemId] = _PendingQuantityUpdate(
      item: resolvedItem,
      quantity: safeQuantity,
      revision: revision,
    );
    _quantityDebounces[item.cartItemId] = Timer(
      const Duration(milliseconds: 280),
      () {
        _quantityDebounces.remove(item.cartItemId);
        final pending = _pendingQuantityUpdates.remove(item.cartItemId);
        if (pending == null) return;
        _commitQuantity(pending.item, pending.quantity, pending.revision);
      },
    );
  }

  Future<void> _moveToWishlist(CartSummaryItemModel item) async {
    if (_itemsMovingToWishlist.contains(item.cartItemId)) return;

    final token = await _authTokenStorage.readSanctumToken();
    if (token == null || token.isEmpty) {
      _showMessage('Please login to update your wishlist.');
      return;
    }
    if (!mounted) return;

    setState(() => _itemsMovingToWishlist.add(item.cartItemId));
    try {
      await _wishlistApiService.addToWishlist(
        sanctumToken: token,
        productId: item.productId,
      );
      if (!mounted) return;
      _updateQuantity(item, 0);
      _showMessage('Moved to wishlist');
    } on DioException catch (exception) {
      final message = exception.response?.data is Map
          ? exception.response?.data['message']?.toString()
          : null;
      _showMessage(message ?? 'Could not move item to wishlist.');
    } catch (_) {
      _showMessage('Could not move item to wishlist.');
    } finally {
      if (mounted) {
        setState(() => _itemsMovingToWishlist.remove(item.cartItemId));
      }
    }
  }

  void _applyOptimisticQuantity(CartSummaryItemModel item, int quantity) {
    final summary = _summary;
    if (summary == null) return;
    // Replace in place. Removing and then appending this item changes its
    // position in the ListView, which is what caused the visible down/up jump
    // before the server reconciliation restored the original order.
    final nextItems = List<CartSummaryItemModel>.from(summary.items);
    final itemIndex = nextItems.indexWhere(
      (candidate) => candidate.cartItemId == item.cartItemId,
    );
    if (itemIndex < 0) return;
    if (quantity == 0) {
      nextItems.removeAt(itemIndex);
    } else {
      nextItems[itemIndex] = item.copyWithQuantity(quantity);
    }

    final prices = summary.summary;
    final nextPriceSummary = prices == null
        ? null
        : _optimisticPriceSummary(prices, summary.items, nextItems);
    setState(() {
      _summary = CartSummaryModel(
        items: nextItems,
        summary: nextPriceSummary,
        deliveryAddress: summary.deliveryAddress,
        message: summary.message,
        emptyLogoUrl: summary.emptyLogoUrl,
      );
    });

    final cart = context.read<CartProvider>();
    for (final localItem in cart.items) {
      if (localItem.cartItemId == item.cartItemId) {
        _pendingOriginalCartItems.putIfAbsent(item.cartItemId, () => localItem);
        break;
      }
    }
    cart.setQuantityForCartItem(
      item.cartItemId,
      quantity,
    );
  }

  Future<void> _commitQuantity(
    CartSummaryItemModel item,
    int quantity,
    int revision,
  ) async {
    final token = await _authTokenStorage.readSanctumToken();
    if (token == null || token.isEmpty) {
      _restoreConfirmedSummary(
          revision, item.cartItemId, 'Please login to update your cart.');
      return;
    }
    try {
      final cart = context.read<CartProvider>();
      final cartStateVersion = cart.stateVersion;
      final fresh = await cart.enqueueServerMutation(
        () async {
          if (quantity == 0) {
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
          return _cartApiService.fetchSummary(
            sanctumToken: token,
            addressBookId: _address.id,
          );
        },
      );
      if ((_quantityRevisions[item.cartItemId] ?? 0) != revision) return;
      if (!mounted || (_quantityRevisions[item.cartItemId] ?? 0) != revision) {
        return;
      }
      setState(() {
        final reconciled = _mergeSummaryPreservingItemOrder(fresh);
        _summary = reconciled;
        _lastConfirmedSummary = reconciled;
        _emptyStateLogoUrl = fresh.emptyLogoUrl;
      });
      // The API summary is authoritative. Publish it to the shared provider
      // so Home, category/product cards, badges, and kept-alive routes render
      // the confirmed quantity rather than a previous optimistic value.
      cart.applyConfirmedServerItems(
        fresh.items,
        expectedVersion: cartStateVersion,
      );
      _pendingOriginalCartItems.remove(item.cartItemId);
    } on DioException catch (exception) {
      final message = exception.response?.data is Map
          ? exception.response?.data['message']?.toString()
          : null;
      _restoreConfirmedSummary(
        revision,
        item.cartItemId,
        message ?? 'Could not update cart. Please try again.',
      );
    } catch (_) {
      _restoreConfirmedSummary(
        revision,
        item.cartItemId,
        'Could not update cart. Please try again.',
      );
    }
  }

  void _restoreConfirmedSummary(int revision, int itemId, String message) {
    if (!mounted || (_quantityRevisions[itemId] ?? 0) != revision) return;
    final confirmed = _lastConfirmedSummary;
    if (confirmed != null) setState(() => _summary = confirmed);
    final originalItem = _pendingOriginalCartItems.remove(itemId);
    if (originalItem != null) {
      context.read<CartProvider>().restoreItem(originalItem);
    }
    _showMessage(message);
  }

  CartSummaryModel _mergeSummaryPreservingItemOrder(CartSummaryModel fresh) {
    final current = _summary;
    if (current == null) return fresh;

    final freshById = <int, CartSummaryItemModel>{
      for (final item in fresh.items) item.cartItemId: item,
    };
    final orderedItems = <CartSummaryItemModel>[
      for (final currentItem in current.items)
        if (freshById.remove(currentItem.cartItemId) case final freshItem?)
          freshItem,
      ...freshById.values,
    ];
    return CartSummaryModel(
      items: orderedItems,
      summary: fresh.summary,
      deliveryAddress: fresh.deliveryAddress,
      message: fresh.message,
      emptyLogoUrl: fresh.emptyLogoUrl,
    );
  }

  Future<void> _continueToPayment() async {
    await _flushPendingQuantityUpdates();
    await context.read<CartProvider>().waitForServerMutations();
    if (!mounted) return;
    // Revalidate totals, stock, and quantities with Laravel immediately before
    // payment. This replaces the potentially stale route argument summary.
    await _loadSummary();
    if (!mounted) return;
    final summary = _summary;
    if (_isLoading ||
        _errorMessage != null ||
        summary == null ||
        summary.items.isEmpty ||
        !summary.canDeliver) {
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

  Future<void> _flushPendingQuantityUpdates() async {
    final pendingUpdates = _pendingQuantityUpdates.values.toList();
    for (final entry in _quantityDebounces.entries) {
      entry.value.cancel();
    }
    _quantityDebounces.clear();
    _pendingQuantityUpdates.clear();
    await Future.wait(
      pendingUpdates.map(
        (pending) => _commitQuantity(
          pending.item,
          pending.quantity,
          pending.revision,
        ),
      ),
    );
  }

  Future<void> _changeAddress() async {
    if (_isLoading) return;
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
      if (!mounted) return;
      setState(() {
        _address = result;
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

  UserAddress _preserveAddressFlags(
    UserAddress incomingAddress,
    UserAddress selectedAddress,
  ) {
    if (incomingAddress.id != selectedAddress.id) return incomingAddress;

    return incomingAddress.copyWith(
      isActive: incomingAddress.isActive ?? selectedAddress.isActive,
      isPrimary: selectedAddress.isPrimary == true
          ? true
          : incomingAddress.isPrimary ?? selectedAddress.isPrimary,
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String _formatCurrency(double amount) {
    final normalized = amount == amount.roundToDouble()
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
    return '₹$normalized';
  }

  @override
  Widget build(BuildContext context) {
    final sharedCartItemCount = context.watch<CartProvider>().totalItems;
    final summary = _summary;
    final cartItems = summary?.items ?? const <CartSummaryItemModel>[];
    final priceSummary = summary?.summary;
    final mrpTotal = priceSummary?.totalMrp ??
        _cartMrpTotal(cartItems, priceSummary?.subtotal ?? 0);
    final savings = priceSummary?.discount ??
        _cartSavings(cartItems, priceSummary?.subtotal ?? 0);
    final hasOutOfStockItems =
        cartItems.any((item) => item.stock != null && item.stock! <= 0);
    final showFooter = !_isLoading &&
        _errorMessage == null &&
        cartItems.isNotEmpty &&
        priceSummary != null;

    return Scaffold(
      backgroundColor: AppColors.greyWhiteColor,
      appBar: AppBar(
        title: const Text('Cart Review'),
      ),
      bottomNavigationBar: showFooter
          ? _CartReviewFooter(
              grandTotal: priceSummary.grandTotal,
              mrpTotal: mrpTotal,
              savings: savings,
              formatCurrency: _formatCurrency,
              onContinue: _continueToPayment,
              isDisabled: hasOutOfStockItems || !summary!.canDeliver,
            )
          : null,
      body: SafeArea(
          top: false,
          child: Stack(
            children: [
              RefreshIndicator(
                onRefresh: _loadSummary,
                child: ListView(
                  controller: _scrollController,
                  // The Scaffold reserves the footer height; this inset keeps
                  // the final content clear of its top edge without double-counting it.
                  padding: EdgeInsets.fromLTRB(10, 6, 10, showFooter ? 24 : 16),
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    _SelectedAddressSummary(
                      address: _address,
                      onChange: _changeAddress,
                    ),
                    if (_isLoading)
                      const CartSummaryLoading()
                    else if (_errorMessage != null)
                      _MessageCard(
                        message: _errorMessage!,
                        actionLabel: 'Retry',
                        onAction: _loadSummary,
                      )
                    else if (cartItems.isEmpty)
                      SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.55,
                        child: Center(
                          child: _EmptyCartState(
                            logoUrl: _emptyStateLogoUrl,
                          ),
                        ),
                      )
                    else ...[
                      if (!summary!.canDeliver)
                        DeliveryAreaNotice(
                          summary: priceSummary,
                          onChangeAddress: _changeAddress,
                        ),
                      _CartItemsList(
                        summary: summary,
                        totalUnitCount: sharedCartItemCount,
                        onIncrement: (item) =>
                            _updateQuantity(item, item.quantity + 1),
                        onDecrement: (item) =>
                            _updateQuantity(item, item.quantity - 1),
                        onRemove: (item) => _updateQuantity(item, 0),
                        onMoveToWishlist: _moveToWishlist,
                        itemsMovingToWishlist: _itemsMovingToWishlist,
                      ),
                      if (summary.message != null &&
                          summary.message!.trim().isNotEmpty &&
                          !summary.hasCharges)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: _MessageCard(
                            message: summary.message!,
                            actionLabel: 'Add address',
                            onAction: _changeAddress,
                          ),
                        ),
                      if (priceSummary != null)
                        CartPriceDetailWidget(
                          summary: priceSummary,
                          items: cartItems,
                        ),
                      if (hasOutOfStockItems)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: _MessageCard(
                            message: 'Some items are out of stock',
                          ),
                        ),
                      const CancellationPolicyCard(),
                    ],
                  ],
                ),
              ),
              ScrollToTopButton(controller: _scrollController),
            ],
          )),
    );
  }
}

double _cartMrpTotal(
  List<CartSummaryItemModel> items,
  double fallbackSubtotal,
) {
  final total = items.fold<double>(0, (sum, item) => sum + item.totalMrp);
  return total > 0 ? total : fallbackSubtotal;
}

double _cartSavings(
  List<CartSummaryItemModel> items,
  double fallbackSubtotal,
) {
  final productDiscount =
      items.fold<double>(0, (sum, item) => sum + item.discount);
  if (productDiscount > 0) return productDiscount;

  final mrpTotal = _cartMrpTotal(items, fallbackSubtotal);
  return mrpTotal > fallbackSubtotal ? mrpTotal - fallbackSubtotal : 0;
}

class _CartReviewFooter extends StatelessWidget {
  const _CartReviewFooter({
    required this.grandTotal,
    required this.mrpTotal,
    required this.savings,
    required this.formatCurrency,
    required this.onContinue,
    required this.isDisabled,
  });

  final double grandTotal;
  final double mrpTotal;
  final double savings;
  final String Function(double amount) formatCurrency;
  final VoidCallback onContinue;
  final bool isDisabled;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        formatCurrency(grandTotal),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (mrpTotal > grandTotal)
                        Text(
                          formatCurrency(mrpTotal),
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    savings > 0
                        ? 'You save ${formatCurrency(savings)}'
                        : 'Grand Total',
                    style: TextStyle(
                      fontSize: 12,
                      color: savings > 0 ? Colors.green : Colors.grey.shade600,
                      fontWeight:
                          savings > 0 ? FontWeight.w700 : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton(
              onPressed: isDisabled ? null : onContinue,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 44),
                backgroundColor: const Color(0xFF15803D),
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey.shade300,
                disabledForegroundColor: Colors.grey.shade600,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              child: const Text(
                'Continue',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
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
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.home_filled, color: Colors.black, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Delivering to ${address.fullName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.bold),
                ),
                Text(
                  address.summary,
                  style: const TextStyle(fontSize: 12, height: 1.25),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onChange,
            child: const Text('Change'),
          ),
        ],
      ),
    );
  }
}

class _CartItemsList extends StatefulWidget {
  const _CartItemsList({
    required this.summary,
    required this.totalUnitCount,
    required this.onIncrement,
    required this.onDecrement,
    required this.onRemove,
    required this.onMoveToWishlist,
    required this.itemsMovingToWishlist,
  });

  final CartSummaryModel summary;
  final int totalUnitCount;
  final ValueChanged<CartSummaryItemModel> onIncrement;
  final ValueChanged<CartSummaryItemModel> onDecrement;
  final ValueChanged<CartSummaryItemModel> onRemove;
  final ValueChanged<CartSummaryItemModel> onMoveToWishlist;
  final Set<int> itemsMovingToWishlist;

  @override
  State<_CartItemsList> createState() => _CartItemsListState();
}

class _CartItemsListState extends State<_CartItemsList> {
  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your Items (${widget.totalUnitCount} ${widget.totalUnitCount == 1 ? 'item' : 'items'})',
              style: const TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            ListView.builder(
              itemCount: widget.summary.items.length,
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              itemBuilder: (BuildContext context, int index) {
                final item = widget.summary.items[index];
                return CartProductCard(
                  key: ValueKey('cart-item-${item.cartItemId}'),
                  summaryItem: item,
                  onIncrement: () => widget.onIncrement(item),
                  onDecrement: () => widget.onDecrement(item),
                  onRemove: () => widget.onRemove(item),
                  onMoveToWishlist: () => widget.onMoveToWishlist(item),
                  isMovingToWishlist:
                      widget.itemsMovingToWishlist.contains(item.cartItemId),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

CartPriceSummaryModel _optimisticPriceSummary(
  CartPriceSummaryModel current,
  List<CartSummaryItemModel> previousItems,
  List<CartSummaryItemModel> nextItems,
) {
  double selling(List<CartSummaryItemModel> items) =>
      items.fold(0, (total, item) => total + item.totalSellingPrice);
  double mrp(List<CartSummaryItemModel> items) =>
      items.fold(0, (total, item) => total + item.totalMrp);

  final oldSelling = selling(previousItems);
  final newSelling = selling(nextItems);
  final nextMrp = mrp(nextItems);
  final delta = newSelling - oldSelling;
  final nextSubtotal = current.subtotal + delta;
  final nextTotalSelling = current.totalSellingPrice + delta;
  return current.copyWithTotals(
    subtotal: nextSubtotal,
    totalMrp: nextMrp,
    totalSellingPrice: nextTotalSelling,
    discount: nextMrp > nextTotalSelling ? nextMrp - nextTotalSelling : 0,
    grandTotal: current.grandTotal + delta,
  );
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
      color: Colors.white,
      alignment: Alignment.center,
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyCartState extends StatelessWidget {
  const _EmptyCartState({this.logoUrl});

  final String? logoUrl;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (logoUrl != null && logoUrl!.trim().isNotEmpty)
          Image.network(
            logoUrl!,
            width: 96,
            height: 96,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => _fallbackIcon(),
          )
        else
          _fallbackIcon(),
        const SizedBox(height: 18),
        const Text(
          'Basket is Empty',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'The items you add will be shown here',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Widget _fallbackIcon() {
    return const Icon(
      Icons.shopping_bag_outlined,
      size: 84,
      color: AppColors.primaryGreenColor,
    );
  }
}
