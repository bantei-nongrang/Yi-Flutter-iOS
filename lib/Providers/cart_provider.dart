import 'package:flutter/foundation.dart';
import 'package:yi_app/Models/cart_summary_model.dart';
import 'package:yi_app/Services/cart_api_service.dart';

class CartItem {
  const CartItem({
    required this.cartKey,
    required this.productId,
    required this.productName,
    required this.price,
    required this.quantity,
    this.cartItemId,
    this.variantId,
    this.variantType,
    this.imageUrl,
    this.stock,
    this.size,
  });

  final String cartKey;
  final int? cartItemId;
  final int productId;
  final String productName;
  final String price;
  final int quantity;
  final int? variantId;
  final String? variantType;
  final String? imageUrl;
  final int? stock;
  final String? size;

  double get lineTotal => _priceValue * quantity;

  double get _priceValue {
    final cleanPrice = price.replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(cleanPrice) ?? 0;
  }

  CartItem copyWith({
    int? cartItemId,
    int? quantity,
    int? stock,
  }) {
    return CartItem(
      cartKey: cartKey,
      cartItemId: cartItemId ?? this.cartItemId,
      productId: productId,
      productName: productName,
      price: price,
      quantity: quantity ?? this.quantity,
      variantId: variantId,
      variantType: variantType,
      imageUrl: imageUrl,
      stock: stock ?? this.stock,
      size: size,
    );
  }
}

class CartProvider extends ChangeNotifier {
  final Map<String, CartItem> _items = {};
  // Every cart endpoint changes the same server-side basket. Serializing these
  // mutations prevents an older +/- request from completing after a newer one
  // and replacing its quantity.
  Future<void> _serverMutationTail = Future<void>.value();
  // A server read must not overwrite a user action made while it was loading.
  int _localChangeVersion = 0;

  List<CartItem> get items => _items.values.toList(growable: false);

  /// Monotonically changes for every optimistic or confirmed cart snapshot.
  /// Callers use this to reject server responses that were superseded while
  /// their request was in flight.
  int get stateVersion => _localChangeVersion;

  int get totalItems =>
      _items.values.fold(0, (total, item) => total + item.quantity);

  double get subtotal =>
      _items.values.fold(0, (total, item) => total + item.lineTotal);

  /// Runs a cart API mutation after all earlier cart mutations have settled.
  /// UI state remains optimistic; this only establishes the server ordering.
  Future<T> enqueueServerMutation<T>(Future<T> Function() mutation) {
    final next = _serverMutationTail.then<T>(
      (_) => mutation(),
      onError: (_, __) => mutation(),
    );
    _serverMutationTail = next.then<void>(
      (_) {},
      onError: (_, __) {},
    );
    return next;
  }

  /// Waits until all mutations that were queued before this call are settled.
  /// Checkout uses this before fetching Laravel's authoritative cart summary.
  Future<void> waitForServerMutations() async {
    while (true) {
      final queuedMutations = _serverMutationTail;
      await queuedMutations;
      if (identical(queuedMutations, _serverMutationTail)) return;
    }
  }

  bool containsProduct(int productId) {
    return _items.values.any((item) => item.productId == productId);
  }

  int quantityFor({
    required int productId,
    int? variantId,
    String? variantType,
    String? size,
  }) {
    final key = _cartKey(
      productId: productId,
      variantId: variantId,
      variantType: variantType,
      size: size,
    );
    return _items[key]?.quantity ?? 0;
  }

  int quantityForProduct(int productId) {
    return _items.values
        .where((item) => item.productId == productId)
        .fold(0, (total, item) => total + item.quantity);
  }

  CartItem? itemFor({
    required int productId,
    int? variantId,
    String? variantType,
    String? size,
  }) {
    final key = _cartKey(
      productId: productId,
      variantId: variantId,
      variantType: variantType,
      size: size,
    );
    return _items[key];
  }

  CartItem? matchingItem({
    required int productId,
    int? variantId,
    String? variantType,
    String? size,
  }) {
    final exact = itemFor(
      productId: productId,
      variantId: variantId,
      variantType: variantType,
      size: size,
    );
    if (exact != null) return exact;

    if (variantId != null && variantId > 0) {
      for (final item in _items.values) {
        if (item.productId == productId && item.variantId == variantId) {
          return item;
        }
      }
    }

    final bySize = itemForProductAndSize(productId, size);
    if (bySize != null) return bySize;

    final matches = itemsForProduct(productId);
    if (matches.length == 1) return matches.first;
    return null;
  }

  CartItem? itemForProduct(int productId) {
    final matches = itemsForProduct(productId);
    if (matches.length != 1) return null;

    return matches.first;
  }

