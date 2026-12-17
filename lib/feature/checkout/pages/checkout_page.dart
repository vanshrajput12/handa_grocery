import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/widgets/Widgets.dart';
import '../../address/model/address_model.dart';

import '../../../services/address_serice.dart';
import '../../../services/cart_service.dart';
import '../../../services/order_service.dart';

import '../../address/pages/address_list_page.dart';
import '../../address/pages/edit_address_page.dart';
import '../../orders/pages/order_success.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final CartService cartService = CartService();
  final OrderService orderService = OrderService();

  static const deepGreen = Color(0xFF14573A);
  static const green = Color(0xFF248A52);
  static const lightGreen = Color(0xFFEAF6ED);
  static const darkText = Color(0xFF25352A);
  static const orangeSoft = Color(0xFFFFEFDD);
  static const orangeText = Color(0xFFC25E00);

  String selectedPaymentMethod = "Cash on Delivery";

  bool isPlacingOrder = false;
  bool isLoadingAddress = true;

  // Delivery charge state
  bool isCheckingFirstOrder = true;
  bool isFirstOrder = false;

  // Address state
  StreamSubscription<List<AddressModel>>? _addressSub;
  List<AddressModel> _addresses = [];
  String? _selectedId;

  AddressModel? get _selectedAddress {
    if (_addresses.isEmpty) return null;

    for (final a in _addresses) {
      if (a.id == _selectedId) return a;
    }

    // Nothing chosen yet (or the chosen one was deleted): use default / first.
    for (final a in _addresses) {
      if (a.isDefault) return a;
    }

    return _addresses.first;
  }

  // ============================================================
  // DELIVERY CHARGE
  //   first order of the user  -> FREE
  //   items total below 50     -> Rs 10
  //   items total 50 to 100    -> Rs 5
  //   items total above 100    -> FREE
  // ============================================================

  double get _itemsTotal => cartService.totalAmount.toDouble();

  double get _deliveryCharge {
    if (isFirstOrder) return 0;

    final double total = _itemsTotal;

    if (total < 50) return 10;
    if (total <= 100) return 5;
    return 0;
  }

  double get _grandTotal => _itemsTotal + _deliveryCharge;

  String _money(double value) => "₹${value.toStringAsFixed(0)}";

  @override
  void initState() {
    super.initState();
    _initAddresses();
    _checkFirstOrder();
  }

  @override
  void dispose() {
    _addressSub?.cancel();
    super.dispose();
  }

  // ============================================================
  // FIRST ORDER CHECK
  // ============================================================

  Future<void> _checkFirstOrder() async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (mounted) setState(() => isCheckingFirstOrder = false);
      return;
    }

    bool first = false;

    try {
      // Read from the server so an offline cache can never say "no orders".
      final QuerySnapshot<Map<String, dynamic>> snap = await FirebaseFirestore
          .instance
          .collection('users')
          .doc(user.uid)
          .collection('orders')
          .limit(1)
          .get(const GetOptions(source: Source.server));

      first = snap.docs.isEmpty;
    } catch (e) {
      debugPrint('First order check failed: $e');
      first = false;
    }

    if (!mounted) return;

    setState(() {
      isFirstOrder = first;
      isCheckingFirstOrder = false;
    });
  }

  // ============================================================
  // ADDRESSES
  // ============================================================

  Future<void> _initAddresses() async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (mounted) setState(() => isLoadingAddress = false);
      return;
    }

    await _migrateLegacyAddress(user);

    if (!mounted) return;

    _addressSub = AddressService.stream().listen(
          (list) {
        if (!mounted) return;
        setState(() {
          _addresses = list;
          isLoadingAddress = false;
        });
      },
      onError: (e) {
        debugPrint('Address stream error: $e');
        if (mounted) setState(() => isLoadingAddress = false);
      },
    );
  }

  /// Copies the old users/{uid}/checkoutAddress/current into the new
  /// addresses collection (only when the user has no saved address yet).
  Future<void> _migrateLegacyAddress(User user) async {
    try {
      final AddressModel? existing = await AddressService.getDefault();
      if (existing != null) return;

      final DocumentSnapshot<Map<String, dynamic>> doc =
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('checkoutAddress')
          .doc('current')
          .get();

      final Map<String, dynamic>? data = doc.data();
      if (!doc.exists || data == null) return;

      final String line1 = data['address']?.toString() ?? '';
      if (line1.trim().isEmpty) return;

      await AddressService.save(
        AddressModel(
          label: 'Home',
          fullName: data['name']?.toString() ?? '',
          phone: data['phone']?.toString() ?? '',
          line1: line1,
          city: data['city']?.toString() ?? '',
          state: data['state']?.toString() ?? '',
          pincode: data['pincode']?.toString() ?? '',
          isDefault: true,
        ),
      );
    } catch (e) {
      debugPrint('Legacy address migration skipped: $e');
    }
  }

  Future<void> _pickAddress() async {
    final AddressModel? picked = await Navigator.push<AddressModel>(
      context,
      MaterialPageRoute(builder: (_) => const AddressListPage(selectMode: true)),
    );

    if (picked != null && mounted) {
      setState(() => _selectedId = picked.id);
    }
  }

  Future<void> _addFirstAddress() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddEditAddressPage()),
    );
    // The stream picks up the new address automatically.
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final items = cartService.items;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      body: Column(
        children: [
          _buildHeader(),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ======================================================
                  // DELIVERY ADDRESS
                  // ======================================================
                  _sectionTitle(
                    icon: Icons.location_on_outlined,
                    title: "Delivery Address",
                    subtitle: "Where should we deliver?",
                  ),

                  const SizedBox(height: 12),

                  _buildAddressSection(),

                  const SizedBox(height: 26),

                  // ======================================================
                  // PAYMENT METHOD
                  // ======================================================
                  _sectionTitle(
                    icon: Icons.payment_outlined,
                    title: "Payment Method",
                    subtitle: "Choose how you'd like to pay",
                  ),

                  const SizedBox(height: 12),

                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: lightGreen,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: green, width: 1.4),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.local_atm_rounded,
                            color: green,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selectedPaymentMethod,
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: darkText,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                "Pay when your order is delivered",
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.check_circle_rounded,
                          color: green,
                          size: 26,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 26),

                  // ======================================================
                  // ORDER SUMMARY
                  // ======================================================
                  _sectionTitle(
                    icon: Icons.shopping_bag_outlined,
                    title: "Order Summary",
                    subtitle:
                    "${cartService.itemCount} ${cartService.itemCount == 1 ? "item" : "items"} in your order",
                  ),

                  const SizedBox(height: 12),

                  _card(
                    child: Column(
                      children: [
                        ...items.map((item) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Row(
                              children: [
                                Container(
                                  width: 58,
                                  height: 58,
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Color(0xFFF1F8F2),
                                        Color(0xFFE3F1E6),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: ProductImage(
                                    path: item.product.image,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.product.text,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: darkText,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: lightGreen,
                                          borderRadius:
                                          BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          "Qty ${item.quantity}",
                                          style: GoogleFonts.poppins(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: green,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  "₹${item.totalPrice.toStringAsFixed(0)}",
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: darkText,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),

                        const Divider(color: Color(0xFFEDF1ED)),

                        const SizedBox(height: 8),

                        _priceRow("Items", _money(_itemsTotal)),

                        const SizedBox(height: 8),

                        _priceRow(
                          "Delivery",
                          isCheckingFirstOrder
                              ? "..."
                              : (_deliveryCharge == 0
                              ? "FREE"
                              : _money(_deliveryCharge)),
                          valueColor: _deliveryCharge == 0 ? green : null,
                        ),

                        const SizedBox(height: 12),

                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: lightGreen,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFD7EBDD)),
                          ),
                          child: _priceRow(
                            "Total",
                            _money(_grandTotal),
                            isTotal: true,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // ======================================================
                  // DELIVERY INFORMATION
                  // ======================================================
                  _buildDeliveryNote(),

                  // ======================================================
                  // COD INFORMATION
                  // ======================================================
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: orangeSoft,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          color: orangeText,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            "Please keep the exact order amount ready when your order is delivered.",
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              height: 1.5,
                              color: const Color(0xFF7A4A1E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),

          // ============================================================
          // PLACE ORDER BAR
          // ============================================================
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(28),
                topRight: Radius.circular(28),
              ),
              boxShadow: [
                BoxShadow(
                  color: green.withValues(alpha: 0.10),
                  blurRadius: 20,
                  offset: const Offset(0, -6),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed:
                  isPlacingOrder || isCheckingFirstOrder || items.isEmpty
                      ? null
                      : _placeOrder,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey.shade300,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                    ),
                  ),
                  child: isPlacingOrder
                      ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                      : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.check_circle_outline_rounded,
                        size: 21,
                      ),
                      const SizedBox(width: 9),
                      Text(
                        "Place Order • ${_money(_grandTotal)}",
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DELIVERY NOTE (first order banner / how to get free delivery)
  // ============================================================

  Widget _buildDeliveryNote() {
    if (isCheckingFirstOrder) return const SizedBox.shrink();

    if (isFirstOrder) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: lightGreen,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFD7EBDD)),
          ),
          child: Row(
            children: [
              const Icon(Icons.local_shipping_outlined, color: green, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Free delivery on your first order!",
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: green,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_deliveryCharge > 0) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: orangeSoft,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.local_shipping_outlined,
                color: orangeText,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Delivery is ₹10 below ₹50 and ₹5 from ₹50 to ₹100. "
                      "Order above ₹100 for free delivery.",
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    height: 1.5,
                    color: const Color(0xFF7A4A1E),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  // ============================================================
  // ADDRESS SECTION
  // ============================================================

  Widget _buildAddressSection() {
    if (isLoadingAddress) {
      return _card(
        child: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: green),
            ),
            const SizedBox(width: 10),
            Text(
              "Loading saved address...",
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      );
    }

    final AddressModel? a = _selectedAddress;

    // No address saved yet
    if (a == null) {
      return _card(
        child: Column(
          children: [
            Icon(
              Icons.location_off_outlined,
              size: 42,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 8),
            Text(
              "No delivery address yet",
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: darkText,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "Add an address to get your groceries delivered",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: _addFirstAddress,
                icon: const Icon(Icons.add, size: 20),
                label: Text(
                  "Add delivery address",
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Selected address
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: lightGreen,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_labelIcon(a.label), size: 14, color: green),
                    const SizedBox(width: 5),
                    Text(
                      a.label,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: green,
                      ),
                    ),
                  ],
                ),
              ),
              if (a.isDefault) ...[
                const SizedBox(width: 8),
                Text(
                  "Default",
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
              const Spacer(),
              TextButton(
                onPressed: _pickAddress,
                style: TextButton.styleFrom(
                  foregroundColor: green,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  "Change",
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Text(
            "${a.fullName}  •  ${a.phone}",
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: darkText,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            a.fullAddress,
            style: GoogleFonts.poppins(
              fontSize: 12,
              height: 1.5,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }

  IconData _labelIcon(String label) {
    switch (label) {
      case 'Home':
        return Icons.home_outlined;
      case 'Work':
        return Icons.work_outline;
      default:
        return Icons.location_on_outlined;
    }
  }

  // ============================================================
  // GREEN CURVED HEADER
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
                      "Checkout",
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      "Almost there! Confirm your details",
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
                  Icons.lock_outline_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // PLACE ORDER
  // ============================================================

  void _placeOrder() {
    if (_selectedAddress == null) {
      _showMessage("Please select a delivery address");
      return;
    }

    if (cartService.items.isEmpty) {
      _showMessage("Your cart is empty");
      return;
    }

    _showOrderConfirmation();
  }

  // ============================================================
  // CONFIRMATION BOTTOM SHEET
  // ============================================================

  void _showOrderConfirmation() {
    final AddressModel a = _selectedAddress!;

    // Freeze the amounts the user is confirming, so exactly these are saved.
    final double itemsTotal = _itemsTotal;
    final double fee = _deliveryCharge;
    final double total = itemsTotal + fee;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(22, 25, 22, 25),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 55,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),

                  const SizedBox(height: 25),

                  Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(
                      color: lightGreen,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.shopping_bag_outlined,
                      size: 36,
                      color: green,
                    ),
                  ),

                  const SizedBox(height: 18),

                  Text(
                    "Confirm Your Order",
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: darkText,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    "Your order will be placed with Cash on Delivery.",
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),

                  const SizedBox(height: 20),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6FAF4),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE3EEE5)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Deliver to",
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          a.fullName,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: darkText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          a.fullAddress,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            height: 1.45,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1, color: Color(0xFFE3EEE5)),
                        ),
                        _confirmationRow("Payment", "Cash on Delivery"),
                        const SizedBox(height: 8),
                        _confirmationRow("Items", _money(itemsTotal)),
                        const SizedBox(height: 8),
                        _confirmationRow(
                          "Delivery",
                          fee == 0 ? "FREE" : _money(fee),
                        ),
                        const SizedBox(height: 8),
                        _confirmationRow(
                          "Total",
                          _money(total),
                          highlight: true,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: green,
                            side: const BorderSide(color: Color(0xFFBFE0C9)),
                            minimumSize: const Size(double.infinity, 52),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          child: Text(
                            "Cancel",
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            Navigator.pop(sheetContext);
                            await _saveOrder(a, fee);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: green,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 52),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          child: Text(
                            "Confirm Order",
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // SAVE ORDER
  // ============================================================

  Future<void> _saveOrder(AddressModel a, double deliveryCharge) async {
    if (isPlacingOrder) {
      return;
    }

    setState(() {
      isPlacingOrder = true;
    });

    try {
      // FIRST: SAVE ORDER (address is copied into the order itself,
      // so old orders keep the right address even if it is edited later)
      final String orderId = await orderService.placeOrder(
        name: a.fullName,
        phone: a.phone,
        // House, street and "Near landmark" in one line
        address: a.streetAddress,
        city: a.city,
        state: a.state,
        pincode: a.pincode,
        paymentMethod: selectedPaymentMethod,
        deliveryCharge: deliveryCharge,
      );

      // SECOND: CLEAR CART
      cartService.clearCart();

      if (!mounted) {
        return;
      }

      // THIRD: GO TO SUCCESS SCREEN
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => OrderSuccessScreen(orderId: orderId)),
      );
    } catch (e) {
      debugPrint("Order error: $e");

      if (!mounted) {
        return;
      }

      _showMessage("Could not place order. Please try again.");
    } finally {
      if (mounted) {
        setState(() {
          isPlacingOrder = false;
        });
      }
    }
  }

  // ============================================================
  // WHITE CARD
  // ============================================================

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFEDF3EE)),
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

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _sectionTitle({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: lightGreen,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: green, size: 22),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: darkText,
              ),
            ),
            Text(
              subtitle,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ============================================================
  // PRICE ROW
  // ============================================================

  Widget _priceRow(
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
            fontSize: isTotal ? 16 : 13,
            fontWeight: isTotal ? FontWeight.w700 : FontWeight.w500,
            color: isTotal ? darkText : Colors.grey.shade600,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: isTotal ? 20 : 13,
            fontWeight: isTotal ? FontWeight.w800 : FontWeight.w700,
            color: valueColor ?? (isTotal ? green : darkText),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // CONFIRMATION ROW
  // ============================================================

  Widget _confirmationRow(
      String title,
      String value, {
        bool highlight = false,
      }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: highlight ? 14 : 12,
            fontWeight: FontWeight.w700,
            color: highlight ? green : darkText,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // SNACKBAR
  // ============================================================

  void _showMessage(String message) {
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
}