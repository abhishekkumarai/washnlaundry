import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';

class AddressesScreen extends StatelessWidget {
  const AddressesScreen({super.key});

  Future<void> _editDialog(BuildContext context, {CustomerAddress? existing}) async {
    final addrCtrl = TextEditingController(text: existing?.address ?? '');
    final pinCtrl = TextEditingController(text: existing?.pinCode ?? '');
    final noteCtrl = TextEditingController(text: existing?.instructions ?? '');
    String label = existing?.label ?? 'HOME';
    bool isDefault = existing?.isDefault ?? context.read<AppState>().addresses.isEmpty;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Add Address' : 'Edit Address'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: label,
                  items: const [
                    DropdownMenuItem(value: 'HOME', child: Text('Home')),
                    DropdownMenuItem(value: 'WORK', child: Text('Work')),
                    DropdownMenuItem(value: 'OTHER', child: Text('Other')),
                  ],
                  onChanged: (v) => label = v ?? 'HOME',
                  decoration: const InputDecoration(labelText: 'Label'),
                ),
                const SizedBox(height: 10),
                TextField(controller: addrCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Full address')),
                const SizedBox(height: 10),
                TextField(controller: pinCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Pincode')),
                const SizedBox(height: 10),
                TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'Instructions / landmark')),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Set as default pickup address', style: TextStyle(fontSize: 13)),
                  value: isDefault,
                  onChanged: (v) => setState(() => isDefault = v ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(minimumSize: const Size(88, 38)),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && context.mounted) {
      final err = await context.read<AppState>().saveAddress(
            id: existing?.id,
            label: label,
            address: addrCtrl.text.trim(),
            pinCode: pinCtrl.text.trim(),
            instructions: noteCtrl.text.trim(),
            isDefault: isDefault,
          );
      if (err != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      }
    }
    addrCtrl.dispose();
    pinCtrl.dispose();
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Saved Addresses', style: TextStyle(fontWeight: FontWeight.w700))),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.navyDark,
        foregroundColor: AppColors.white,
        onPressed: () => _editDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Address'),
      ),
      body: state.addresses.isEmpty
          ? const Center(
              child: Text('No saved addresses yet.', style: TextStyle(color: AppColors.textSecondary)),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 96),
              itemCount: state.addresses.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, idx) {
                final a = state.addresses[idx];
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(Icons.location_on_outlined, color: AppColors.navy),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(a.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                                if (a.isDefault) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.mint,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text('DEFAULT',
                                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.mintText)),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text('${a.address} ${a.pinCode}', style: const TextStyle(fontSize: 13)),
                            if (a.instructions.isNotEmpty)
                              Text(a.instructions, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => _editDialog(context, existing: a),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        onPressed: () => state.deleteAddress(a.id),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
