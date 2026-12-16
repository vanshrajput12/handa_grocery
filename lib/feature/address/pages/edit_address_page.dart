import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../model/address_model.dart';
import '../../../services/address_serice.dart';

class AddEditAddressPage extends StatefulWidget {
  final AddressModel? address; // null = add, non-null = edit

  const AddEditAddressPage({super.key, this.address});

  @override
  State<AddEditAddressPage> createState() => _AddEditAddressPageState();
}

class _AddEditAddressPageState extends State<AddEditAddressPage> {
  // Same palette as the Handa Grocery home / profile screens
  static const deepGreen = Color(0xFF14573A);
  static const green = Color(0xFF248A52);
  static const darkText = Color(0xFF25352A);
  static const background = Color(0xFFF7F9F6);
  static const fieldBorder = Color(0xFFE3ECE5);
  static const lightGreen = Color(0xFFE8F3EC);
  static const orangeText = Color(0xFFC25E00);

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _line1;
  late final TextEditingController _line2;
  late final TextEditingController _landmark;
  late final TextEditingController _city;
  late final TextEditingController _state;
  late final TextEditingController _pin;

  String _label = 'Home';
  bool _isDefault = false;
  bool _saving = false;

  /// true while adding the customer's very first address (always default)
  bool _isFirst = false;

  /// The default address cannot be switched off from its own form.
  bool get _lockedOn => _isFirst || (widget.address?.isDefault ?? false);

  @override
  void initState() {
    super.initState();
    final AddressModel? a = widget.address;

    _name = TextEditingController(text: a?.fullName);
    _phone = TextEditingController(text: a?.phone);
    _line1 = TextEditingController(text: a?.line1);
    _line2 = TextEditingController(text: a?.line2);
    _landmark = TextEditingController(text: a?.landmark);
    _city = TextEditingController(text: a?.city);
    _state = TextEditingController(text: a?.state);
    _pin = TextEditingController(text: a?.pincode);
    _label = a?.label ?? 'Home';
    _isDefault = a?.isDefault ?? false;

    if (a == null) _checkFirstAddress();
  }

