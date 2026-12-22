import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:handa_grocery/feature/home/model/CardItem_model.dart';
import 'package:handa_grocery/feature/orders/pages/order_history_screen.dart';
import 'package:handa_grocery/feature/payments/pages/payment_methods_page.dart';
import 'package:handa_grocery/services/notification_service.dart';
import 'package:handa_grocery/services/order_service.dart';
import 'package:handa_grocery/services/wishlist_service.dart';
import '../../auth/pages/auth_view.dart';
import '../../address/pages/address_list_page.dart';
import '../../notification/pages/notification_page.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  static const deepGreen = Color(0xFF14573A);
  static const green = Color(0xFF248A52);
  static const lightGreen = Color(0xFFE8F3EC);
  static const darkText = Color(0xFF25352A);
  static const amber = Color(0xFFFFB300);
  static const orange = Color(0xFFFF9800);
  static const lightOrange = Color(0xFFFFF1D6);
  static const fieldBorder = Color(0xFFE3ECE5);

  @override
  Widget build(BuildContext context) {
    final User? currentUser = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Column(
          children: [
            // ================= HEADER + FLOATING STATS =================
            Stack(
              clipBehavior: Clip.none,
              children: [
                _buildHeader(currentUser),

                // FLOATING STATS CARD
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: -38,
                  child: _statsCard(),
                ),
              ],
            ),

            const SizedBox(height: 62),

            // ================= MENU =================
            Padding(
              // Extra bottom space so the floating bottom nav never covers
              // the last items
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
              child: Column(
                children: [
                  _FadeSlide(
                    index: 0,
                    child: _menuGroup(
                      title: "Account",
                      tiles: [
                        _menuTile(
                          icon: Icons.shopping_bag_outlined,
                          title: "My Orders",
                          subtitle: "View your recent orders",
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const OrderHistoryScreen(),
                            ),
                          ),
                        ),
                        _menuTile(
                          icon: Icons.location_on_outlined,
                          title: "Delivery Address",
                          subtitle: "Manage your delivery addresses",
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AddressListPage(),
                            ),
                          ),
                        ),
                        _menuTile(
                          icon: Icons.credit_card_outlined,
                          title: "Payment Methods",
                          subtitle: "Manage your payment options",
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PaymentMethodsPage(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  _FadeSlide(
                    index: 1,
                    child: _menuGroup(
                      title: "Preferences",
                      tiles: [
                        _menuTile(
                          icon: Icons.notifications_none_rounded,
                          title: "Notifications",
                          subtitle: "Manage notification settings",
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const NotificationsPage(),
                            ),
                          ),
                        ),
                        _menuTile(
                          icon: Icons.language_rounded,
                          title: "Language",
                          subtitle: "App language",
                          trailingText: "English",
                          onTap: () {
                            // Language
                          },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  _FadeSlide(
                    index: 2,
                    child: _menuGroup(
                      title: "Support",
                      tiles: [
                        _menuTile(
                          icon: Icons.help_outline_rounded,
                          title: "Help & Support",
                          subtitle: "Get help with your account",
                          onTap: () {
                            // Help
                          },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // ================= LOGOUT =================
                  _FadeSlide(index: 3, child: _logoutTile(context)),

                  const SizedBox(height: 28),

                  // ================= FOOTER =================
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: lightGreen,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.eco_outlined, size: 15, color: green),
                        const SizedBox(width: 6),
                        Text(
                          "Handa Grocery • Online Shopping",
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: green,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================= HEADER =================
  Widget _buildHeader(User? currentUser) {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(36),
        bottomRight: Radius.circular(36),
      ),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [deepGreen, green],
          ),
        ),
        child: Stack(
          children: [
            Positioned(top: -45, right: -35, child: _decorCircle(160)),
            Positioned(bottom: -55, left: -45, child: _decorCircle(140)),
            Positioned(top: 120, left: -20, child: _decorCircle(60)),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 62),
                child: Column(
                  children: [
                    Align(alignment: Alignment.centerLeft),
                    const SizedBox(height: 16),

                    // AVATAR + NAME + EMAIL (live from Firestore)
                    StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      stream: currentUser == null
                          ? null
                          : FirebaseFirestore.instance
                                .collection('users')
                                .doc(currentUser.uid)
                                .snapshots(),
                      builder: (context, snapshot) {
                        String name = currentUser?.displayName ?? "User";
                        String email = currentUser?.email ?? "No email";

                        if (snapshot.hasData && snapshot.data!.exists) {
                          final data = snapshot.data!.data();

                          if (data != null) {
                            final firestoreName = data['name']?.toString();
                            final firestoreEmail = data['email']?.toString();

                            if (firestoreName != null &&
                                firestoreName.isNotEmpty) {
                              name = firestoreName;
                            }

                            if (firestoreEmail != null &&
                                firestoreEmail.isNotEmpty) {
                              email = firestoreEmail;
                            }
                          }
                        }

                        final String initial = name.trim().isEmpty
                            ? "U"
                            : name.trim()[0].toUpperCase();

                        return Column(
                          children: [
                            _avatar(initial),
                            const SizedBox(height: 12),
                            Text(
                              name,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 6),
                            _emailChip(email),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 14),

                    // EDIT PROFILE
                    SizedBox(
                      height: 40,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          // Edit profile
                        },
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: Text(
                          "Edit Profile",
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          foregroundColor: deepGreen,
                          backgroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Avatar with soft ring, initial letter and camera badge
  Widget _avatar(String initial) {
    return SizedBox(
      height: 108,
      width: 108,
      child: Stack(
        children: [
          Container(
            height: 104,
            width: 104,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.22),
            ),
            alignment: Alignment.center,
            child: Container(
              height: 88,
              width: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Text(
                initial,
                style: GoogleFonts.poppins(
                  fontSize: 38,
                  fontWeight: FontWeight.w700,
                  color: green,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 4,
            right: 4,
            child: Container(
              height: 32,
              width: 32,
              decoration: BoxDecoration(
                color: amber,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                size: 15,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emailChip(String email) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.mail_outline_rounded, size: 15, color: Colors.white),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              email,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(fontSize: 12.5, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // ================= DECORATIVE CIRCLE =================
  Widget _decorCircle(double size) {
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.07),
      ),
    );
  }

  // ================= STATS CARD =================
  Widget _statsCard() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: fieldBorder),
        boxShadow: [
          BoxShadow(
            color: deepGreen.withValues(alpha: 0.16),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: OrderService().getUserOrders(),
              builder: (context, snapshot) {
                final count = snapshot.data?.docs.length ?? 0;
                return _statItem(
                  icon: Icons.shopping_bag_outlined,
                  value: "$count",
                  label: "Orders",
                  iconColor: green,
                  tileColor: lightGreen,
                );
              },
            ),
          ),
          Container(height: 38, width: 1, color: const Color(0xFFE6EEE8)),
          Expanded(
            child: StreamBuilder<List<CardItemModel>>(
              stream: WishlistService().getWishlist(),
              builder: (context, snapshot) {
                final count = snapshot.data?.length ?? 0;
                return _statItem(
                  icon: Icons.favorite_border_rounded,
                  value: "$count",
                  label: "Wishlist",
                  iconColor: orange,
                  tileColor: lightOrange,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _statItem({
    required IconData icon,
    required String value,
    required String label,
    required Color iconColor,
    required Color tileColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          height: 42,
          width: 42,
          decoration: BoxDecoration(
            color: tileColor,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: iconColor, size: 21),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: darkText,
                height: 1.1,
              ),
            ),
            Text(
              label,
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

  // ================= MENU GROUP (one card, divided rows) =================
  Widget _menuGroup({required String title, required List<Widget> tiles}) {
    final List<Widget> rows = [];

    for (int i = 0; i < tiles.length; i++) {
      rows.add(tiles[i]);
      if (i != tiles.length - 1) {
        rows.add(
          const Padding(
            padding: EdgeInsets.only(left: 72, right: 16),
            child: Divider(height: 1, color: Color(0xFFEDF1ED)),
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Row(
            children: [
              Container(
                height: 16,
                width: 4,
                decoration: BoxDecoration(
                  color: orange,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: darkText,
                ),
              ),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: fieldBorder),
            boxShadow: [
              BoxShadow(
                color: green.withValues(alpha: 0.07),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Column(children: rows),
          ),
        ),
      ],
    );
  }

  Widget _menuTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    String? trailingText,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: lightGreen,
        highlightColor: lightGreen.withValues(alpha: 0.5),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                height: 44,
                width: 44,
                decoration: BoxDecoration(
                  color: lightGreen,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: green, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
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
              ),
              if (trailingText != null) ...[
                Text(
                  trailingText,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: green,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Container(
                height: 26,
                width: 26,
                decoration: const BoxDecoration(
                  color: Color(0xFFF1F6F2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ================= LOGOUT TILE =================
  Widget _logoutTile(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFF3DCDC)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => _showLogoutDialog(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  height: 44,
                  width: 44,
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.logout_rounded, color: Colors.red.shade600),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    "Logout",
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.red.shade600,
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: Colors.red.shade200,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ================= LOGOUT DIALOG =================
  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            "Logout?",
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w700,
              color: darkText,
            ),
          ),
          content: Text(
            "Are you sure you want to logout from Handa Grocery?",
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.grey.shade700,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                "Cancel",
                style: GoogleFonts.poppins(
                  color: green,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                try {
                  Navigator.pop(dialogContext);

                  // Stop notifications for this account on this phone.
                  // Must run while the customer is still logged in.
                  await NotificationService.instance.unregisterDevice();

                  await FirebaseAuth.instance.signOut();

                  if (!context.mounted) return;

                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (context) => const AuthPage()),
                    (route) => false,
                  );
                } catch (e) {
                  if (!context.mounted) return;

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("Logout failed: $e"),
                      backgroundColor: green,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                "Logout",
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Fades and slides a section up when the screen opens.
/// Higher [index] values appear slightly later, so sections stagger in.
class _FadeSlide extends StatelessWidget {
  final Widget child;
  final int index;

  const _FadeSlide({required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 450 + index * 130),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 24 * (1 - value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
