import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:handa_grocery/feature/cart/model/cart_item_model.dart';
import 'package:handa_grocery/feature/home/model/CardItem_model.dart';

import '../feature/orders/services/order_policy.dart';
import 'cart_service.dart';
import 'order_policy.dart';
import 'product_service.dart';
import 'stock_exceptions.dart';

// Lets other files use StockException through this file.
export 'stock_exceptions.dart';

/// Thrown when an order cannot be cancelled. The message is safe to show.
class OrderCancelException implements Exception {
  const OrderCancelException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A cart line together with the product document it refers to.
class _StockLine {
  const _StockLine(this.item, this.reference);

  final CartItemModel item;
  final DocumentReference<Map<String, dynamic>> reference;
}

/// A stock deduction decided inside the order transaction.
class _Deduction {
  const _Deduction(this.reference, this.newStock, this.quantity);

  final DocumentReference<Map<String, dynamic>> reference;
  final int newStock;
  final int quantity;
}

/// Units of a cancelled order that go back on the shelf.
class _Release {
  const _Release(this.reference, this.newStock);

  final DocumentReference<Map<String, dynamic>> reference;
  final int newStock;
}

class OrderService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final ProductService _products = ProductService();

  OrderService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  /// Firestore security rules allow 20 document lookups per write, and each
  /// product in an order uses one. Larger carts must be split.
  static const int maxProductsPerOrder = 20;

  // ============================================================
  // PLACE ORDER
  //
  // One all-or-nothing transaction:
  //   1. re-read every product in the cart
  //   2. check the stock
  //   3. deduct the quantities and remember them on each product
  //      (reservations.<orderId>), so a cancel can return exactly that
  //   4. create the order
  // If anything is short, nothing is saved and a StockException tells the
  // customer what to fix. The cart is corrected automatically.
  // ============================================================

