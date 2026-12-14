
import 'package:crystal_navigation_bar/crystal_navigation_bar.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:handa_grocery/feature/home/pages/home_page.dart';
import 'package:handa_grocery/feature/orders/pages/order_history_screen.dart';
import 'package:handa_grocery/feature/profile/pages/profile_page.dart';
import 'package:handa_grocery/feature/wishlist/pages/wishlist_page.dart';

class BottomNav extends StatefulWidget {
  const BottomNav({super.key});

  @override
  State<BottomNav> createState() => _BottomNavState();
}

class _BottomNavState extends State<BottomNav> {
  int currentIndex = 0;

  Widget _getPage() {
    switch (currentIndex) {
      case 0:
        return const HomePage();
      case 1:
        return const OrderHistoryScreen();
      case 2:
        return WishlistPage();
      case 3:
        return const ProfilePage();
      default:
        return const HomePage();
    }
  }

  void _onTap(int index) {
    // Home page is available to everyone.
    if (index == 0) {
      setState(() => currentIndex = index);
      return;
    }

    // Other tabs require login.
    if (FirebaseAuth.instance.currentUser == null) {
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
    return Scaffold(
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
        items: [
          CrystalNavigationBarItem(
            icon: Icons.home,
            selectedColor: Colors.black,
          ),
          CrystalNavigationBarItem(
            icon: Icons.shopping_cart,
            selectedColor: Colors.black,
          ),
          CrystalNavigationBarItem(
            icon: Icons.favorite,
            selectedColor: Colors.black,
          ),
          CrystalNavigationBarItem(
            icon: Icons.person,
            selectedColor: Colors.black,
          ),
        ],
      ),
    );
  }
}
