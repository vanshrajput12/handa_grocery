import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/widgets/Widgets.dart';
import '../../../services/order_service.dart';
import 'order_detail_screen.dart';

enum _OrderGroup { active, completed, cancelled }

/// Decides which tab an order belongs to, from its orderStatus text.
_OrderGroup _groupOf(String status) {
  final String s = status.trim().toLowerCase();

  if (s.contains('cancel')) return _OrderGroup.cancelled;

  if (s == 'delivered' || s == 'completed' || s == 'complete') {
    return _OrderGroup.completed;
  }

  return _OrderGroup.active;
}

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen>
    with SingleTickerProviderStateMixin {
  static const deepGreen = Color(0xFF14573A);
  static const green = Color(0xFF248A52);
  static const lightGreen = Color(0xFFEAF6ED);
  static const darkText = Color(0xFF25352A);
  static const orangeSoft = Color(0xFFFFEFDD);
  static const orangeText = Color(0xFFC25E00);
  static const greySoft = Color(0xFFEFF1EF);
  static const greyText = Color(0xFF6B756D);

  final OrderService _orderService = OrderService();
  late final TabController _tabController;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _ordersStream;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadStream();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _loadStream() {
    try {
      _ordersStream = _orderService.getUserOrders();
    } catch (e) {
      debugPrint('Orders stream error: $e');
      _ordersStream = null;
    }
  }

  void _openOrder(String orderId) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: orderId)),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      body: Column(
        children: [
          _buildHeader(context),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final Stream<QuerySnapshot<Map<String, dynamic>>>? stream = _ordersStream;

    if (stream == null) {
      return _errorView('Please log in to see your orders.');
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('Orders error: ${snapshot.error}');
          return _errorView('Unable to load your orders.');
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: green));
        }

        final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs =
            snapshot.data!.docs;

        if (docs.isEmpty) {
          return _emptyView(
            icon: Icons.shopping_bag_outlined,
            title: 'No Orders Yet',
            message: 'Your orders will appear here once you place one.',
          );
        }

        final List<QueryDocumentSnapshot<Map<String, dynamic>>> active = [];
        final List<QueryDocumentSnapshot<Map<String, dynamic>>> completed = [];
        final List<QueryDocumentSnapshot<Map<String, dynamic>>> cancelled = [];

        for (final doc in docs) {
          final String status =
              doc.data()['orderStatus']?.toString() ?? 'Order Placed';

          switch (_groupOf(status)) {
            case _OrderGroup.active:
              active.add(doc);
              break;
            case _OrderGroup.completed:
              completed.add(doc);
              break;
            case _OrderGroup.cancelled:
              cancelled.add(doc);
              break;
          }
        }

        return Column(
          children: [
            _buildTabBar(
              activeCount: active.length,
              completedCount: completed.length,
              cancelledCount: cancelled.length,
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _ordersList(active, _OrderGroup.active),
                  _ordersList(completed, _OrderGroup.completed),
                  _ordersList(cancelled, _OrderGroup.cancelled),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader(BuildContext context) {
    final bool canPop = Navigator.of(context).canPop();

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
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Row(
            children: [
              if (canPop) ...[
                Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.pop(context),
                    child: const SizedBox(
                      height: 44,
                      width: 44,
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: darkText,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'My Orders',
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Track and manage your orders',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                height: 44,
                width: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.receipt_long_outlined,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // TABS
  // ============================================================

  Widget _buildTabBar({
    required int activeCount,
    required int completedCount,
    required int cancelledCount,
  }) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEDF3EE)),
      ),
      child: TabBar(
        controller: _tabController,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        splashBorderRadius: BorderRadius.circular(14),
        labelPadding: EdgeInsets.zero,
        indicator: BoxDecoration(
          color: green,
          borderRadius: BorderRadius.circular(14),
        ),
        labelColor: Colors.white,
        unselectedLabelColor: darkText,
        labelStyle: GoogleFonts.poppins(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: GoogleFonts.poppins(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
        tabs: [
          Tab(height: 38, text: 'Active ($activeCount)'),
          Tab(height: 38, text: 'Completed ($completedCount)'),
          Tab(height: 38, text: 'Cancelled ($cancelledCount)'),
        ],
      ),
    );
  }

  Widget _ordersList(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
      _OrderGroup group,
      ) {
    if (docs.isEmpty) {
      switch (group) {
        case _OrderGroup.active:
          return _emptyView(
            icon: Icons.local_shipping_outlined,
            title: 'No Active Orders',
            message: 'Orders that are on their way will show up here.',
          );
        case _OrderGroup.completed:
          return _emptyView(
            icon: Icons.check_circle_outline_rounded,
            title: 'No Completed Orders',
            message: 'Delivered orders will show up here.',
          );
        case _OrderGroup.cancelled:
          return _emptyView(
            icon: Icons.remove_shopping_cart_outlined,
            title: 'No Cancelled Orders',
            message: 'You have not cancelled any orders.',
          );
      }
    }

    return ListView.builder(
      // Bottom space keeps the last order card clear of the floating
      // bottom navigation bar.
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      itemCount: docs.length,
      itemBuilder: (context, index) {
        final doc = docs[index];
        return KeyedSubtree(
          key: ValueKey(doc.id),
          child: _orderCard(doc, group),
        );
      },
    );
  }

  // ============================================================
  // ORDER CARD
  // ============================================================

  Widget _orderCard(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      _OrderGroup group,
      ) {
    final Map<String, dynamic> order = doc.data();
    final String orderId = doc.id;

    final String orderStatus =
        order['orderStatus']?.toString() ?? 'Order Placed';
    final String paymentStatus =
        order['paymentStatus']?.toString() ?? 'Pending';
    final String paymentMethod =
        order['paymentMethod']?.toString() ?? 'Cash on Delivery';

    final double totalAmount = _toDouble(order['totalAmount']);
    final bool hasDeliveryField = order.containsKey('deliveryCharge');
    final double deliveryCharge = _toDouble(order['deliveryCharge']);

    final List<Map<String, dynamic>> items = order['items'] is List
        ? (order['items'] as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList()
        : <Map<String, dynamic>>[];

    final Timestamp? createdAt =
    order['createdAt'] is Timestamp ? order['createdAt'] as Timestamp : null;

    final bool cancelled = group == _OrderGroup.cancelled;

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFEDF3EE)),
        boxShadow: [
          BoxShadow(
            color: green.withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: cancelled ? greySoft : lightGreen,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.shopping_bag_outlined,
                    color: cancelled ? greyText : green,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Order #${_shortOrderId(orderId)}',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: darkText,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        createdAt == null
                            ? 'Just now'
                            : _formatDate(createdAt.toDate()),
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                _statusBadge(orderStatus),
              ],
            ),

            const SizedBox(height: 14),
            const Divider(color: Color(0xFFEDF1ED), height: 1),
            const SizedBox(height: 14),

            // PRODUCT THUMBNAILS + SUMMARY
            if (items.isNotEmpty) ...[
              _thumbnails(items),
              const SizedBox(height: 10),
              Text(
                _itemsSummary(items),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: darkText,
                ),
              ),
              const SizedBox(height: 14),
            ],

            // INFO ROWS
            _infoRow(
              icon: Icons.shopping_cart_outlined,
              title: 'Products',
              value: '${items.length}',
            ),
            const SizedBox(height: 9),
            _infoRow(
              icon: Icons.payment_outlined,
              title: 'Payment',
              value: paymentMethod,
            ),
            const SizedBox(height: 9),
            _infoRow(
              icon: Icons.verified_outlined,
              title: 'Payment Status',
              value: paymentStatus,
              valueColor: _paymentStatusColor(paymentStatus),
            ),
            if (hasDeliveryField) ...[
              const SizedBox(height: 9),
              _infoRow(
                icon: Icons.local_shipping_outlined,
                title: 'Delivery',
                value: deliveryCharge == 0
                    ? 'FREE'
                    : '₹${deliveryCharge.toStringAsFixed(0)}',
                valueColor: deliveryCharge == 0 ? green : null,
              ),
            ],

            const SizedBox(height: 15),

            // TOTAL
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cancelled ? greySoft : lightGreen,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: cancelled
                      ? const Color(0xFFE2E6E2)
                      : const Color(0xFFD7EBDD),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total Amount',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: darkText,
                    ),
                  ),
                  Text(
                    '₹${totalAmount.toStringAsFixed(0)}',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: cancelled ? greyText : green,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // FULL ORDER ID
            Row(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 15,
                  color: Colors.grey.shade500,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Order ID: $orderId',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // BUTTONS
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openOrder(orderId),
                    icon: const Icon(Icons.receipt_long_outlined, size: 18),
                    label: Text(
                      'View Details',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: green,
                      side: const BorderSide(
                        color: Color(0xFFBFE0C9),
                        width: 1.3,
                      ),
                      minimumSize: const Size(0, 46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                if (group == _OrderGroup.active) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _openOrder(orderId),
                      icon: const Icon(Icons.local_shipping_outlined, size: 18),
                      label: Text(
                        'Track Order',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: green,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size(0, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // THUMBNAILS
  // ============================================================

  Widget _thumbnails(List<Map<String, dynamic>> items) {
    const int maxShown = 4;
    final List<Map<String, dynamic>> shown = items.take(maxShown).toList();
    final int extra = items.length - shown.length;

    return Row(
      children: [
        ...shown.map((item) {
          final String image = item['image']?.toString() ?? '';

          return Container(
            width: 52,
            height: 52,
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: const Color(0xFFF6FAF4),
              borderRadius: BorderRadius.circular(13),
            ),
            child: image.isEmpty
                ? Icon(
              Icons.image_not_supported_outlined,
              size: 20,
              color: Colors.grey.shade400,
            )
                : ProductImage(path: image, fit: BoxFit.cover),
          );
        }),
        if (extra > 0)
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: lightGreen,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              '+$extra',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: green,
              ),
            ),
          ),
      ],
    );
  }

  String _itemsSummary(List<Map<String, dynamic>> items) {
    final String first = items.first['productName']?.toString() ?? 'Product';

    if (items.length == 1) return first;

    final int others = items.length - 1;
    return '$first and $others more ${others == 1 ? 'item' : 'items'}';
  }

  // ============================================================
  // STATUS BADGE
  // ============================================================

  Widget _statusBadge(String status) {
    Color background;
    Color foreground;

    final _OrderGroup group = _groupOf(status);

    if (group == _OrderGroup.completed) {
      background = lightGreen;
      foreground = green;
    } else if (group == _OrderGroup.cancelled) {
      background = greySoft;
      foreground = greyText;
    } else if (status.toLowerCase().contains('out for')) {
      background = const Color(0xFFE3F4EE);
      foreground = deepGreen;
    } else {
      background = orangeSoft;
      foreground = orangeText;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: GoogleFonts.poppins(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
      ),
    );
  }

  // ============================================================
  // INFO ROW
  // ============================================================

  Widget _infoRow({
    required IconData icon,
    required String title,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 17, color: green),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: Colors.grey.shade600,
            ),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: valueColor ?? darkText,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // EMPTY / ERROR
  // ============================================================

  Widget _emptyView({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: const BoxDecoration(
                color: lightGreen,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 42, color: green),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: darkText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorView(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 58,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 15),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 15),
            ElevatedButton(
              onPressed: () => setState(_loadStream),
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                'Try Again',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // HELPERS
  // ============================================================

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  String _shortOrderId(String orderId) {
    if (orderId.length <= 8) return orderId.toUpperCase();
    return orderId.substring(0, 8).toUpperCase();
  }

  String _formatDate(DateTime date) {
    final String day = date.day.toString().padLeft(2, '0');
    final String month = date.month.toString().padLeft(2, '0');
    final String year = date.year.toString();

    final int hour = date.hour > 12
        ? date.hour - 12
        : date.hour == 0
        ? 12
        : date.hour;

    final String minute = date.minute.toString().padLeft(2, '0');
    final String period = date.hour >= 12 ? 'PM' : 'AM';

    return '$day/$month/$year • $hour:$minute $period';
  }

  Color _paymentStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
        return green;
      case 'pending':
        return orangeText;
      default:
        return greyText;
    }
  }
}