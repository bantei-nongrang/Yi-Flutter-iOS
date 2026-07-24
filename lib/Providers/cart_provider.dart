import 'package:flutter/foundation.dart';

class CartItem {
  const CartItem({
    required this.cartKey,
    required this.productId,
    required this.productName,
    required this.price,
    required this.quantity,
    this.variantId,
    this.variantType,
    this.imageUrl,
    this.stock,
    this.size,
  });

  final String cartKey;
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
    int? quantity,
    int? stock,
  }) {
    return CartItem(
      cartKey: cartKey,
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

  List<CartItem> get items => _items.values.toList(growable: false);

  int get totalItems =>
      _items.values.fold(0, (total, item) => total + item.quantity);

  double get subtotal =>
      _items.values.fold(0, (total, item) => total + item.lineTotal);

  bool containsProduct(int productId) {
    return _items.values.any((item) => item.productId == productId);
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

    notifyListeners();
  }

  void remove(String cartKey) {
    if (_items.remove(cartKey) != null) {
      notifyListeners();
    }
  }

  void clear() {
    if (_items.isEmpty) return;

    _items.clear();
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
