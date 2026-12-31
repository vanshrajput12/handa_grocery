import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/Widgets.dart';
import '../../../services/invoice_service.dart';

import '../../../services/order_service.dart';
import '../services/order_policy.dart';

class _TrackStep {
  final String title;
  final String description;

  const _TrackStep(this.title, this.description);
}

class OrderTrackingScreen extends StatefulWidget {
  final String orderId;

  const OrderTrackingScreen({super.key, required this.orderId});

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  static const deepGreen = Color(0xFF14573A);
  static const green = Color(0xFF248A52);
  static const lightGreen = Color(0xFFEAF6ED);
  static const darkText = Color(0xFF25352A);
  static const orangeSoft = Color(0xFFFFEFDD);
  static const orangeText = Color(0xFFC25E00);
  static const greySoft = Color(0xFFEFF1EF);
  static const greyText = Color(0xFF6B756D);
  static const border = Color(0xFFEDF3EE);
  static const lineGrey = Color(0xFFDDE9DE);

  static const List<_TrackStep> _steps = [
    _TrackStep('Order Placed', 'We have received your order.'),
    _TrackStep('Order Confirmed', 'Your order has been accepted.'),
    _TrackStep('Preparing Your Order', 'We are packing your items.'),
    _TrackStep('Out for Delivery', 'Your order is on its way to you.'),
    _TrackStep('Delivered', 'Your order has been delivered.'),
  ];

  final OrderService _orderService = OrderService();
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _stream;
  bool _cancelling = false;
  bool _invoiceBusy = false;

  @override
  void initState() {
    super.initState();
    _loadStream();
  }

  void _loadStream() {
    try {
      _stream = _orderService.watchOrder(widget.orderId);
    } catch (e) {
      debugPrint('Order stream error: $e');
      _stream = null;
    }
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
          _buildHeader(),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final Stream<DocumentSnapshot<Map<String, dynamic>>>? stream = _stream;

    if (stream == null) {
      return _messageView(
        icon: Icons.lock_outline_rounded,
        title: 'Please log in',
        message: 'Log in again to see this order.',
        showRetry: true,
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('Order tracking error: ${snapshot.error}');
          return _messageView(
            icon: Icons.cloud_off_rounded,
            title: 'Unable to load this order',
            message: 'Please check your connection and try again.',
            showRetry: true,
          );
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: green));
        }

        final DocumentSnapshot<Map<String, dynamic>> doc = snapshot.data!;

        if (!doc.exists) {
          return _messageView(
            icon: Icons.receipt_long_outlined,
            title: 'Order Not Found',
            message: 'This order could not be found.',
          );
        }

