import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../feature/home/model/CardItem_model.dart';

class ProductService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Category names created in the admin panel (oldest first).
  /// The document ID is the collection name.
  Stream<List<String>> streamCategories() {
    return _db.collection('categories').snapshots().map((snapshot) {
      final docs = snapshot.docs.toList()
        ..sort((a, b) {
          final aTime = a.data()['createdAt'] as Timestamp?;
          final bTime = b.data()['createdAt'] as Timestamp?;
          return (aTime?.millisecondsSinceEpoch ?? 0)
              .compareTo(bTime?.millisecondsSinceEpoch ?? 0);
        });

      return docs
          .map((d) => d.id.trim())
          .where((name) => name.isNotEmpty)
          .toList();
    });
  }

  /// All items of ONE category (collection name = category name).
  Stream<List<CardItemModel>> streamCategory(String category) {
    return _db.collection(category).snapshots().map((snapshot) {
      final docs = snapshot.docs.toList()
        ..sort((a, b) {
          final aTime = a.data()['createdAt'] as Timestamp?;
          final bTime = b.data()['createdAt'] as Timestamp?;
          return (bTime?.millisecondsSinceEpoch ?? 0)
              .compareTo(aTime?.millisecondsSinceEpoch ?? 0);
        });

      return docs.map((doc) => CardItemModel.fromFirestore(doc)).toList();
    });
  }

  /// Items of EVERY category combined, updating live.
  /// New or deleted categories are picked up automatically.
  Stream<List<CardItemModel>> streamAllProducts() {
    late final StreamController<List<CardItemModel>> controller;
    StreamSubscription<List<String>>? categorySub;
    final Map<String, StreamSubscription<List<CardItemModel>>> productSubs = {};
    final Map<String, List<CardItemModel>> itemsByCategory = {};

    void emit() {
      if (controller.isClosed) return;
      controller.add(itemsByCategory.values.expand((list) => list).toList());
    }

    controller = StreamController<List<CardItemModel>>(
      onListen: () {
        categorySub = streamCategories().listen((categories) {
          // Stop listening to deleted categories
          final removed =
          productSubs.keys.where((c) => !categories.contains(c)).toList();
          for (final c in removed) {
            productSubs.remove(c)?.cancel();
            itemsByCategory.remove(c);
          }

          // Start listening to new categories
          for (final c in categories) {
            if (productSubs.containsKey(c)) continue;
            productSubs[c] = streamCategory(c).listen(
                  (items) {
                itemsByCategory[c] = items;
                emit();
              },
              onError: controller.addError,
            );
          }

          emit();
        }, onError: controller.addError);
      },
      onCancel: () async {
        await categorySub?.cancel();
        for (final sub in productSubs.values) {
          await sub.cancel();
        }
        productSubs.clear();
      },
    );

    return controller.stream;
  }

  // ============================================================
  // SINGLE PRODUCT (live stock on the detail page, order checks)
  // ============================================================

  /// Finds a product document by its name in any category.
  /// Used only for older saved data that does not know its document.
  Future<DocumentReference<Map<String, dynamic>>?> findReferenceByName(
      String name,
      ) async {
    final String clean = name.trim();
    if (clean.isEmpty) return null;

    final categories = await _db.collection('categories').get();

    for (final category in categories.docs) {
      final snapshot = await _db
          .collection(category.id)
          .where('text', isEqualTo: clean)
          .limit(1)
          .get();

      if (snapshot.docs.isNotEmpty) return snapshot.docs.first.reference;
    }

    return null;
  }

  /// The product's document: direct when its ID and category are known,
  /// otherwise looked up by name. null when the product no longer exists.
  Future<DocumentReference<Map<String, dynamic>>?> resolveReference(
      CardItemModel product,
      ) async {
    if (product.hasReference) {
      return _db.collection(product.category).doc(product.id);
    }

    return findReferenceByName(product.text);
  }

  /// Live updates of one product. Emits null when it is deleted.
  Stream<CardItemModel?> streamProduct(
      DocumentReference<Map<String, dynamic>> reference,
      ) {
    return reference.snapshots().map(
          (snapshot) =>
      snapshot.exists ? CardItemModel.fromFirestore(snapshot) : null,
    );
  }
}