import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/cart_service.dart';

/// Thrown when an order cannot be cancelled. The message is safe to show.
class OrderCancelException implements Exception {
  const OrderCancelException(this.message);

  final String message;

  @override
  String toString() => message;
}

class OrderService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  OrderService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  // ============================================================
  // PLACE ORDER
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

    if (cartService.items.isEmpty) {
      throw Exception("Your cart is empty");
    }

    final orderReference = _firestore
        .collection('users')
        .doc(user.uid)
        .collection('orders')
        .doc();

    final List<Map<String, dynamic>> items =
    cartService.items.map((item) {
      return {
        'productName': item.product.text,
        'unit': item.product.unit,
        'price': item.unitPrice,
        'quantity': item.quantity,
        'totalPrice': item.totalPrice,
        'image': item.product.image,
      };
    }).toList();

    // Items total (without delivery) and the final amount to collect.
    final double itemsTotal = cartService.totalAmount.toDouble();
    final double grandTotal = itemsTotal + deliveryCharge;

    final Map<String, dynamic> orderData = {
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

    await orderReference.set(orderData);

    return orderReference.id;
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
  // Allowed only while the order is still "Order Placed". The status is
  // re-read inside a transaction, so if the store confirmed the order a
  // moment ago the customer gets a clear message instead of overwriting it.
  // The Firestore rules enforce the same restriction on the server.
  // ============================================================

  Future<void> cancelOrder(String orderId, {String reason = ''}) async {
    final User? user = _auth.currentUser;

    if (user == null) {
      throw const OrderCancelException('Please log in again.');
    }

    final DocumentReference<Map<String, dynamic>> reference = _firestore
        .collection('users')
        .doc(user.uid)
        .collection('orders')
        .doc(orderId);

    await _firestore.runTransaction((transaction) async {
      final DocumentSnapshot<Map<String, dynamic>> snapshot =
      await transaction.get(reference);

      final Map<String, dynamic>? data = snapshot.data();

      if (!snapshot.exists || data == null) {
        throw const OrderCancelException('This order could not be found.');
      }

      final String status = (data['orderStatus'] ?? '').toString();

      if (status == 'Cancelled') {
        throw const OrderCancelException('This order is already cancelled.');
      }

      if (status != 'Order Placed') {
        throw OrderCancelException(
          'This order is already $status and can no longer be cancelled.',
        );
      }

      final Map<String, dynamic> updates = {
        'orderStatus': 'Cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
        'cancelledBy': 'customer',
        'statusTimes.cancelled': FieldValue.serverTimestamp(),
      };

      final String cleanReason = reason.trim();
      if (cleanReason.isNotEmpty) {
        updates['cancelReason'] = cleanReason;
      }

      transaction.update(reference, updates);
    });
  }
}