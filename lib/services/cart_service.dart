import 'package:flutter/foundation.dart';
import 'package:handa_grocery/feature/home/model/CardItem_model.dart';
import 'package:handa_grocery/feature/cart/model/cart_item_model.dart';

/// What happened when a product was added to the cart.
enum CartAddResult {
  /// The full quantity was added.
  added,

  /// Only part (or none) was added because of the available stock.
  limitReached,

  /// The product is out of stock, nothing was added.
  outOfStock,
}

class CartService extends ChangeNotifier {
  static final CartService _instance = CartService._internal();
  factory CartService() => _instance;
  CartService._internal();

  final List<CartItemModel> _items = [];

  List<CartItemModel> get items => List.unmodifiable(_items);

  int get itemCount {
    return _items.fold(
      0,
          (total, item) => total + item.quantity,
    );
  }

  double get totalAmount {
    return _items.fold(
      0,
          (total, item) => total + item.totalPrice,
    );
  }

  CartAddResult addToCart(
      CardItemModel product, {
        int quantity = 1,
      }) {
    if (!product.inStock) return CartAddResult.outOfStock;

    final int? limit = product.maxOrderable;
    CartAddResult result = CartAddResult.added;

    final index = _items.indexWhere(
          (item) => item.product.text == product.text,
    );

    if (index != -1) {
      final CartItemModel item = _items[index];

      // Use the newest stock information.
      item.stockLimit = limit;

      int newQuantity = item.quantity + quantity;

      if (limit != null && newQuantity > limit) {
        newQuantity = limit;
        result = CartAddResult.limitReached;
      }

      item.quantity = newQuantity;
    } else {
      int newQuantity = quantity;

      if (limit != null && newQuantity > limit) {
        newQuantity = limit;
        result = CartAddResult.limitReached;
      }

      _items.add(
        CartItemModel(
          product: product,
          quantity: newQuantity,
          stockLimit: limit,
        ),
      );
    }

    notifyListeners();
    return result;
  }

  /// Returns false when the stock limit stops the quantity from going up.
  bool increaseQuantity(String productName) {
    final index = _items.indexWhere(
          (item) => item.product.text == productName,
    );

    if (index == -1) return false;

    final CartItemModel item = _items[index];
    final int? limit = item.stockLimit;

    if (limit != null && item.quantity >= limit) return false;

    item.quantity++;
    notifyListeners();
    return true;
  }

  void decreaseQuantity(String productName) {
    final index = _items.indexWhere(
          (item) => item.product.text == productName,
    );

    if (index != -1) {
      if (_items[index].quantity > 1) {
        _items[index].quantity--;
      } else {
        _items.removeAt(index);
      }

      notifyListeners();
    }
  }

  /// Called when the store reports how many units are really available.
  /// 0 or less removes the product, otherwise the quantity is capped.
  void updateStockLimit(String productName, int limit) {
    final index = _items.indexWhere(
          (item) => item.product.text == productName,
    );

    if (index == -1) return;

    if (limit <= 0) {
      _items.removeAt(index);
    } else {
      final CartItemModel item = _items[index];
      item.stockLimit = limit;

      if (item.quantity > limit) item.quantity = limit;
    }

    notifyListeners();
  }

  void removeFromCart(String productName) {
    _items.removeWhere(
          (item) => item.product.text == productName,
    );

    notifyListeners();
  }

  void clearCart() {
    _items.clear();
    notifyListeners();
  }
}