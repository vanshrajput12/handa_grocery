import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:handa_grocery/feature/products/pages/productDetail_page.dart';
import 'Widgets.dart';
import 'unit_box.dart';
import '../../feature/home/model/CardItem_model.dart';
import '../../services/cart_service.dart';

class HomePageCardItem extends StatelessWidget {
  final CardItemModel cardItemModel;

  const HomePageCardItem({super.key, required this.cardItemModel});

  void _addToCart(BuildContext context) {
    const primaryGreen = Color(0xFF248A52);

    final CartAddResult result = CartService().addToCart(
      cardItemModel,
      quantity: 1,
    );

    final String message = switch (result) {
      CartAddResult.added => '${cardItemModel.text} added to cart',
      CartAddResult.limitReached =>
      'Only ${cardItemModel.maxOrderable} available in stock',
      CartAddResult.outOfStock => '${cardItemModel.text} is out of stock',
    };

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.poppins(fontSize: 12),
        ),
        backgroundColor: primaryGreen,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(15),
        duration: const Duration(seconds: 1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF248A52);
    const orangeSoft = Color(0xFFFFEFDD);
    const orangeText = Color(0xFFC25E00);

    final bool inStock = cardItemModel.inStock;

    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ProductDetailScreen(product: cardItemModel),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFEDF3EE), width: 1),
          boxShadow: [
            BoxShadow(
              color: primaryGreen.withValues(alpha: 0.07),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product Image
            Expanded(
              flex: 11,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(17),
                        child: ColoredBox(
                          color: Colors.white,
                          child: ProductImage(
                            path: cardItemModel.image,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),

                    // Out of stock: fade the picture and say so
                    if (!inStock)
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(17),
                          child: ColoredBox(
                            color: Colors.white.withValues(alpha: 0.72),
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF6B756D),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'Out of stock',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Few left
                    if (cardItemModel.isLowStock)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: orangeSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Only ${cardItemModel.stockQuantity} left',
                            style: GoogleFonts.poppins(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: orangeText,
                            ),
                          ),
                        ),
                      ),

                    // Pack size, e.g. 500 g
                    if (cardItemModel.unit.isNotEmpty)
                      Positioned(
                        left: 4,
                        right: 4,
                        bottom: 4,
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: UnitBox(cardItemModel.unit),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // Product Information
            Expanded(
              flex: 9,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(13, 0, 13, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cardItemModel.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF25352A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      cardItemModel.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        height: 1.3,
                        color: const Color(0xFF89958B),
                      ),
                    ),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            cardItemModel.price,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: inStock
                                  ? primaryGreen
                                  : const Color(0xFF89958B),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),

                        // Add button: green, or grey when out of stock
                        Material(
                          color: inStock
                              ? primaryGreen
                              : const Color(0xFFE3E8E4),
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: inStock ? () => _addToCart(context) : null,
                            child: SizedBox(
                              height: 36,
                              width: 36,
                              child: Icon(
                                Icons.add_rounded,
                                color: inStock
                                    ? Colors.white
                                    : const Color(0xFF9AA59C),
                                size: 23,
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
          ],
        ),
      ),
    );
  }
}