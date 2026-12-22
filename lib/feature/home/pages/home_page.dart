import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:handa_grocery/core/widgets/homepage_productCard_helper.dart';
import 'package:handa_grocery/feature/home/model/CardItem_model.dart';
import 'package:handa_grocery/feature/cart/pages/cart_page.dart';
import 'package:handa_grocery/feature/home/pages/see_all_item_screen.dart';
import 'package:handa_grocery/services/notification_service.dart';
import 'package:handa_grocery/services/product_service.dart';
import '../../notification/pages/notification_page.dart';

class HomePage extends StatefulWidget {
  /// Called when the cart icon in the header is tapped. The bottom navigation
  /// passes a function that switches to its Cart tab. When null, the Cart
  /// screen is opened as a separate page instead.
  final VoidCallback? onOpenCart;
  const HomePage({super.key, this.onOpenCart});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final productService = ProductService();

  static const deepGreen = Color(0xFF14573A);
  static const green = Color(0xFF248A52);
  static const orange = Color(0xFFFF9800);
  static const darkText = Color(0xFF25352A);

  late final Stream<List<String>> _categoriesStream;
  late final Stream<int> _unreadStream;

  String? _selectedCategory;
  String? _streamCategory;
  Stream<List<CardItemModel>>? _productStream;

  @override
  void initState() {
    super.initState();
    _categoriesStream = productService.streamCategories();
    _unreadStream = NotificationService.instance.unreadCount();
  }

  /// Creates the product stream only when the selected category changes.
  void _useCategory(String category) {
    if (_streamCategory != category) {
      _streamCategory = category;
      _productStream = productService.streamCategory(category);
    }
  }

  void _openCart() {
    final openCart = widget.onOpenCart;

    if (openCart != null) {
      openCart();
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => CartScreen()),
    );
  }

  void _openNotifications() {
    if (FirebaseAuth.instance.currentUser == null) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to continue.')),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationsPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      body: StreamBuilder<List<String>>(
        stream: _categoriesStream,
        builder: (context, catSnapshot) {
          final categories = catSnapshot.data ?? [];

          // If nothing is selected (or the category was deleted), pick the first
          if (categories.isNotEmpty &&
              (_selectedCategory == null ||
                  !categories.contains(_selectedCategory))) {
            _selectedCategory = categories.first;
          }
          if (_selectedCategory != null) _useCategory(_selectedCategory!);

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _buildHeader()),
              SliverToBoxAdapter(child: _buildCategories(categories)),
              SliverToBoxAdapter(child: _buildSectionTitle()),
              _buildBody(catSnapshot, categories),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody(
    AsyncSnapshot<List<String>> catSnapshot,
    List<String> categories,
  ) {
    if (catSnapshot.connectionState == ConnectionState.waiting) {
      return _messageSliver(loading: true);
    }
    if (catSnapshot.hasError) {
      return _messageSliver(text: "Error: ${catSnapshot.error}", isError: true);
    }
    if (categories.isEmpty) {
      return _messageSliver(text: "No categories yet");
    }

    return StreamBuilder<List<CardItemModel>>(
      stream: _productStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _messageSliver(loading: true);
        }
        if (snapshot.hasError) {
          return _messageSliver(
            text: "Error: ${snapshot.error}",
            isError: true,
          );
        }

        final products = snapshot.data ?? [];
        if (products.isEmpty) {
          return _messageSliver(text: "No products in this category yet");
        }

        return SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
          sliver: SliverGrid(
            delegate: SliverChildBuilderDelegate(
              (context, index) =>
                  HomePageCardItem(cardItemModel: products[index]),
              childCount: products.length,
            ),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 0.74,
            ),
          ),
        );
      },
    );
  }

  Widget _messageSliver({
    String? text,
    bool loading = false,
    bool isError = false,
  }) {
    return SliverToBoxAdapter(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: loading
              ? const CircularProgressIndicator(color: green)
              : Text(
                  text ?? "",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: isError ? Colors.red : Colors.grey.shade600,
                  ),
                ),
        ),
      ),
    );
  }

  // GREEN CURVED HEADER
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
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Handa Grocery",
                          style: GoogleFonts.poppins(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          "Fresh essentials, delivered",
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _circleButton(
                    icon: Icons.shopping_cart_outlined,
                    onTap: _openCart,
                  ),
                  const SizedBox(width: 10),
                  StreamBuilder<int>(
                    stream: _unreadStream,
                    builder: (context, snapshot) {
                      return _circleButton(
                        icon: Icons.notifications_none_rounded,
                        badge: snapshot.data ?? 0,
                        onTap: _openNotifications,
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                height: 54,
                padding: const EdgeInsets.only(left: 18, right: 5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, color: Colors.grey.shade500),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: "Search Grocery",
                          hintStyle: GoogleFonts.poppins(
                            color: Colors.grey.shade500,
                            fontSize: 14,
                          ),
                          border: InputBorder.none,
                        ),
                        style: GoogleFonts.poppins(
                          color: darkText,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Container(
                      height: 44,
                      width: 44,
                      decoration: const BoxDecoration(
                        color: orange,
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        onPressed: () {},
                        icon: const Icon(
                          Icons.tune_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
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

  Widget _circleButton({
    required IconData icon,
    required VoidCallback onTap,
    int badge = 0,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: Colors.white.withValues(alpha: 0.16),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              height: 44,
              width: 44,
              child: Icon(icon, color: Colors.white, size: 22),
            ),
          ),
        ),
        if (badge > 0)
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: orange,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: deepGreen, width: 1.5),
              ),
              child: Text(
                badge >= 10 ? '9+' : '$badge',
                style: GoogleFonts.poppins(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }

  // CATEGORY CHIPS (from Firestore)
  Widget _buildCategories(List<String> categories) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: SizedBox(
        height: 40,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: categories.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            final name = categories[index];
            final selected = name == _selectedCategory;
            return GestureDetector(
              onTap: () => setState(() {
                _selectedCategory = name;
                _useCategory(name);
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? green : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected ? green : const Color(0xFFE3ECE5),
                  ),
                ),
                child: Text(
                  name,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : darkText,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSectionTitle() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            _selectedCategory ?? "You might need",
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: darkText,
            ),
          ),
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AllProductsPage()),
              );
            },
            child: Text(
              "See more",
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: green,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
