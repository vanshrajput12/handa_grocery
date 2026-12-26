import 'package:cloud_firestore/cloud_firestore.dart';

class CardItemModel {
  final String text;
  final String image;
  final String price;
  final String description;

  /// Firestore document ID and the collection (category) it belongs to.
  /// Empty for products rebuilt from older saved data, such as an old
  /// wishlist entry. [hasReference] tells whether they are set.
  final String id;
  final String category;

  /// The full Firestore document, for any extra fields.
  final Map<String, dynamic> data;

  CardItemModel({
    required this.text,
    required this.image,
    required this.price,
    this.description = '',
    this.id = '',
    this.category = '',
    this.data = const {},
  });

  /// Pack size set in the admin app, e.g. "500 g". Empty if not set.
  String get unit => (data['unit'] ?? '').toString().trim();

  bool get hasReference => id.isNotEmpty && category.isNotEmpty;

  // ============================================================
  // STOCK
  // ============================================================

  /// "Only N left" is shown at or below this many units.
  static const int lowStockLimit = 5;

  /// null means stock is not tracked for this product (always orderable).
  int? get stockQuantity {
    final dynamic value = data['stockQuantity'];

    if (value is num) {
      final int units = value.toInt();
      return units < 0 ? 0 : units;
    }

    return null;
  }

  bool get tracksStock => stockQuantity != null;

  /// false when the admin switched the product off or stock is zero.
  bool get inStock {
    if (data['isAvailable'] == false) return false;

    final int? stock = stockQuantity;
    return stock == null || stock > 0;
  }

  /// Most units a customer can buy: null = no limit, 0 = cannot be bought.
  int? get maxOrderable => inStock ? stockQuantity : 0;

  bool get isLowStock {
    final int? stock = stockQuantity;
    return inStock && stock != null && stock <= lowStockLimit;
  }

  /// Works for both number prices (20) and text prices ("150/kg").
  /// Adds the ₹ sign when it is missing.
  static String _price(dynamic v) {
    final s = (v ?? '').toString().trim();
    if (s.isEmpty) return '';
    return s.startsWith('₹') ? s : '₹$s';
  }

  factory CardItemModel.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final map = doc.data() ?? <String, dynamic>{};
    return CardItemModel(
      text: (map['text'] ?? '').toString().trim(),
      image: (map['image'] ?? '').toString().trim(),
      price: _price(map['price']),
      description: (map['description'] ?? '').toString().trim(),
      id: doc.id,
      category: doc.reference.parent.id,
      data: map,
    );
  }
}