        return _content(doc.data() ?? <String, dynamic>{});
      },
    );
  }

  Widget _content(Map<String, dynamic> order) {
    final String status = order['orderStatus']?.toString() ?? 'Order Placed';
    final String statusLower = status.trim().toLowerCase();
    final bool cancelled = statusLower.contains('cancel');
    final bool delivered = statusLower == 'delivered';
    final int current = _stepIndexFor(status);

    final Map<String, dynamic> times = order['statusTimes'] is Map
        ? Map<String, dynamic>.from(order['statusTimes'] as Map)
        : <String, dynamic>{};

    final Map<String, dynamic> address = order['deliveryAddress'] is Map
        ? Map<String, dynamic>.from(order['deliveryAddress'] as Map)
        : <String, dynamic>{};

    final Map<String, dynamic> partner = order['deliveryPartner'] is Map
        ? Map<String, dynamic>.from(order['deliveryPartner'] as Map)
        : <String, dynamic>{};

    final List<Map<String, dynamic>> items = order['items'] is List
        ? (order['items'] as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList()
        : <Map<String, dynamic>>[];

    final Timestamp? createdAt =
    order['createdAt'] is Timestamp ? order['createdAt'] as Timestamp : null;

    return ListView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
      children: [
        _summaryCard(
          status: status,
          cancelled: cancelled,
          current: current,
          createdAt: createdAt,
          total: _toDouble(order['totalAmount']),
          paymentMethod: order['paymentMethod']?.toString() ?? 'Cash on Delivery',
        ),

        const SizedBox(height: 20),

        _sectionTitle(cancelled ? 'Order Status' : 'Order Progress'),
        if (cancelled)
          _cancelledCard(order, times)
        else
          _timelineCard(
            current: current,
            delivered: delivered,
            order: order,
            times: times,
          ),

        if ((partner['name']?.toString() ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 20),
          _sectionTitle('Delivery Partner'),
          _partnerCard(partner),
        ],

        const SizedBox(height: 20),
        _sectionTitle('Delivery Address'),
        _addressCard(address),

        const SizedBox(height: 20),
        _sectionTitle('Items (${items.length})'),
        _itemsCard(items),

        const SizedBox(height: 20),
        _sectionTitle('Payment'),
        _paymentCard(order),

        // A cancelled order has nothing to bill.
        if (!cancelled) ...[
          const SizedBox(height: 20),
          _sectionTitle('Invoice'),
          _invoiceCard(order),
        ],

        const SizedBox(height: 22),
        _cancelSection(status: status, cancelled: cancelled, delivered: delivered),
      ],
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Track Order',
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Order #${_shortOrderId(widget.orderId)} • Updates automatically',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
                  Icons.local_shipping_outlined,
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
  // SUMMARY CARD
  // ============================================================

  Widget _summaryCard({
    required String status,
    required bool cancelled,
    required int current,
    required Timestamp? createdAt,
    required double total,
    required String paymentMethod,
  }) {
    final Color color = _statusColor(status);
    final String label = cancelled ? 'Order Cancelled' : _steps[current].title;

    return _card(
      radius: 24,
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: cancelled ? greySoft : color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(_statusIcon(current, cancelled), color: color, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: GoogleFonts.poppins(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Order #${_shortOrderId(widget.orderId)}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _copyOrderId,
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(Icons.copy_rounded, size: 19, color: green),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(color: Color(0xFFEDF1ED), height: 1),
          const SizedBox(height: 14),
          _infoRow(
            icon: Icons.schedule_rounded,
            title: 'Placed on',
            value: createdAt == null ? 'Just now' : _formatDate(createdAt.toDate()),
          ),
          const SizedBox(height: 10),
          _infoRow(
            icon: Icons.payments_outlined,
            title: 'Payment method',
            value: paymentMethod,
          ),
          const SizedBox(height: 10),
          _infoRow(
            icon: Icons.currency_rupee_rounded,
            title: 'Total amount',
            value: _money(total),
            valueColor: green,
            bold: true,
          ),
        ],
      ),
    );
  }

  Future<void> _copyOrderId() async {
    await Clipboard.setData(ClipboardData(text: widget.orderId));
    if (!mounted) return;
    _snack('Order ID copied');
  }

  // ============================================================
  // TIMELINE
  // ============================================================

  Widget _timelineCard({
    required int current,
    required bool delivered,
    required Map<String, dynamic> order,
    required Map<String, dynamic> times,
  }) {
    return _card(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      child: Column(
        children: List.generate(_steps.length, (i) {
          final bool done = i < current || (delivered && i == current);
          final bool isCurrent = i == current && !delivered;
          final bool last = i == _steps.length - 1;
          final DateTime? time = _stepTime(i, order, times);

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 32,
                  child: Column(
                    children: [
                      _dot(done: done, isCurrent: isCurrent),
                      if (!last)
                        Expanded(
                          child: Container(
                            width: 3,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            decoration: BoxDecoration(
                              color: i < current ? green : lineGrey,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: last ? 0 : 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                _steps[i].title,
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: (done || isCurrent)
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isCurrent
                                      ? green
                                      : (done ? darkText : Colors.grey.shade500),
                                ),
                              ),
                            ),
                            if (isCurrent) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: orangeSoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'In progress',
                                  style: GoogleFonts.poppins(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: orangeText,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (done || isCurrent) ...[
                          const SizedBox(height: 2),
                          Text(
                            _steps[i].description,
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              height: 1.4,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                        if (time != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            _formatShort(time),
                            style: GoogleFonts.poppins(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _dot({required bool done, required bool isCurrent}) {
    if (done) {
      return Container(
        width: 28,
        height: 28,
        decoration: const BoxDecoration(color: green, shape: BoxShape.circle),
        child: const Icon(Icons.check_rounded, size: 17, color: Colors.white),
      );
    }

    if (isCurrent) {
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: green, width: 3),
          boxShadow: [
            BoxShadow(
              color: green.withValues(alpha: 0.25),
              blurRadius: 0,
              spreadRadius: 4,
            ),
          ],
        ),
        child: Center(
          child: Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(
              color: green,
              shape: BoxShape.circle,
            ),
          ),
        ),
      );
    }

    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFD5E0D7), width: 2.5),
      ),
    );
  }

  // ============================================================
  // CANCELLED ORDER INFORMATION
  // ============================================================

  Widget _cancelledCard(
      Map<String, dynamic> order,
      Map<String, dynamic> times,
      ) {
    final String cancelledBy = order['cancelledBy']?.toString() ?? '';
    final String reason = order['cancelReason']?.toString().trim() ?? '';
    final String payment =
        order['paymentStatus']?.toString().trim().toLowerCase() ?? '';

    final DateTime? time = (times['cancelled'] is Timestamp
        ? times['cancelled'] as Timestamp
        : (order['updatedAt'] is Timestamp
        ? order['updatedAt'] as Timestamp
        : null))
        ?.toDate();

    final String who = cancelledBy == 'customer'
        ? 'You cancelled this order.'
        : (cancelledBy == 'admin'
        ? 'This order was cancelled by the store.'
        : 'This order was cancelled.');

    // There is no refund workflow yet, so nothing is promised here.
    final String paymentNote = payment == 'paid'
        ? 'You had already paid for this order. Please contact the store '
        'about your payment.'
        : 'No payment was taken for this order.';

    return _card(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: greySoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.remove_shopping_cart_outlined,
              color: greyText,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  who,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: darkText,
                  ),
                ),
                if (time != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    _formatDate(time),
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
                if (reason.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Reason: $reason',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      height: 1.4,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  paymentNote,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    height: 1.45,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DELIVERY PARTNER
  // ============================================================

  Widget _partnerCard(Map<String, dynamic> partner) {
    final String name = partner['name']?.toString().trim() ?? '';
    final String phone = _cleanPhone(partner['phone']?.toString() ?? '');
    final bool canCall = phone.length >= 10;

    return _card(
      child: Row(
        children: [
          _iconTile(Icons.delivery_dining_rounded),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: darkText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  canCall ? phone : 'Phone number not available',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          if (canCall)
            Material(
              color: green,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => _callPartner(phone),
                child: const SizedBox(
                  width: 46,
                  height: 46,
                  child: Icon(Icons.call_rounded, color: Colors.white, size: 22),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _callPartner(String phone) async {
    try {
      final bool opened = await launchUrl(Uri(scheme: 'tel', path: phone));

      if (!opened && mounted) {
        _snack('Could not open the phone app');
      }
    } catch (e) {
      debugPrint('Call error: $e');
      if (mounted) _snack('Could not open the phone app');
    }
  }

  // ============================================================
  // ADDRESS
  // ============================================================

  Widget _addressCard(Map<String, dynamic> address) {
    final String name = address['name']?.toString() ?? '';
    final String phone = address['phone']?.toString() ?? '';
    final String line = address['address']?.toString() ?? '';
    final String city = address['city']?.toString() ?? '';
    final String state = address['state']?.toString() ?? '';
    final String pincode = address['pincode']?.toString() ?? '';

    if (name.isEmpty && line.isEmpty) {
      return _card(
        child: Text(
          'Address not available',
          style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade600),
        ),
      );
    }

    return _card(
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
          const Divider(color: Color(0xFFEDF1ED), height: 1),
          const SizedBox(height: 14),
          if (phone.isNotEmpty) _addressRow(Icons.phone_outlined, phone),
          if (line.isNotEmpty) ...[
            const SizedBox(height: 10),
            _addressRow(Icons.home_outlined, line),
          ],
          const SizedBox(height: 10),
          _addressRow(
            Icons.location_city_outlined,
            '$city, $state - $pincode',
          ),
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
              height: 1.4,
              color: Colors.grey.shade700,
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // ITEMS
  // ============================================================

  Widget _itemsCard(List<Map<String, dynamic>> items) {
    if (items.isEmpty) {
      return _card(
        child: Text(
          'No items found for this order',
          style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade600),
        ),
      );
    }

    return _card(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: List.generate(items.length, (i) {
          final Map<String, dynamic> item = items[i];
          final String name = item['productName']?.toString() ?? 'Product';
          final String image = item['image']?.toString() ?? '';
          final double price = _toDouble(item['price']);
          final int quantity = _toInt(item['quantity']);
          final double totalPrice = _toDouble(item['totalPrice']);

          return Container(
            margin: EdgeInsets.only(bottom: i == items.length - 1 ? 0 : 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF6FAF4),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: image.isEmpty
                      ? Icon(
                    Icons.image_not_supported_outlined,
                    color: Colors.grey.shade400,
                  )
                      : ProductImage(path: image, fit: BoxFit.cover),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: darkText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_money(price)} × $quantity',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _money(totalPrice),
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: green,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  // ============================================================
  // PAYMENT
  // ============================================================

  Widget _paymentCard(Map<String, dynamic> order) {
    final String paymentStatus = order['paymentStatus']?.toString() ?? 'Pending';
    final bool paid = paymentStatus.toLowerCase() == 'paid';

    final bool hasDeliveryField = order.containsKey('deliveryCharge');
    final double deliveryCharge = _toDouble(order['deliveryCharge']);
    final double itemsTotal = _toDouble(order['itemsTotal']);
    final double total = _toDouble(order['totalAmount']);
    final int totalItems = _toInt(order['totalItems']);

    return _card(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Payment status',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: paid ? lightGreen : orangeSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  paymentStatus,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: paid ? green : orangeText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(color: Color(0xFFEDF1ED), height: 1),
          const SizedBox(height: 14),
          _summaryRow('Total items', '$totalItems'),
          if (hasDeliveryField) ...[
            const SizedBox(height: 10),
            _summaryRow('Items amount', _money(itemsTotal)),
            const SizedBox(height: 10),
            _summaryRow(
              'Delivery',
              deliveryCharge == 0 ? 'FREE' : _money(deliveryCharge),
              valueColor: deliveryCharge == 0 ? green : null,
            ),
          ],
          const SizedBox(height: 12),
          const Divider(color: Color(0xFFEDF1ED), height: 1),
          const SizedBox(height: 12),
          _summaryRow('Total amount', _money(total), isTotal: true),
        ],
      ),
    );
  }

  Widget _summaryRow(
      String title,
      String value, {
        bool isTotal = false,
        Color? valueColor,
      }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: isTotal ? 15 : 13,
            fontWeight: isTotal ? FontWeight.w700 : FontWeight.w400,
            color: isTotal ? darkText : Colors.grey.shade600,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: isTotal ? 19 : 13,
            fontWeight: isTotal ? FontWeight.w800 : FontWeight.w600,
            color: valueColor ?? (isTotal ? green : darkText),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // INVOICE
  // ============================================================

  Widget _invoiceCard(Map<String, dynamic> order) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _iconTile(Icons.picture_as_pdf_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Invoice (PDF)',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: darkText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      InvoiceService.invoiceNumber(widget.orderId, order),
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _invoiceBusy ? null : () => _previewInvoice(order),
                  icon: const Icon(Icons.print_outlined, size: 19),
                  label: Text(
                    'View / Print',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: green,
                    side: const BorderSide(color: Color(0xFFBFE0C9), width: 1.3),
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _invoiceBusy ? null : () => _shareInvoice(order),
                  icon: _invoiceBusy
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                      : const Icon(Icons.download_rounded, size: 19),
                  label: Text(
                    _invoiceBusy ? 'Preparing...' : 'Download',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: green.withValues(alpha: 0.6),
                    disabledForegroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Download / share: opens the phone's share sheet with the PDF.
  Future<void> _shareInvoice(Map<String, dynamic> order) async {
    if (_invoiceBusy) return;

    setState(() => _invoiceBusy = true);

    try {
      final bytes = await InvoiceService.build(
        orderId: widget.orderId,
        order: order,
      );

      await InvoiceService.share(bytes, widget.orderId);
    } catch (e) {
      debugPrint('Invoice error: $e');
      if (mounted) {
        _snack('Could not create the invoice. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _invoiceBusy = false);
    }
  }

  /// View / print: opens a preview with Print and Save as PDF.
  Future<void> _previewInvoice(Map<String, dynamic> order) async {
    if (_invoiceBusy) return;

    setState(() => _invoiceBusy = true);

    try {
      final bytes = await InvoiceService.build(
        orderId: widget.orderId,
        order: order,
      );

      await InvoiceService.preview(bytes, widget.orderId);
    } catch (e) {
      debugPrint('Invoice error: $e');
      if (mounted) {
        _snack('Could not create the invoice. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _invoiceBusy = false);
    }
  }

  // ============================================================
  // CANCEL
  // ============================================================

  Widget _cancelSection({
    required String status,
    required bool cancelled,
    required bool delivered,
  }) {
    if (cancelled || delivered) return const SizedBox.shrink();

    // Past the cutoff: explain instead of offering the button.
    if (!OrderPolicy.canCustomerCancel(status)) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: greySoft,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline_rounded, size: 20, color: greyText),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                OrderPolicy.tooLateMessage(status),
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  height: 1.5,
                  color: greyText,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton.icon(
            onPressed: _cancelling ? null : _confirmCancel,
            icon: _cancelling
                ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: orangeText,
              ),
            )
                : const Icon(Icons.close_rounded, size: 20),
            label: Text(
              _cancelling ? 'Cancelling...' : 'Cancel Order',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: orangeText,
              side: const BorderSide(color: Color(0xFFF2C79B), width: 1.4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'You can cancel until the store starts preparing your order.',
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 11,
            color: Colors.grey.shade500,
          ),
        ),
      ],
    );
  }

  Future<void> _confirmCancel() async {
    if (_cancelling) return;

    final String? reason = await showDialog<String>(
      context: context,
      builder: (_) => const _CancelOrderDialog(),
    );

    // Dialog dismissed or "Keep order" pressed
    if (reason == null || !mounted) return;

    setState(() => _cancelling = true);

    try {
      await _orderService.cancelOrder(widget.orderId, reason: reason);

      if (!mounted) return;
      _snack('Your order has been cancelled');
    } on OrderCancelException catch (e) {
      if (!mounted) return;
      _snack(e.message);
    } catch (e) {
      debugPrint('Cancel order error: $e');
      if (!mounted) return;
      _snack('Could not cancel the order. Please try again.');
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  // ============================================================
  // SHARED WIDGETS
  // ============================================================

  Widget _card({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
    double radius = 20,
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: green.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: darkText,
        ),
      ),
    );
  }

  Widget _iconTile(IconData icon) {
    return Container(
      height: 44,
      width: 44,
      decoration: BoxDecoration(
        color: lightGreen,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: green, size: 22),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String title,
    required String value,
    Color? valueColor,
    bool bold = false,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: green),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.poppins(
              fontSize: bold ? 15 : 12,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: valueColor ?? darkText,
            ),
          ),
        ),
      ],
    );
  }

  Widget _messageView({
    required IconData icon,
    required String title,
    required String message,
    bool showRetry = false,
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
                fontSize: 19,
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
            if (showRetry) ...[
              const SizedBox(height: 16),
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
          ],
        ),
      ),
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w500),
        ),
        backgroundColor: green,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
    );
  }

  // ============================================================
  // HELPERS
  // ============================================================

  /// Maps the status text saved by the admin panel to a timeline step.
  int _stepIndexFor(String status) {
    switch (status.trim().toLowerCase()) {
      case 'order placed':
        return 0;
      case 'confirmed':
      case 'order confirmed':
        return 1;
      case 'preparing':
      case 'ready for pickup':
      case 'preparing your order':
        return 2;
      case 'out for delivery':
        return 3;
      case 'delivered':
        return 4;
      default:
        return 0;
    }
  }

  DateTime? _stepTime(
      int index,
      Map<String, dynamic> order,
      Map<String, dynamic> times,
      ) {
    Timestamp? ts(dynamic value) => value is Timestamp ? value : null;

    Timestamp? result;

    switch (index) {
      case 0:
        result = ts(order['createdAt']);
        break;
      case 1:
        result = ts(times['confirmed']);
        break;
      case 2:
        result = ts(times['preparing']) ?? ts(times['readyForPickup']);
        break;
      case 3:
        result = ts(times['outForDelivery']);
        break;
      case 4:
        result = ts(times['delivered']);
        break;
    }

    return result?.toDate();
  }

  Color _statusColor(String status) {
    final String s = status.trim().toLowerCase();

    if (s.contains('cancel')) return greyText;
    if (s == 'delivered') return green;
    if (s.contains('out for')) return deepGreen;
    return orangeText;
  }

  IconData _statusIcon(int step, bool cancelled) {
    if (cancelled) return Icons.cancel_outlined;

    switch (step) {
      case 1:
        return Icons.check_circle_outline_rounded;
      case 2:
        return Icons.inventory_2_outlined;
      case 3:
        return Icons.local_shipping_outlined;
      case 4:
        return Icons.check_circle_rounded;
      default:
        return Icons.receipt_long_outlined;
    }
  }

  String _cleanPhone(String raw) => raw.replaceAll(RegExp(r'[^0-9+]'), '');

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _money(double value) {
    if (value == value.roundToDouble()) {
      return '₹${value.toInt()}';
    }
    return '₹${value.toStringAsFixed(2)}';
  }

  String _shortOrderId(String orderId) {
    if (orderId.length <= 8) return orderId.toUpperCase();
    return orderId.substring(0, 8).toUpperCase();
  }

  String _formatDate(DateTime date) {
    final String day = date.day.toString().padLeft(2, '0');
    final String month = date.month.toString().padLeft(2, '0');
    final String year = date.year.toString();

    return '$day/$month/$year • ${_formatTime(date)}';
  }

  String _formatShort(DateTime date) {
    const List<String> months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return '${date.day} ${months[date.month - 1]}, ${_formatTime(date)}';
  }

  String _formatTime(DateTime date) {
    final int hour = date.hour > 12
        ? date.hour - 12
        : date.hour == 0
        ? 12
        : date.hour;

    final String minute = date.minute.toString().padLeft(2, '0');
    final String period = date.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }
}

// ==============================================================
// CANCEL DIALOG: choose a reason, then confirm
// ==============================================================

class _CancelOrderDialog extends StatefulWidget {
  const _CancelOrderDialog();

  @override
  State<_CancelOrderDialog> createState() => _CancelOrderDialogState();
}

class _CancelOrderDialogState extends State<_CancelOrderDialog> {
  static const green = Color(0xFF248A52);
  static const lightGreen = Color(0xFFEAF6ED);
  static const darkText = Color(0xFF25352A);
  static const orange = Color(0xFFFF9800);
  static const orangeText = Color(0xFFC25E00);

  final TextEditingController _other = TextEditingController();

  String? _selected;
  String? _error;

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  void _submit() {
    final String? choice = _selected;

    if (choice == null) {
      setState(() => _error = 'Please select a reason');
      return;
    }

    if (choice == OrderPolicy.other) {
      final String text = _other.text.trim();

      if (text.length < 3) {
        setState(() => _error = 'Please tell us the reason');
        return;
      }

      Navigator.pop(context, 'Other: $text');
      return;
    }

    Navigator.pop(context, choice);
  }

  Widget _reasonTile(String reason) {
    final bool selected = _selected == reason;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() {
          _selected = reason;
          _error = null;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? lightGreen : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? green : const Color(0xFFE3ECE5),
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: selected ? green : Colors.grey.shade400,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  reason,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: darkText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final OutlineInputBorder normal = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFFE3ECE5)),
    );

    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        'Cancel this order?',
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w700,
          color: darkText,
        ),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Please tell us why. This cannot be undone.',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  height: 1.5,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 14),
              ...OrderPolicy.cancelReasons.map(_reasonTile),
              if (_selected == OrderPolicy.other) ...[
                const SizedBox(height: 4),
                TextField(
                  controller: _other,
                  maxLength: 100,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  style: GoogleFonts.poppins(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Write your reason',
                    hintStyle: GoogleFonts.poppins(
                      fontSize: 13,
                      color: Colors.grey.shade500,
                    ),
                    counterText: '',
                    filled: true,
                    fillColor: const Color(0xFFF7F9F6),
                    border: normal,
                    enabledBorder: normal,
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: green, width: 1.4),
                    ),
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(
                  _error!,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: orangeText,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Keep order',
            style: GoogleFonts.poppins(
              color: green,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: orange,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            'Yes, cancel order',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}