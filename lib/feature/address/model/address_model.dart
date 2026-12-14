import 'package:cloud_firestore/cloud_firestore.dart';

class AddressModel {
  final String id;
  final String label; // Home / Work / Other
  final String fullName;
  final String phone;
  final String line1;
  final String line2;
  final String city;
  final String state;
  final String pincode;
  final bool isDefault;

  const AddressModel({
    this.id = '',
    required this.label,
    required this.fullName,
    required this.phone,
    required this.line1,
    this.line2 = '',
    required this.city,
    required this.state,
    required this.pincode,
    this.isDefault = false,
  });

  String get fullAddress => [
    line1,
    if (line2.isNotEmpty) line2,
    '$city, $state - $pincode',
  ].join(', ');

  Map<String, dynamic> toMap() => {
    'label': label,
    'fullName': fullName,
    'phone': phone,
    'line1': line1,
    'line2': line2,
    'city': city,
    'state': state,
    'pincode': pincode,
    'isDefault': isDefault,
  };

  factory AddressModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return AddressModel(
      id: doc.id,
      label: d['label'] ?? 'Home',
      fullName: d['fullName'] ?? '',
      phone: d['phone'] ?? '',
      line1: d['line1'] ?? '',
      line2: d['line2'] ?? '',
      city: d['city'] ?? '',
      state: d['state'] ?? '',
      pincode: d['pincode'] ?? '',
      isDefault: d['isDefault'] ?? false,
    );
  }

  AddressModel copyWith({bool? isDefault}) => AddressModel(
    id: id,
    label: label,
    fullName: fullName,
    phone: phone,
    line1: line1,
    line2: line2,
    city: city,
    state: state,
    pincode: pincode,
    isDefault: isDefault ?? this.isDefault,
  );
}