  Future<String> placeOrder({
    required String name,
    required String phone,
    required String address,
    required String city,
    required String state,
    required String pincode,
    required String paymentMethod,
    double deliveryCharge = 0,
  }) async {
    final User? user = _auth.currentUser;

    if (user == null) {
      throw Exception("User is not logged in");
    }

    if (deliveryCharge < 0) {
      throw Exception("Invalid delivery charge");
    }

    final CartService cartService = CartService();
    final List<CartItemModel> cartItems = List<CartItemModel>.from(
      cartService.items,
    );

    if (cartItems.isEmpty) {
      throw Exception("Your cart is empty");
    }

    if (cartItems.length > maxProductsPerOrder) {
      throw const StockException(
        'Your cart has more than 20 different products. '
            'Please place the order in two parts.',
      );
    }

    final orderReference = _firestore
        .collection('users')
        .doc(user.uid)
        .collection('orders')
        .doc();

    // Find the product document of every cart line (outside the transaction).
    final List<_StockLine> lines = [];
    final List<StockIssue> missing = [];

    for (final CartItemModel item in cartItems) {
      final DocumentReference<Map<String, dynamic>>? reference =
      await _products.resolveReference(item.product);

      if (reference == null) {
        missing.add(
          StockIssue(
            name: item.product.text,
            requested: item.quantity,
            available: 0,
            removed: true,
          ),
        );
      } else {
        lines.add(_StockLine(item, reference));
      }
    }

    if (missing.isNotEmpty) {
      _syncCart(cartService, missing);
      throw StockException.fromIssues(missing);
    }

    final List<Map<String, dynamic>> items = cartItems.map((item) {
      return {
        'productName': item.product.text,
        'price': item.unitPrice,
        'quantity': item.quantity,
        'totalPrice': item.totalPrice,
        'image': item.product.image,
      };
    }).toList();

    // Items total (without delivery) and the final amount to collect.
    final double itemsTotal = cartService.totalAmount.toDouble();
    final double grandTotal = itemsTotal + deliveryCharge;

    final Map<String, dynamic> baseOrder = {
      'orderId': orderReference.id,

      'userId': user.uid,

      'userEmail': user.email,

      'items': items,

      'totalItems': cartService.itemCount,

      // Amount of the products only
      'itemsTotal': itemsTotal,

      // 0 means free delivery
      'deliveryCharge': deliveryCharge,

      // Items + delivery = what the customer pays on delivery
      'totalAmount': grandTotal,

      'deliveryAddress': {
        'name': name,
        'phone': phone,
        'address': address,
        'city': city,
        'state': state,
        'pincode': pincode,
      },

      'paymentMethod': paymentMethod,

      'paymentStatus': 'Pending',

      'orderStatus': 'Order Placed',

      'createdAt': FieldValue.serverTimestamp(),

      'updatedAt': FieldValue.serverTimestamp(),
    };

    List<StockIssue> issues = [];

    await _firestore.runTransaction((transaction) async {
      // A retry starts from a clean list.
      issues = [];

      // All reads first, then all writes.
      final List<DocumentSnapshot<Map<String, dynamic>>> snapshots = [];
      for (final _StockLine line in lines) {
        snapshots.add(await transaction.get(line.reference));
      }

      final Map<String, int> stockLines = {};
      final List<_Deduction> deductions = [];

      for (int i = 0; i < lines.length; i++) {
        final DocumentSnapshot<Map<String, dynamic>> snapshot = snapshots[i];
        final _StockLine line = lines[i];
        final int wanted = line.item.quantity;
        final String productName = line.item.product.text;

        if (!snapshot.exists) {
          issues.add(
            StockIssue(
              name: productName,
              requested: wanted,
              available: 0,
              removed: true,
            ),
          );
          continue;
        }

        final CardItemModel product = CardItemModel.fromFirestore(snapshot);

        if (!product.inStock) {
          issues.add(
            StockIssue(name: productName, requested: wanted, available: 0),
          );
          continue;
        }

        final int? stock = product.stockQuantity;

        // Stock is not tracked for this product: nothing to deduct.
        if (stock == null) continue;

        if (stock < wanted) {
          issues.add(
            StockIssue(name: productName, requested: wanted, available: stock),
          );
          continue;
        }

        stockLines['${line.reference.parent.id}__${line.reference.id}'] =
            wanted;
        deductions.add(_Deduction(line.reference, stock - wanted, wanted));
      }

      // Anything short: save nothing.
      if (issues.isNotEmpty) return;

      for (final _Deduction deduction in deductions) {
        transaction.update(deduction.reference, {
          'stockQuantity': deduction.newStock,
          'isAvailable': deduction.newStock > 0,
          'updatedAt': FieldValue.serverTimestamp(),
          'lastOrderId': orderReference.id,
          // The units this order holds. Cancelling returns exactly this.
          'reservations.${orderReference.id}': deduction.quantity,
        });
      }

      transaction.set(orderReference, {
        ...baseOrder,
        'stockLines': stockLines,
      });
    });

    if (issues.isNotEmpty) {
      _syncCart(cartService, issues);
      throw StockException.fromIssues(issues);
    }

    return orderReference.id;
  }

  /// Corrects the cart to match what the store really has.
  void _syncCart(CartService cart, List<StockIssue> issues) {
    for (final StockIssue issue in issues) {
      if (issue.soldOut) {
        cart.removeFromCart(issue.name);
      } else {
        cart.updateStockLimit(issue.name, issue.available);
      }
    }
  }

  // ============================================================
  // GET USER ORDERS
  // ============================================================

