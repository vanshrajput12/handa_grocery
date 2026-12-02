import 'package:flutter/material.dart';
import '../models/address_model.dart';
import '../services/address_service.dart';
import 'add_edit_address_page.dart';

// TODO: replace with your existing app green constant
const Color kPrimary = Color(0xFF2E7D4F);

class AddressListPage extends StatelessWidget {
  /// true when opened from Checkout: tapping a card returns it via Navigator.pop
  final bool selectMode;
  const AddressListPage({super.key, this.selectMode = false});

  Future<void> _confirmDelete(BuildContext context, AddressModel a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete address?'),
        content: Text(a.fullAddress),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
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
    'Home' => Icons.home_outlined,
    'Work' => Icons.work_outline,
    _ => Icons.location_on_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F6),
      appBar: AppBar(
        title: Text(selectMode ? 'Select Address' : 'Delivery Address'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: StreamBuilder<List<AddressModel>>(
        stream: AddressService.stream(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Something went wrong\n${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final list = snap.data!;
          if (list.isEmpty) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.location_off_outlined,
                    size: 64, color: Colors.grey.shade400),
                const SizedBox(height: 12),
                const Text('No addresses yet',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text('Add one to get your groceries delivered',
                    style: TextStyle(color: Colors.grey.shade600)),
              ]),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final a = list[i];
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: selectMode ? () => Navigator.pop(context, a) : null,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: a.isDefault ? kPrimary : Colors.transparent,
                        width: 1.2),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 3)),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                            color: kPrimary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12)),
                        child: Icon(_icon(a.label), color: kPrimary, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Text(a.label,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15)),
                              if (a.isDefault) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                      color: kPrimary.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(8)),
                                  child: const Text('Default',
                                      style: TextStyle(
                                          color: kPrimary,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600)),
                                ),
                              ],
                            ]),
                            const SizedBox(height: 4),
                            Text('${a.fullName}  •  ${a.phone}',
                                style: TextStyle(
                                    color: Colors.grey.shade700, fontSize: 13)),
                            const SizedBox(height: 4),
                            Text(a.fullAddress,
                                style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 13,
                                    height: 1.35)),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (v) {
                          if (v == 'edit') _openForm(context, a);
                          if (v == 'default') AddressService.setDefault(a.id);
                          if (v == 'delete') _confirmDelete(context, a);
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'edit', child: Text('Edit')),
                          if (!a.isDefault)
                            const PopupMenuItem(
                                value: 'default', child: Text('Set as default')),
                          const PopupMenuItem(
                              value: 'delete', child: Text('Delete')),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: () => _openForm(context),
              icon: const Icon(Icons.add),
              label: const Text('Add new address'),
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}