  Future<void> _checkFirstAddress() async {
    try {
      final bool hasAny = await AddressService.hasAny();

      if (!mounted || hasAny) return;

      setState(() {
        _isFirst = true;
        _isDefault = true;
      });
    } catch (e) {
      debugPrint('First address check skipped: $e');
    }
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _phone,
      _line1,
      _line2,
      _landmark,
      _city,
      _state,
      _pin,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  SnackBar _snackBar(String message) {
    return SnackBar(
      content: Text(
        message,
        style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w500),
      ),
      backgroundColor: green,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
    );
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    // Taken before the await, so it is safe to use after the screen closes.
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool editing = widget.address != null;

    setState(() => _saving = true);

    try {
      await AddressService.save(
        AddressModel(
          id: widget.address?.id ?? '',
          label: _label,
          fullName: _name.text.trim(),
          phone: _phone.text.trim(),
          line1: _line1.text.trim(),
          line2: _line2.text.trim(),
          landmark: _landmark.text.trim(),
          city: _city.text.trim(),
          state: _state.text.trim(),
          pincode: _pin.text.trim(),
          isDefault: _lockedOn ? true : _isDefault,
        ),
      );

      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        _snackBar(editing ? 'Address updated' : 'Address saved'),
      );

      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('Save address error: $e');

      if (!mounted) return;

      setState(() => _saving = false);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(_snackBar(AddressService.messageFor(e)));
    }
  }

  // ----------------------------------------------------------
  // INPUT STYLE
  // ----------------------------------------------------------

  OutlineInputBorder _border(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  InputDecoration _dec(String label, IconData? icon) => InputDecoration(
    hintText: label,
    hintStyle: GoogleFonts.poppins(
      color: Colors.grey.shade500,
      fontSize: 14,
    ),
    prefixIcon: icon == null ? null : Icon(icon, color: green, size: 22),
    counterText: '',
    filled: true,
    fillColor: background,
    contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
    enabledBorder: _border(fieldBorder),
    border: _border(fieldBorder),
    focusedBorder: _border(green, width: 1.8),
    errorBorder: _border(orangeText),
    focusedErrorBorder: _border(orangeText, width: 1.8),
    errorStyle: GoogleFonts.poppins(fontSize: 11, color: orangeText),
  );

  Widget _field({
    required TextEditingController controller,
    required String label,
    IconData? icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    TextCapitalization capitalization = TextCapitalization.none,
    TextInputAction action = TextInputAction.next,
    int? maxLength,
    List<TextInputFormatter>? formatters,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: capitalization,
      textInputAction: action,
      maxLength: maxLength,
      inputFormatters: formatters,
      validator: validator,
      style: GoogleFonts.poppins(
        color: darkText,
        fontWeight: FontWeight.w500,
        fontSize: 14,
      ),
      decoration: _dec(label, icon),
    );
  }

  // ----------------------------------------------------------
  // VALIDATORS
  // ----------------------------------------------------------

  String? _required(String? v, String what) =>
      (v == null || v.trim().isEmpty) ? 'Please enter $what' : null;

  String? _minTwo(String? v, String what) {
    final String? empty = _required(v, what);
    if (empty != null) return empty;
    return v!.trim().length < 2 ? 'Enter a valid $what' : null;
  }

  String? _phoneValidator(String? v) =>
      RegExp(r'^[6-9]\d{9}$').hasMatch(v?.trim() ?? '')
          ? null
          : 'Enter a valid 10-digit mobile number';

  String? _pinValidator(String? v) =>
      RegExp(r'^[1-9]\d{5}$').hasMatch(v?.trim() ?? '')
          ? null
          : 'Enter a valid 6-digit PIN code';

  // ----------------------------------------------------------
  // BUILD
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final bool editing = widget.address != null;

    return Scaffold(
      backgroundColor: background,
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          children: [
            _buildHeader(editing),
            // Pull the form card up so it overlaps the header
            Transform.translate(
              offset: const Offset(0, -46),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _card(child: _buildLabelPicker()),
                      const SizedBox(height: 18),
                      _card(child: _buildContactSection()),
                      const SizedBox(height: 18),
                      _card(child: _buildAddressSection()),
                      const SizedBox(height: 18),
                      _buildDefaultSwitch(),
                      const SizedBox(height: 22),
                      _buildSaveButton(editing),
                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // HEADER
  // ----------------------------------------------------------

  Widget _buildHeader(bool editing) {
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
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 70),
          child: Row(
            children: [
              Material(
                color: Colors.white.withValues(alpha: 0.16),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.pop(context),
                  child: const SizedBox(
                    height: 44,
                    width: 44,
                    child: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      editing ? 'Edit Address' : 'Add Address',
                      style: GoogleFonts.poppins(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Where should we deliver?',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.white70,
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

  // ----------------------------------------------------------
  // SECTIONS
  // ----------------------------------------------------------

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: fieldBorder),
        boxShadow: [
          BoxShadow(
            color: darkText.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: darkText,
        ),
      ),
    );
  }

  Widget _buildLabelPicker() {
    const options = {
      'Home': Icons.home_rounded,
      'Work': Icons.work_rounded,
      'Other': Icons.location_on_rounded,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Address type'),
        Row(
          children: options.entries.map((e) {
            final bool selected = _label == e.key;
            return Padding(
              padding: const EdgeInsets.only(right: 10),
              child: GestureDetector(
                onTap: () => setState(() => _label = e.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: selected ? green : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: selected ? green : fieldBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        e.value,
                        size: 16,
                        color: selected ? Colors.white : green,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        e.key,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: selected ? Colors.white : darkText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildContactSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Contact details'),
        _field(
          controller: _name,
          label: 'Full name',
          icon: Icons.person_outline_rounded,
          capitalization: TextCapitalization.words,
          validator: (v) => _minTwo(v, 'your full name'),
        ),
        const SizedBox(height: 14),
        _field(
          controller: _phone,
          label: 'Mobile number',
          icon: Icons.phone_outlined,
          keyboardType: TextInputType.phone,
          maxLength: 10,
          formatters: [FilteringTextInputFormatter.digitsOnly],
          validator: _phoneValidator,
        ),
      ],
    );
  }

  Widget _buildAddressSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Address'),
        _field(
          controller: _line1,
          label: 'House / Flat no., building',
          icon: Icons.home_outlined,
          capitalization: TextCapitalization.sentences,
          validator: (v) => _required(v, 'your house or flat number'),
        ),
        const SizedBox(height: 14),
        _field(
          controller: _line2,
          label: 'Street / Area',
          icon: Icons.signpost_outlined,
          capitalization: TextCapitalization.sentences,
          validator: (v) => _required(v, 'your street or area'),
        ),
        const SizedBox(height: 14),
        _field(
          controller: _landmark,
          label: 'Landmark (optional)',
          icon: Icons.flag_outlined,
          capitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _field(
                controller: _city,
                label: 'City',
                icon: Icons.location_city_outlined,
                capitalization: TextCapitalization.words,
                validator: (v) => _minTwo(v, 'city'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _field(
                controller: _state,
                label: 'State',
                icon: Icons.map_outlined,
                capitalization: TextCapitalization.words,
                validator: (v) => _minTwo(v, 'state'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _field(
          controller: _pin,
          label: 'PIN code',
          icon: Icons.pin_drop_outlined,
          keyboardType: TextInputType.number,
          action: TextInputAction.done,
          maxLength: 6,
          formatters: [FilteringTextInputFormatter.digitsOnly],
          validator: _pinValidator,
        ),
      ],
    );
  }

  Widget _buildDefaultSwitch() {
    final bool locked = _lockedOn;

    String subtitle = 'Use this for all new orders';
    if (_isFirst) {
      subtitle = 'Your first address is saved as default';
    } else if (locked) {
      subtitle = 'To change it, make another address the default';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: lightGreen,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          const Icon(Icons.star_rounded, color: green, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Set as default address',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: darkText,
                  ),
                ),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: locked ? true : _isDefault,
            onChanged: locked ? null : (v) => setState(() => _isDefault = v),
            thumbColor: const WidgetStatePropertyAll(Colors.white),
            trackColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                  ? green
                  : Colors.grey.shade400,
            ),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton(bool editing) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _saving
                ? [Colors.grey.shade400, Colors.grey.shade400]
                : const [deepGreen, green],
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: _saving
              ? null
              : [
            BoxShadow(
              color: green.withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: _saving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          child: _saving
              ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: Colors.white,
            ),
          )
              : Text(
            editing ? 'Update address' : 'Save address',
            style: GoogleFonts.poppins(
              fontSize: 16,
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}