  Stream<QuerySnapshot<Map<String, dynamic>>> getUserOrders() {
    final User? user = _auth.currentUser;

    if (user == null) {
      throw Exception("User is not logged in");
    }

    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('orders')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // GET SINGLE ORDER

  Future<DocumentSnapshot<Map<String, dynamic>>> getOrder(
      String orderId,
      ) async {
    final User? user = _auth.currentUser;

    if (user == null) {
      throw Exception("User is not logged in");
    }

    return await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('orders')
        .doc(orderId)
        .get();
  }

  // ============================================================
  // WATCH ONE ORDER (live updates for the tracking screen)
  // ============================================================

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchOrder(String orderId) {
    final User? user = _auth.currentUser;

    if (user == null) {
      throw Exception("User is not logged in");
    }

    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('orders')
        .doc(orderId)
        .snapshots();
  }

  // ============================================================
  // CANCEL ORDER (customer)
  //
  // One transaction:
  //   - the status is re-read, so a status change made a moment ago by the
  //     store is never overwritten, and a second cancel is refused
  //   - the units this order holds go back on the shelf (exactly once: the
  //     record of them is removed in the same transaction)
  //   - the order becomes Cancelled, with the reason
  // The Firestore rules enforce the same limits on the server.
  // ============================================================

  Future<void> cancelOrder(String orderId, {required String reason}) async {
    final User? user = _auth.currentUser;

    if (user == null) {
      throw const OrderCancelException('Please log in again.');
    }

    final String cleanReason = reason.trim();

    if (cleanReason.length < 3) {
      throw const OrderCancelException('Please select a reason.');
    }

    if (cleanReason.length > 120) {
      throw const OrderCancelException('Please keep the reason shorter.');
    }

    final DocumentReference<Map<String, dynamic>> orderReference = _firestore
        .collection('users')
        .doc(user.uid)
        .collection('orders')
        .doc(orderId);

    await _firestore.runTransaction((transaction) async {
      final DocumentSnapshot<Map<String, dynamic>> snapshot =
      await transaction.get(orderReference);

      final Map<String, dynamic>? data = snapshot.data();

      if (!snapshot.exists || data == null) {
        throw const OrderCancelException('This order could not be found.');
      }

      final String status = (data['orderStatus'] ?? '').toString();

      if (status == 'Cancelled') {
        throw const OrderCancelException('This order is already cancelled.');
      }

      if (!OrderPolicy.canCustomerCancel(status)) {
        throw OrderCancelException(OrderPolicy.tooLateMessage(status));
      }

      // All reads first...
      final List<_Release> releases =
      await _collectReleases(transaction, orderId, data);

      // ...then all writes.
      for (final _Release release in releases) {
        transaction.update(release.reference, {
          'stockQuantity': release.newStock,
          'isAvailable': release.newStock > 0,
          'updatedAt': FieldValue.serverTimestamp(),
          'lastOrderId': orderId,
          'reservations.$orderId': FieldValue.delete(),
        });
      }

      transaction.update(orderReference, {
        'orderStatus': 'Cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
        'cancelledBy': 'customer',
        'cancelReason': cleanReason,
        'statusTimes.cancelled': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Works out which products get stock back, from the record each product
  /// keeps of this order (reservations.<orderId>). Products that were deleted
  /// or no longer track stock are skipped.
  Future<List<_Release>> _collectReleases(
      Transaction transaction,
      String orderId,
      Map<String, dynamic> orderData,
      ) async {
    final dynamic rawLines = orderData['stockLines'];

    if (rawLines is! Map) return <_Release>[];

    final List<_Release> releases = [];

    for (final dynamic rawKey in rawLines.keys) {
      final String key = rawKey.toString();

      // Key format: <category>__<productId>. Product IDs never contain "__".
      final int split = key.lastIndexOf('__');
      if (split <= 0 || split + 2 >= key.length) continue;

      final String category = key.substring(0, split);
      final String productId = key.substring(split + 2);

      if (category.contains('/') ||
          category == 'users' ||
          category == 'categories') {
        continue;
      }

      final DocumentReference<Map<String, dynamic>> reference =
      _firestore.collection(category).doc(productId);

      final DocumentSnapshot<Map<String, dynamic>> snapshot =
      await transaction.get(reference);

      final Map<String, dynamic>? product = snapshot.data();

      if (!snapshot.exists || product == null) continue;

      final dynamic reservations = product['reservations'];
      if (reservations is! Map) continue;

      final dynamic held = reservations[orderId];
      final dynamic stock = product['stockQuantity'];

      if (held is! num || held <= 0 || stock is! num) continue;

      releases.add(_Release(reference, stock.toInt() + held.toInt()));
    }

    return releases;
  }
}