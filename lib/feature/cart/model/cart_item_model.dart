import 'package:handa_grocery/feature/home/model/CardItem_model.dart';

class CartItemModel {
  final CardItemModel product;
  int quantity;

  /// Most units the customer can buy (null = no limit). Starts from the
  /// product's stock and is lowered when the store reports less stock.
  int? stockLimit;

  CartItemModel({
    required this.product,
    this.quantity = 1,
    int? stockLimit,
  }) : stockLimit = stockLimit ?? product.maxOrderable;

  double get unitPrice {
    return double.tryParse(
      product.price.replaceAll(RegExp(r'[^0-9.]'), ''),
    ) ??
        0;
  }

  double get totalPrice => unitPrice * quantity;
}