  CartItem? itemForProductAndSize(
    int productId,
    String? size,
  ) {
    final sizeKey = size?.trim().toLowerCase() ?? '';
    if (sizeKey.isEmpty) return itemForProduct(productId);

    for (final item in _items.values) {
      if (item.productId != productId) continue;

      final itemSizeKey = item.size?.trim().toLowerCase() ?? '';
      if (itemSizeKey == sizeKey) {
        return item;
      }
    }

    return null;
  }

  List<CartItem> itemsForProduct(int productId) {
    return _items.values
        .where((item) => item.productId == productId)
        .toList(growable: false);
  }

  bool canAdd({
    required int productId,
    int? variantId,
    String? variantType,
    String? size,
    int? stock,
  }) {
    if (stock == null) return true;
    if (stock <= 0) return false;

    final key = _cartKey(
      productId: productId,
      variantId: variantId,
      variantType: variantType,
      size: size,
    );
    return (_items[key]?.quantity ?? 0) < stock;
  }

  bool addItem({
    required int productId,
    required String productName,
    required String price,
    int? variantId,
    String? variantType,
    String? imageUrl,
    int? stock,
    String? size,
  }) {
    if (!canAdd(
      productId: productId,
      variantId: variantId,
      variantType: variantType,
      size: size,
      stock: stock,
    )) {
      return false;
    }

    final key = _cartKey(
      productId: productId,
      variantId: variantId,
      variantType: variantType,
      size: size,
    );
    final existingItem = _items[key];
    _items[key] = existingItem == null
        ? CartItem(
            cartKey: key,
            cartItemId: null,
            productId: productId,
            productName: productName,
            price: price,
            quantity: 1,
            variantId: variantId,
            variantType: variantType,
            imageUrl: imageUrl,
            stock: stock,
            size: size,
          )
        : existingItem.copyWith(
            quantity: existingItem.quantity + 1,
            stock: stock,
          );

    _localChangeVersion++;
    notifyListeners();
    return true;
  }

  void increment(String cartKey) {
    final item = _items[cartKey];
    if (item == null ||
        !canAdd(
          productId: item.productId,
          variantId: item.variantId,
          variantType: item.variantType,
          size: item.size,
          stock: item.stock,
        )) {
      return;
    }

    _items[cartKey] = item.copyWith(quantity: item.quantity + 1);
    _localChangeVersion++;
    notifyListeners();
  }

  void decrement(String cartKey) {
    final item = _items[cartKey];
    if (item == null) return;

    if (item.quantity <= 1) {
      _items.remove(cartKey);
    } else {
      _items[cartKey] = item.copyWith(quantity: item.quantity - 1);
    }

    _localChangeVersion++;
    notifyListeners();
  }

  /// Sets a server-backed cart line to an exact quantity. Cart Review uses the
  /// Laravel cart-item id, avoiding fragile matching by product label/size.
  void setQuantityForCartItem(int cartItemId, int quantity) {
    String? cartKey;
    CartItem? item;
    for (final entry in _items.entries) {
      if (entry.value.cartItemId == cartItemId) {
        cartKey = entry.key;
        item = entry.value;
        break;
      }
    }
    if (cartKey == null || item == null) return;

    if (quantity <= 0) {
      _items.remove(cartKey);
    } else {
      _items[cartKey] = item.copyWith(quantity: quantity);
    }
    _localChangeVersion++;
    notifyListeners();
  }

  void remove(String cartKey) {
    if (_items.remove(cartKey) != null) {
      _localChangeVersion++;
      notifyListeners();
    }
  }

  /// Restores one optimistic cart change when its backend mutation fails.
  void restoreItem(CartItem item) {
    _items[item.cartKey] = item;
    _localChangeVersion++;
    notifyListeners();
  }

  void removeByIdentity({
    required int productId,
    int? variantId,
    String? variantType,
    String? size,
  }) {
    final key = _cartKey(
      productId: productId,
      variantId: variantId,
      variantType: variantType,
      size: size,
    );
    if (_items.remove(key) != null) {
      _localChangeVersion++;
      notifyListeners();
      return;
    }

    final matches =
        _items.values.where((item) => item.productId == productId).toList();
    if (matches.length == 1 && _items.remove(matches.first.cartKey) != null) {
      _localChangeVersion++;
      notifyListeners();
    }
  }

  void clear() {
    // Invalidate in-flight reads even when the current basket is empty.
    _items.clear();
    _localChangeVersion++;
    notifyListeners();
  }

