import 'package:flutter/material.dart';
import '../models/address_model.dart';
import '../services/address_service.dart';
import 'address_list_page.dart' show kPrimary;

class AddEditAddressPage extends StatefulWidget {
  final AddressModel? address; // null = add, non-null = edit
  const AddEditAddressPage({super.key, this.address});

  @override
  State<AddEditAddressPage> createState() => _AddEditAddressPageState();
}

class _AddEditAddressPageState extends State<AddEditAddressPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name, _phone, _line1, _line2, _city, _state, _pin;
  String _label = 'Home';
  bool _isDefault = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final a = widget.address;
    _name = TextEditingController(text: a?.fullName);
    _phone = TextEditingController(text: a?.phone);
    _line1 = TextEditingController(text: a?.line1);
    _line2 = TextEditingController(text: a?.line2);
    _city = TextEditingController(text: a?.city);
    _state = TextEditingController(text: a?.state);
    _pin = TextEditingController(text: a?.pincode);
    _label = a?.label ?? 'Home';
    _isDefault = a?.isDefault ?? false;
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _line1, _line2, _city, _state, _pin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await AddressService.save(AddressModel(
        id: widget.address?.id ?? '',
        label: _label,
        fullName: _name.text.trim(),
        phone: _phone.text.trim(),
        line1: _line1.text.trim(),
        line2: _line2.text.trim(),
        city: _city.text.trim(),
        state: _state.text.trim(),
        pincode: _pin.text.trim(),
        isDefault: _isDefault,
      ));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not save: $e')));
    }
  }

  InputDecoration _dec(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300)),
    enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300)),
    focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kPrimary, width: 1.4)),
  );

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    final editing = widget.address != null;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F6),
      appBar: AppBar(
        title: Text(editing ? 'Edit Address' : 'Add Address'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(
              spacing: 8,
              children: ['Home', 'Work', 'Other'].map((l) {
                return ChoiceChip(
                  label: Text(l),
                  selected: _label == l,
                  selectedColor: kPrimary.withOpacity(0.15),
                  labelStyle: TextStyle(
                      color: _label == l ? kPrimary : Colors.black87,
                      fontWeight: FontWeight.w600),
                  onSelected: (_) => setState(() => _label = l),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            TextFormField(
                controller: _name,
                decoration: _dec('Full name'),
                textCapitalization: TextCapitalization.words,
                validator: _required),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              decoration: _dec('Phone number'),
              keyboardType: TextInputType.phone,
              maxLength: 10,
              validator: (v) => RegExp(r'^[6-9]\d{9}$').hasMatch(v?.trim() ?? '')
                  ? null
                  : 'Enter a valid 10-digit number',
            ),
            const SizedBox(height: 4),
            TextFormField(
                controller: _line1,
                decoration: _dec('House no., building, street'),
                validator: _required),
            const SizedBox(height: 12),
            TextFormField(
                controller: _line2,
                decoration: _dec('Landmark / area (optional)')),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                  child: TextFormField(
                      controller: _city,
                      decoration: _dec('City'),
                      validator: _required)),
              const SizedBox(width: 12),
              Expanded(
                  child: TextFormField(
                      controller: _state,
                      decoration: _dec('State'),
                      validator: _required)),
            ]),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pin,
              decoration: _dec('Pincode'),
              keyboardType: TextInputType.number,
              maxLength: 6,
              validator: (v) => RegExp(r'^\d{6}$').hasMatch(v?.trim() ?? '')
                  ? null
                  : 'Enter a valid 6-digit pincode',
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: kPrimary,
              title: const Text('Set as default address'),
              value: _isDefault,
              onChanged: (v) => setState(() => _isDefault = v),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: _saving
                    ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.4, color: Colors.white))
                    : Text(editing ? 'Update address' : 'Save address'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}