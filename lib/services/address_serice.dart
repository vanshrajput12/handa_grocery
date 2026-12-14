import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../feature/address/model/address_model.dart';

class AddressService {
  AddressService._();

  static CollectionReference<Map<String, dynamic>> get _col {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('addresses');
  }

  /// Default address first, then newest.
  static Stream<List<AddressModel>> stream() {
    return _col.orderBy('createdAt', descending: true).snapshots().map((s) {
      final list = s.docs.map(AddressModel.fromDoc).toList();
      list.sort((a, b) => (b.isDefault ? 1 : 0) - (a.isDefault ? 1 : 0));
      return list;
    });
  }

  /// Returns the default address (or null) - handy for Checkout pre-selection.
  static Future<AddressModel?> getDefault() async {
    final q = await _col.where('isDefault', isEqualTo: true).limit(1).get();
    return q.docs.isEmpty ? null : AddressModel.fromDoc(q.docs.first);
  }

  static Future<void> save(AddressModel a) async {
    final existing = await _col.limit(1).get();
    final makeDefault = a.isDefault || existing.docs.isEmpty; // first one = default

    final batch = FirebaseFirestore.instance.batch();

    if (makeDefault) {
      final olds = await _col.where('isDefault', isEqualTo: true).get();
      for (final d in olds.docs) {
        if (d.id != a.id) batch.update(d.reference, {'isDefault': false});
      }
    }

    final data = {...a.toMap(), 'isDefault': makeDefault};
    if (a.id.isEmpty) {
      batch.set(_col.doc(), {...data, 'createdAt': FieldValue.serverTimestamp()});
    } else {
      batch.update(_col.doc(a.id), data);
    }
    await batch.commit();
  }

  static Future<void> setDefault(String id) async {
    final batch = FirebaseFirestore.instance.batch();
    final olds = await _col.where('isDefault', isEqualTo: true).get();
    for (final d in olds.docs) {
      batch.update(d.reference, {'isDefault': false});
    }
    batch.update(_col.doc(id), {'isDefault': true});
    await batch.commit();
  }

  static Future<void> delete(AddressModel a) async {
    await _col.doc(a.id).delete();
    if (a.isDefault) {
      // promote another address so there is always a default
      final next = await _col.orderBy('createdAt', descending: true).limit(1).get();
      if (next.docs.isNotEmpty) {
        await next.docs.first.reference.update({'isDefault': true});
      }
    }
  }
}