import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../services/order_service.dart';

class OrderDetailScreen extends StatelessWidget {
  final String orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  // Same palette as the Handa Grocery home / profile screens
  static const deepGreen = Color(0xFF14573A);
  static const green = Color(0xFF248A52);
  static const orange = Color(0xFFFF9800);
  static const darkText = Color(0xFF25352A);
  static const background = Color(0xFFF7F9F6);
  static const fieldBorder = Color(0xFFE3ECE5);
  static const lightGreen = Color(0xFFE8F3EC);

  @override
  Widget build(BuildContext context) {
    final OrderService orderService = OrderService();

    return Scaffold(
      backgroundColor: background,
      body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: orderService.getOrder(orderId),
        builder: (context, snapshot) {
          // Loading
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _stateView(
              context,
              const Center(child: CircularProgressIndicator(color: green)),
            );
          }

          // Error
          if (snapshot.hasError) {
            return _stateView(
              context,
              _errorView(context, snapshot.error.toString()),
            );
          }

          // No order
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return _stateView(context, _emptyView());
          }

          final Map<String, dynamic> order = snapshot.data!.data() ?? {};

          final List<dynamic> items = order['items'] ?? [];

          final Map<String, dynamic> deliveryAddress =
          Map<String, dynamic>.from(order['deliveryAddress'] ?? {});

          final String orderStatus =
              order['orderStatus']?.toString() ?? 'Order Placed';

          final String paymentMethod =
              order['paymentMethod']?.toString() ?? 'Cash on Delivery';

          final String paymentStatus =
              order['paymentStatus']?.toString() ?? 'Pending';

          final double totalAmount = _toDouble(order['totalAmount']);

          final int totalItems = _toInt(order['totalItems']);

          final Timestamp? createdAt = order['createdAt'] is Timestamp
              ? order['createdAt'] as Timestamp
              : null;

          return SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Column(
              children: [
                _buildHeader(context),

                // Pull content up so the status card overlaps the header
                Transform.translate(
                  offset: const Offset(0, -46),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _statusCard(
                          status: orderStatus,
                          orderId: order['orderId']?.toString() ?? orderId,
                          createdAt: createdAt,
                        ),

                        const SizedBox(height: 22),

                        _sectionTitle('Items ($totalItems)'),
                        ...items.map(
                              (item) => _productCard(
                            item: Map<String, dynamic>.from(item),
                          ),
                        ),

                        const SizedBox(height: 14),

                        _sectionTitle('Delivery Address'),
                        _addressCard(deliveryAddress),

                        const SizedBox(height: 22),

                        _sectionTitle('Payment'),
                        _paymentCard(
                          paymentMethod: paymentMethod,
                          paymentStatus: paymentStatus,
                        ),

                        const SizedBox(height: 22),

                        _sectionTitle('Order Summary'),
                        _summaryCard(
                          totalItems: totalItems,
                          totalAmount: totalAmount,
                        ),

                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // HEADER (green curved, same as home screen)
  // ============================================================

  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [deepGreen, green],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(34),
          bottomRight: Radius.circular(34),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 70),
          child: Row(
            children: [
              Material(
                color: Colors.white.withValues(alpha: 0.16),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.pop(context),
                  child: const SizedBox(
                    height: 44,
                    width: 44,
                    child: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order Details',
                      style: GoogleFonts.poppins(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Everything about your order',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Header + centered message for loading / error / empty states
  Widget _stateView(BuildContext context, Widget child) {
    return Column(
      children: [
        _buildHeader(context),
        Expanded(child: child),
      ],
    );
  }

  // ============================================================
  // SHARED CARD STYLE
  // ============================================================

  Widget _card({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
    EdgeInsetsGeometry? margin,
    double radius = 18,
  }) {
    return Container(
      width: double.infinity,
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: fieldBorder),
        boxShadow: [
          BoxShadow(
            color: darkText.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _iconTile(IconData icon, {double size = 44, Color color = green}) {
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        color: color == green ? lightGreen : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: color, size: size * 0.5),
    );
  }

  // SECTION TITLE
  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: darkText,
        ),
      ),
    );
  }

  // ============================================================
  // STATUS CARD
  // ============================================================

  Color _statusColor(String status) {
    final s = status.toLowerCase();
    if (s.contains('cancel')) return Colors.red.shade400;
    if (s.contains('ship') ||
        s.contains('out for') ||
        s.contains('pack') ||
        s.contains('process')) {
      return orange;
    }
    return green;
  }

  IconData _statusIcon(String status) {
    final s = status.toLowerCase();
    if (s.contains('cancel')) return Icons.cancel_rounded;
    if (s.contains('ship') || s.contains('out for')) {
      return Icons.local_shipping_rounded;
    }
    return Icons.check_circle_rounded;
  }

  Widget _statusCard({
    required String status,
    required String orderId,
    required Timestamp? createdAt,
  }) {
    final Color color = _statusColor(status);

    return _card(
      radius: 24,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 18),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(_statusIcon(status), color: color, size: 36),
          ),
          const SizedBox(height: 12),
          Text(
            status,
            style: GoogleFonts.poppins(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Order ID: ${_shortOrderId(orderId)}',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
          if (createdAt != null) ...[
            const SizedBox(height: 2),
            Text(
              _formatDate(createdAt.toDate()),
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // PRODUCT CARD
  // ============================================================

  Widget _productCard({required Map<String, dynamic> item}) {
    final String productName = item['productName']?.toString() ?? 'Product';
    final String image = item['image']?.toString() ?? '';
    final double price = _toDouble(item['price']);
    final int quantity = _toInt(item['quantity']);
    final double totalPrice = _toDouble(item['totalPrice']);

    return _card(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      radius: 20,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: image.isNotEmpty
                ? Image.asset(
              image,
              width: 70,
              height: 70,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return _imagePlaceholder();
              },
            )
                : _imagePlaceholder(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  productName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: darkText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '₹${price.toStringAsFixed(2)} × $quantity',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '₹${totalPrice.toStringAsFixed(2)}',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: deepGreen,
            ),
          ),
        ],
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      width: 70,
      height: 70,
      decoration: BoxDecoration(
        color: lightGreen,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Icon(Icons.shopping_bag_outlined, color: green, size: 30),
    );
  }

  // ============================================================
  // ADDRESS CARD
  // ============================================================

  Widget _addressCard(Map<String, dynamic> address) {
    final String name = address['name']?.toString() ?? '';
    final String phone = address['phone']?.toString() ?? '';
    final String fullAddress = address['address']?.toString() ?? '';
    final String city = address['city']?.toString() ?? '';
    final String state = address['state']?.toString() ?? '';
    final String pincode = address['pincode']?.toString() ?? '';

    return _card(
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _iconTile(Icons.location_on_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: darkText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(color: fieldBorder, height: 1),
          const SizedBox(height: 14),
          _addressRow(Icons.phone_outlined, phone),
          const SizedBox(height: 10),
          _addressRow(Icons.home_outlined, fullAddress),
          const SizedBox(height: 10),
          _addressRow(Icons.location_city_outlined, '$city, $state - $pincode'),
        ],
      ),
    );
  }

  Widget _addressRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: green),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: Colors.grey.shade700,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // PAYMENT CARD
  // ============================================================

  Widget _paymentCard({
    required String paymentMethod,
    required String paymentStatus,
  }) {
    final bool paid = paymentStatus.toLowerCase() == 'paid';
    final Color chipColor = paid ? green : orange;

    return _card(
      radius: 20,
      child: Row(
        children: [
          _iconTile(Icons.currency_rupee_rounded),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  paymentMethod,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: darkText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Payment: $paymentStatus',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: chipColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              paymentStatus,
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: paid ? deepGreen : const Color(0xFF9A5B00),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SUMMARY CARD
  // ============================================================

  Widget _summaryCard({required int totalItems, required double totalAmount}) {
    return _card(
      radius: 20,
      child: Column(
        children: [
          _summaryRow('Total Items', '$totalItems'),
          const SizedBox(height: 12),
          const Divider(color: fieldBorder, height: 1),
          const SizedBox(height: 12),
          _summaryRow(
            'Total Amount',
            '₹${totalAmount.toStringAsFixed(2)}',
            isTotal: true,
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String title, String value, {bool isTotal = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: isTotal ? 16 : 13,
            fontWeight: isTotal ? FontWeight.w600 : FontWeight.w400,
            color: isTotal ? darkText : Colors.grey.shade600,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: isTotal ? 20 : 14,
            fontWeight: FontWeight.w700,
            color: isTotal ? orange : darkText,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // EMPTY VIEW
  // ============================================================

  Widget _emptyView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 70,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 15),
            Text(
              'Order Not Found',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: darkText,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'This order could not be found.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // ERROR VIEW
  // ============================================================

  Widget _errorView(BuildContext context, String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 60),
            const SizedBox(height: 15),
            Text(
              'Something went wrong',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: darkText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 14,
                ),
              ),
              child: Text('Go Back', style: GoogleFonts.poppins()),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // HELPERS
  // ============================================================

  static double _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  static int _toInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static String _shortOrderId(String orderId) {
    if (orderId.length <= 12) {
      return orderId;
    }
    return '${orderId.substring(0, 6)}...${orderId.substring(orderId.length - 4)}';
  }

  static String _formatDate(DateTime date) {
    final String day = date.day.toString().padLeft(2, '0');
    final String month = date.month.toString().padLeft(2, '0');
    final String year = date.year.toString();
    final String hour = date.hour.toString().padLeft(2, '0');
    final String minute = date.minute.toString().padLeft(2, '0');

    return '$day/$month/$year • $hour:$minute';
  }
}