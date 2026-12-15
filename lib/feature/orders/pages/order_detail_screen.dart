import 'package:flutter/material.dart';

import 'order_tracking_screen.dart';

/// Kept so existing navigation (My Orders, Order Success) keeps working.
/// Every "View Details" / "Track Order" / "View Order" button now opens the
/// live tracking screen, which also shows the full order details.
class OrderDetailScreen extends StatelessWidget {
  final String orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context) {
    return OrderTrackingScreen(orderId: orderId);
  }
}