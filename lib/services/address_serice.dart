import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;

import '../feature/address/model/address_model.dart';

/// Thrown for address problems whose message is safe to show to the user.
class AddressException implements Exception {
  const AddressException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AddressService {
  AddressService._();

  static CollectionReference<Map<String, dynamic>>? get _colOrNull {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('addresses');
  }

  static CollectionReference<Map<String, dynamic>> get _col {
    final CollectionReference<Map<String, dynamic>>? col = _colOrNull;

    if (col == null) {
      throw const AddressException('Please log in to manage your addresses.');
    }

    return col;
  }

  /// Friendly text for any error thrown by this service.
  static String messageFor(Object error) {
    if (error is AddressException) return error.message;

    if (error is FirebaseException) {
      if (error.code == 'permission-denied') {
        return 'You do not have permission to do this. Please log in again.';
      }
      if (error.code == 'unavailable') {
        return 'No internet connection. Please try again.';
      }
    }

    return 'Something went wrong. Please try again.';
  }

  /// Default address first, then newest first.
  static Stream<List<AddressModel>> stream() {
    final CollectionReference<Map<String, dynamic>>? col = _colOrNull;

    if (col == null) {
      return Stream.value(const <AddressModel>[]);
    }

    return col.orderBy('createdAt', descending: true).snapshots().map((s) {
      final List<AddressModel> list = s.docs.map(AddressModel.fromDoc).toList();

      // Not a sort: keeps the newest-first order of the rest intact.
      return [
        ...list.where((a) => a.isDefault),
        ...list.where((a) => !a.isDefault),
      ];
    });
  }

  /// Returns the default address (or null) - used by Checkout.
  static Future<AddressModel?> getDefault() async {
    final CollectionReference<Map<String, dynamic>>? col = _colOrNull;
    if (col == null) return null;

    final q = await col.where('isDefault', isEqualTo: true).limit(1).get();
    return q.docs.isEmpty ? null : AddressModel.fromDoc(q.docs.first);
  }

  /// true when the customer already has at least one saved address.
  static Future<bool> hasAny() async {
    final CollectionReference<Map<String, dynamic>>? col = _colOrNull;
    if (col == null) return false;

    final q = await col.limit(1).get();
    return q.docs.isNotEmpty;
  }

  static Future<void> save(AddressModel a) async {
    final CollectionReference<Map<String, dynamic>> col = _col;
    final bool isEdit = a.id.isNotEmpty;

    final existing = await col.limit(1).get();

    // The first address is always the default.
    bool makeDefault = a.isDefault || existing.docs.isEmpty;

    if (isEdit) {
      final current = await col.doc(a.id).get();

      if (!current.exists) {
        throw const AddressException('This address no longer exists.');
      }

      // The default address cannot be switched off here. The customer makes
      // another address the default instead, so one default always exists.
      if (current.data()?['isDefault'] == true) makeDefault = true;
    }

    final batch = FirebaseFirestore.instance.batch();

    if (makeDefault) {
      final olds = await col.where('isDefault', isEqualTo: true).get();
      for (final d in olds.docs) {
        if (d.id != a.id) batch.update(d.reference, {'isDefault': false});
      }
    }

    final Map<String, dynamic> data = {...a.toMap(), 'isDefault': makeDefault};

    if (isEdit) {
      batch.update(col.doc(a.id), data);
    } else {
      batch.set(col.doc(), {
        ...data,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  }

  static Future<void> setDefault(String id) async {
    final CollectionReference<Map<String, dynamic>> col = _col;
    final batch = FirebaseFirestore.instance.batch();

    final olds = await col.where('isDefault', isEqualTo: true).get();
    for (final d in olds.docs) {
      if (d.id != id) batch.update(d.reference, {'isDefault': false});
    }

    batch.update(col.doc(id), {'isDefault': true});
    await batch.commit();
  }

  static Future<void> delete(AddressModel a) async {
    final CollectionReference<Map<String, dynamic>> col = _col;

    final current = await col.doc(a.id).get();
    if (!current.exists) return; // already deleted

    final bool wasDefault = current.data()?['isDefault'] == true;

    final batch = FirebaseFirestore.instance.batch();
    batch.delete(col.doc(a.id));

    // Promote the newest remaining address in the same batch, so there is
    // always a default and a crash cannot leave the customer without one.
    if (wasDefault) {
      final recent =
      await col.orderBy('createdAt', descending: true).limit(2).get();
      final remaining = recent.docs.where((d) => d.id != a.id).toList();

      if (remaining.isNotEmpty) {
        batch.update(remaining.first.reference, {'isDefault': true});
      }
    }

    await batch.commit();
  }
}