import 'package:crystal_navigation_bar/crystal_navigation_bar.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:handa_grocery/feature/cart/pages/cart_page.dart';
import 'package:handa_grocery/feature/home/pages/home_page.dart';
import 'package:handa_grocery/feature/orders/pages/order_history_screen.dart';
import 'package:handa_grocery/feature/profile/pages/profile_page.dart';
import 'package:handa_grocery/feature/wishlist/pages/wishlist_page.dart';
import 'package:handa_grocery/services/notification_service.dart';

class BottomNav extends StatefulWidget {
  const BottomNav({super.key});

  @override
  State<BottomNav> createState() => _BottomNavState();
}

class _BottomNavState extends State<BottomNav> {
  static const int homeTab = 0;
  static const int cartTab = 1;
  static const int wishlistTab = 2;
  static const int ordersTab = 3;
  static const int profileTab = 4;

  // Tabs anyone can open. All other tabs require login.
  static const Set<int> _openTabs = {homeTab, cartTab};

  int currentIndex = homeTab;

  @override
  void initState() {
    super.initState();

    // If the app was opened by tapping a push notification, open that order
    // now that the home screen is on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.instance.openPendingIfAny();
    });
  }

  Widget _getPage() {
    switch (currentIndex) {
      case homeTab:
        return HomePage(onOpenCart: () => _onTap(cartTab));
      case cartTab:
        return CartScreen(
          embedded: true,
          onContinueShopping: () => _onTap(homeTab),
        );
      case wishlistTab:
        return WishlistPage();
      case ordersTab:
        return const OrderHistoryScreen();
      case profileTab:
        return const ProfilePage();
      default:
        return HomePage(onOpenCart: () => _onTap(cartTab));
    }
  }

  void _onTap(int index) {
    if (!_openTabs.contains(index) &&
        FirebaseAuth.instance.currentUser == null) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please login to continue.'),
        ),
      );
      return;
    }

    setState(() => currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    // Android back button: on any other tab, go back to Home first
    // instead of closing the app.
    return PopScope(
      canPop: currentIndex == homeTab,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          setState(() => currentIndex = homeTab);
        }
      },
      child: Scaffold(
        extendBody: true,
        body: _getPage(),
        bottomNavigationBar: CrystalNavigationBar(
          currentIndex: currentIndex,
          backgroundColor: Colors.transparent,
          borderWidth: 2,
          outlineBorderColor: Colors.black.withValues(alpha: 0.1),
          indicatorColor: Colors.black,
          unselectedItemColor: Colors.grey,
          onTap: _onTap,
          // The order here must match the tab numbers above.
          items: [
            // 0 - Home
            CrystalNavigationBarItem(
              icon: Icons.home,
              selectedColor: Colors.black,
            ),
            // 1 - Cart
            CrystalNavigationBarItem(
              icon: Icons.shopping_cart,
              selectedColor: Colors.black,
            ),
            // 2 - Wishlist
            CrystalNavigationBarItem(
              icon: Icons.favorite,
              selectedColor: Colors.black,
            ),
            // 3 - Orders (different icon from Cart)
            CrystalNavigationBarItem(
              icon: Icons.receipt_long,
              selectedColor: Colors.black,
            ),
            // 4 - Profile
            CrystalNavigationBarItem(
              icon: Icons.person,
              selectedColor: Colors.black,
            ),
          ],
        ),
      ),
    );
  }
}