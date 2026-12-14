import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../models/address_model.dart';
import '../../../services/address_serice.dart';
import 'edit_address_page.dart';

// App green (kept here in case other files import kPrimary)
const Color kPrimary = Color(0xFF248A52);

class AddressListPage extends StatelessWidget {
  /// true when opened from Checkout: tapping a card returns it via Navigator.pop
  final bool selectMode;
  const AddressListPage({super.key, this.selectMode = false});

  // Same palette as the Handa Grocery home / profile screens
  static const deepGreen = Color(0xFF14573A);
  static const green = Color(0xFF248A52);
  static const darkText = Color(0xFF25352A);
  static const background = Color(0xFFF7F9F6);
  static const fieldBorder = Color(0xFFE3ECE5);
  static const lightGreen = Color(0xFFE8F3EC);

  // ----------------------------------------------------------
  // ACTIONS
  // ----------------------------------------------------------

  Future<void> _confirmDelete(BuildContext context, AddressModel a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Delete address?',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w700,
            color: darkText,
          ),
        ),
        content: Text(
          a.fullAddress,
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: Colors.grey.shade700,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              'Delete',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: Colors.red.shade400,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await AddressService.delete(a);
  }

  void _openForm(BuildContext context, [AddressModel? a]) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AddEditAddressPage(address: a)),
    );
  }

  IconData _icon(String label) => switch (label) {
    'Home' => Icons.home_rounded,
    'Work' => Icons.work_rounded,
    _ => Icons.location_on_rounded,
  };

  // ----------------------------------------------------------
  // BUILD
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: Column(
        children: [
          _buildHeader(context),
          Expanded(
            child: StreamBuilder<List<AddressModel>>(
              stream: AddressService.stream(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return _message(
                    icon: Icons.error_outline_rounded,
                    title: 'Something went wrong',
                    subtitle: '${snap.error}',
                    iconColor: Colors.red.shade400,
                  );
                }
                if (!snap.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: green),
                  );
                }

                final list = snap.data!;
                if (list.isEmpty) {
                  return _message(
                    icon: Icons.location_off_outlined,
                    title: 'No addresses yet',
                    subtitle: 'Add one to get your groceries delivered',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (context, i) => _addressCard(context, list[i]),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildAddButton(context),
    );
  }

  // ----------------------------------------------------------
  // HEADER
  // ----------------------------------------------------------

  Widget _buildHeader(BuildContext context) {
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
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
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
                      selectMode ? 'Select Address' : 'Delivery Address',
                      style: GoogleFonts.poppins(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      selectMode
                          ? 'Tap an address to deliver here'
                          : 'Manage your delivery addresses',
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
  // ADDRESS CARD
  // ----------------------------------------------------------

  Widget _addressCard(BuildContext context, AddressModel a) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: selectMode ? () => Navigator.pop(context, a) : null,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: a.isDefault ? green : fieldBorder,
              width: a.isDefault ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: darkText.withValues(alpha: 0.05),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 46,
                width: 46,
                decoration: BoxDecoration(
                  color: lightGreen,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(_icon(a.label), color: green, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          a.label,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: darkText,
                          ),
                        ),
                        if (a.isDefault) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: lightGreen,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'Default',
                              style: GoogleFonts.poppins(
                                color: deepGreen,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${a.fullName}  •  ${a.phone}',
                      style: GoogleFonts.poppins(
                        color: Colors.grey.shade700,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      a.fullAddress,
                      style: GoogleFonts.poppins(
                        color: Colors.grey.shade600,
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert_rounded, color: Colors.grey.shade600),
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                onSelected: (v) {
                  if (v == 'edit') _openForm(context, a);
                  if (v == 'default') AddressService.setDefault(a.id);
                  if (v == 'delete') _confirmDelete(context, a);
                },
                itemBuilder: (_) => [
                  _menuItem('edit', 'Edit', Icons.edit_outlined, green),
                  if (!a.isDefault)
                    _menuItem(
                      'default',
                      'Set as default',
                      Icons.star_outline_rounded,
                      green,
                    ),
                  _menuItem(
                    'delete',
                    'Delete',
                    Icons.delete_outline_rounded,
                    Colors.red.shade400,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(
      String value,
      String text,
      IconData icon,
      Color color,
      ) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: value == 'delete' ? color : darkText,
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // EMPTY / ERROR MESSAGE
  // ----------------------------------------------------------

  Widget _message({
    required IconData icon,
    required String title,
    required String subtitle,
    Color iconColor = green,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 96,
              width: 96,
              decoration: BoxDecoration(
                color: iconColor == green
                    ? lightGreen
                    : iconColor.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 46, color: iconColor),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: darkText,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // ADD BUTTON
  // ----------------------------------------------------------

  Widget _buildAddButton(BuildContext context) {
    return Container(
      color: background,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: SizedBox(
            height: 54,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [deepGreen, green]),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: green.withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ElevatedButton.icon(
                onPressed: () => _openForm(context),
                icon: const Icon(Icons.add_rounded, color: Colors.white),
                label: Text(
                  'Add new address',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}