  Future<void> syncFromServer({
    required String sanctumToken,
  }) async {
    // Do not fetch a halfway-updated basket. In particular, an add for item A
    // must not refresh the provider before a queued optimistic add for item B
    // has reached the server.
    while (true) {
      final versionBeforeQueueWait = _localChangeVersion;
      final queuedMutations = _serverMutationTail;
      await queuedMutations;
      if (versionBeforeQueueWait == _localChangeVersion) break;
    }

    final syncStartedAtVersion = _localChangeVersion;
    final apiItems = await CartApiService().fetchItems(
      sanctumToken: sanctumToken,
    );

    final syncedItems = <String, CartItem>{};

    for (final apiItem in apiItems) {
      final variantType = apiItem.variantType.trim().isNotEmpty
          ? apiItem.variantType.trim()
          : null;
      final label = apiItem.variantLabel.trim().isNotEmpty
          ? apiItem.variantLabel.trim()
          : apiItem.size.trim();
      final cartKey = _cartKey(
        productId: apiItem.productId,
        variantId: apiItem.variantId,
        variantType: variantType,
        size: label.isNotEmpty ? label : null,
      );

      final nextItem = CartItem(
        cartKey: cartKey,
        cartItemId: apiItem.cartItemId,
        productId: apiItem.productId,
        productName: apiItem.productName,
        price: apiItem.unitPrice.toStringAsFixed(0),
        quantity: apiItem.quantity,
        variantId: apiItem.variantId,
        variantType: variantType,
        imageUrl: apiItem.imageUrl,
        stock: apiItem.stock,
        size: label.isNotEmpty ? label : null,
      );

      final existing = syncedItems[cartKey];
      syncedItems[cartKey] = existing == null
          ? nextItem
          : existing.copyWith(
              quantity: existing.quantity + nextItem.quantity,
              stock: nextItem.stock,
            );
    }

    // Ignore a stale response. For example, a user may tap minus while a
    // previous add-triggered sync is still in flight.
    if (syncStartedAtVersion != _localChangeVersion) return;

    _replaceWithServerItems(syncedItems);
  }

  /// Applies an already-confirmed cart response (such as Cart Review's
  /// summary) to the single shared cart state without issuing another GET.
  /// This is deliberately public so screens with richer cart responses do not
  /// keep their own final quantity separate from the provider.
  bool applyConfirmedServerItems(
    List<CartSummaryItemModel> apiItems, {
    int? expectedVersion,
  }) {
    if (expectedVersion != null && expectedVersion != _localChangeVersion) {
      return false;
    }
    final syncedItems = <String, CartItem>{};

    for (final apiItem in apiItems) {
      final variantType = apiItem.variantType.trim().isNotEmpty
          ? apiItem.variantType.trim()
          : null;
      final label = apiItem.variantLabel.trim().isNotEmpty
          ? apiItem.variantLabel.trim()
          : apiItem.size.trim();
      final cartKey = _cartKey(
        productId: apiItem.productId,
        variantId: apiItem.variantId,
        variantType: variantType,
        size: label.isNotEmpty ? label : null,
      );

      final nextItem = CartItem(
        cartKey: cartKey,
        cartItemId: apiItem.cartItemId,
        productId: apiItem.productId,
        productName: apiItem.productName,
        price: apiItem.unitPrice.toStringAsFixed(0),
        quantity: apiItem.quantity,
        variantId: apiItem.variantId,
        variantType: variantType,
        imageUrl: apiItem.imageUrl,
        stock: apiItem.stock,
        size: label.isNotEmpty ? label : null,
      );

      final existing = syncedItems[cartKey];
      syncedItems[cartKey] = existing == null
          ? nextItem
          : existing.copyWith(
              quantity: existing.quantity + nextItem.quantity,
              stock: nextItem.stock,
            );
    }

    _replaceWithServerItems(syncedItems);
    return true;
  }

  void _replaceWithServerItems(Map<String, CartItem> syncedItems) {
    _items
      ..clear()
      ..addAll(syncedItems);
    // Mark this replacement as a state change too, so an older in-flight GET
    // cannot overwrite the confirmed cart snapshot that was just applied.
    _localChangeVersion++;
    notifyListeners();
  }

  String _cartKey({
    required int productId,
    int? variantId,
    String? variantType,
    String? size,
  }) {
    final type = variantType?.trim() ?? '';
    if (variantId != null && variantId > 0 && type.isNotEmpty) {
      return '$productId:$type:$variantId';
    }

    final sizeKey = size?.trim().toLowerCase() ?? '';
    if (sizeKey.isNotEmpty) return '$productId:size:$sizeKey';

    return productId.toString();
  }
}
