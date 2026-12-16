import 'package:cloud_firestore/cloud_firestore.dart';

class AddressModel {
  final String id;
  final String label; // Home / Work / Other
  final String fullName;
  final String phone;
  final String line1; // House / flat no., building
  final String line2; // Street / area
  final String landmark; // optional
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
    this.landmark = '',
    required this.city,
    required this.state,
    required this.pincode,
    this.isDefault = false,
  });

  /// House, street and landmark in one line. Saved on the order so the
  /// delivery person sees the landmark too.
  String get streetAddress => [
    line1,
    if (line2.isNotEmpty) line2,
    if (landmark.isNotEmpty) 'Near $landmark',
  ].join(', ');

  String get fullAddress => '$streetAddress, $city, $state - $pincode';

  Map<String, dynamic> toMap() => {
    'label': label,
    'fullName': fullName,
    'phone': phone,
    'line1': line1,
    'line2': line2,
    'landmark': landmark,
    'city': city,
    'state': state,
    'pincode': pincode,
    'isDefault': isDefault,
  };

  static String _text(dynamic value, [String fallback = '']) {
    final String text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  factory AddressModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? {};

    return AddressModel(
      id: doc.id,
      label: _text(d['label'], 'Home'),
      fullName: _text(d['fullName']),
      phone: _text(d['phone']),
      line1: _text(d['line1']),
      line2: _text(d['line2']),
      landmark: _text(d['landmark']),
      city: _text(d['city']),
      state: _text(d['state']),
      pincode: _text(d['pincode']),
      isDefault: d['isDefault'] == true,
    );
  }

  AddressModel copyWith({bool? isDefault}) => AddressModel(
    id: id,
    label: label,
    fullName: fullName,
    phone: phone,
    line1: line1,
    line2: line2,
    landmark: landmark,
    city: city,
    state: state,
    pincode: pincode,
    isDefault: isDefault ?? this.isDefault,
  );
}