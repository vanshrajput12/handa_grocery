import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../services/notification_service.dart';
import '../../orders/pages/order_detail_screen.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  static const deepGreen = Color(0xFF14573A);
  static const green = Color(0xFF248A52);
  static const lightGreen = Color(0xFFEAF6ED);
  static const darkText = Color(0xFF25352A);
  static const orangeSoft = Color(0xFFFFEFDD);
  static const orangeText = Color(0xFFC25E00);
  static const greySoft = Color(0xFFEFF1EF);
  static const greyText = Color(0xFF6B756D);

  final NotificationService _service = NotificationService.instance;

  Stream<QuerySnapshot<Map<String, dynamic>>>? _stream;

  bool _promoLoaded = false;
  bool _promo = true;
  bool _allowed = true;

  @override
  void initState() {
    super.initState();
    _stream = _service.notificationsStream();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final bool promo = await _service.isPromoEnabled();
      final bool allowed = await _service.notificationsAllowed();

      if (!mounted) return;

      setState(() {
        _promo = promo;
        _allowed = allowed;
        _promoLoaded = true;
      });
    } catch (e) {
      debugPrint('Notification settings failed: $e');
      if (mounted) setState(() => _promoLoaded = true);
    }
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

  Future<void> _togglePromo(bool value) async {
    setState(() => _promo = value);

    try {
      await _service.setPromoEnabled(value);
      if (mounted) {
        _snack(value ? 'Offers turned on' : 'Offers turned off');
      }
    } catch (e) {
      debugPrint('Promo toggle failed: $e');
      if (!mounted) return;
      setState(() => _promo = !value);
      _snack('Could not change this setting. Please try again.');
    }
  }

  Future<void> _markAllRead() async {
    try {
      await _service.markAllRead();
      if (mounted) _snack('All notifications marked as read');
    } catch (e) {
      debugPrint('Mark all read failed: $e');
      if (mounted) _snack('Could not update notifications.');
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
    final Stream<QuerySnapshot<Map<String, dynamic>>>? stream = _stream;

    if (stream == null) {
      return _message(
        icon: Icons.lock_outline_rounded,
        title: 'Please log in',
        subtitle: 'Log in to see your notifications.',
      );
    }

    return Column(
      children: [
        if (!_allowed) _permissionBanner(),
        _promoCard(),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: stream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                debugPrint('Notifications error: ${snapshot.error}');
                return _message(
                  icon: Icons.cloud_off_rounded,
                  title: 'Unable to load notifications',
                  subtitle: 'Please check your connection and try again.',
                  iconColor: Colors.grey.shade500,
                  onRetry: () => setState(() {
                    _stream = _service.notificationsStream();
                  }),
                );
              }

              if (!snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: green),
                );
              }

              final docs = snapshot.data!.docs;

              if (docs.isEmpty) {
                return _message(
                  icon: Icons.notifications_none_rounded,
                  title: 'No notifications yet',
                  subtitle: 'Updates about your orders will appear here.',
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                itemCount: docs.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) => _tile(docs[index]),
              );
            },
          ),
        ),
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
                      'Notifications',
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Order updates and offers',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                color: Colors.white.withValues(alpha: 0.16),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _markAllRead,
                  child: const SizedBox(
                    height: 44,
                    width: 44,
                    child: Tooltip(
                      message: 'Mark all as read',
                      child: Icon(
                        Icons.done_all_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // SETTINGS CARDS
  // ============================================================

  Widget _permissionBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: orangeSoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.notifications_off_outlined,
            color: orangeText,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Notifications are turned off for this app. Turn them on in '
                  'your phone settings to get order updates.',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                height: 1.5,
                color: const Color(0xFF7A4A1E),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _promoCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEDF3EE)),
        boxShadow: [
          BoxShadow(
            color: green.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: lightGreen,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.campaign_outlined, color: green, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Offers & promotions',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: darkText,
                  ),
                ),
                Text(
                  'Deals and announcements from Handa Grocery',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _promo,
            onChanged: _promoLoaded ? _togglePromo : null,
            thumbColor: const WidgetStatePropertyAll(Colors.white),
            trackColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                  ? green
                  : Colors.grey.shade400,
            ),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // NOTIFICATION TILE
  // ============================================================

  Widget _tile(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> data = doc.data();

    final String title = data['title']?.toString() ?? 'Notification';
    final String body = data['body']?.toString() ?? '';
    final String status = data['status']?.toString() ?? '';
    final String orderId = data['orderId']?.toString() ?? '';
    final bool unread = data['read'] != true;
    final bool cancelled = status == 'Cancelled';

    final Timestamp? createdAt =
    data['createdAt'] is Timestamp ? data['createdAt'] as Timestamp : null;

    return Dismissible(
      key: ValueKey(doc.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _service.delete(doc.id),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: orangeSoft,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: orangeText),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            if (unread) _service.markRead(doc.id);

            if (orderId.isNotEmpty) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => OrderDetailScreen(orderId: orderId),
                ),
              );
            }
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: unread ? const Color(0xFFF1F9F3) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: unread ? const Color(0xFFBFE0C9) : const Color(0xFFEDF3EE),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 44,
                  width: 44,
                  decoration: BoxDecoration(
                    color: cancelled ? greySoft : lightGreen,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    _iconFor(status),
                    color: cancelled ? greyText : green,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight:
                                unread ? FontWeight.w700 : FontWeight.w600,
                                color: darkText,
                              ),
                            ),
                          ),
                          if (unread)
                            Container(
                              height: 9,
                              width: 9,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFF9800),
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      if (body.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          body,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            height: 1.45,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        _timeAgo(createdAt),
                        style: GoogleFonts.poppins(
                          fontSize: 10.5,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _iconFor(String status) {
    switch (status) {
      case 'Confirmed':
        return Icons.check_circle_outline_rounded;
      case 'Preparing':
      case 'Ready for Pickup':
        return Icons.inventory_2_outlined;
      case 'Out for Delivery':
        return Icons.local_shipping_outlined;
      case 'Delivered':
        return Icons.check_circle_rounded;
      case 'Cancelled':
        return Icons.remove_shopping_cart_outlined;
      default:
        return Icons.receipt_long_outlined;
    }
  }

  String _timeAgo(Timestamp? timestamp) {
    if (timestamp == null) return 'Just now';

    final DateTime date = timestamp.toDate();
    final Duration diff = DateTime.now().difference(date);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays} days ago';

    return '${date.day}/${date.month}/${date.year}';
  }

  // ============================================================
  // EMPTY / ERROR
  // ============================================================

  Widget _message({
    required IconData icon,
    required String title,
    required String subtitle,
    Color iconColor = green,
    VoidCallback? onRetry,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 90,
              width: 90,
              decoration: BoxDecoration(
                color: iconColor == green
                    ? lightGreen
                    : iconColor.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 42, color: iconColor),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: darkText,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: Colors.grey.shade600,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: onRetry,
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
}