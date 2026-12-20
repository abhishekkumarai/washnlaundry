import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_chrome.dart';
import 'order_placed_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  bool _placing = false;
  String? _error;

  Future<void> _showAddAddressDialog() async {
    final addrCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String label = 'HOME';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Pickup Address'),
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
              TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'Landmark / instructions')),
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
    );
    if (ok == true && mounted) {
      final err = await context.read<AppState>().saveAddress(
            label: label,
            address: addrCtrl.text.trim(),
            pinCode: pinCtrl.text.trim(),
            instructions: noteCtrl.text.trim(),
            isDefault: context.read<AppState>().addresses.isEmpty,
          );
      if (err != null && mounted) {
        setState(() => _error = err);
      }
    }
    addrCtrl.dispose();
    pinCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _place() async {
    final state = context.read<AppState>();
    setState(() {
      _placing = true;
      _error = null;
    });

    final (order, err) = await state.submitBooking();
    if (!mounted) return;
    setState(() => _placing = false);
    if (err != null || order == null) {
      setState(() => _error = err ?? 'Could not place order.');
      return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => OrderPlacedScreen(order: order)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final lines = state.cartLines;
    final addr = state.selectedAddress;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout & Summary', style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(12)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PICKUP SLOT',
                        style: TextStyle(fontSize: 10, color: AppColors.white.withValues(alpha: 0.75), fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      state.selectedDate ?? 'Choose slot on previous screen',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.white),
                    ),
                  ],
                ),
                const Icon(Icons.event_available_rounded, color: AppColors.mint),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Order Items Summary', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const Divider(height: 20),
                for (final l in lines)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${l.item.name} × ${l.quantity}', style: const TextStyle(fontSize: 13)),
                        Text('₹${l.subtotal.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Estimated Total', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    Text('₹${state.cartTotal.toStringAsFixed(0)}',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.navy)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Delivery Address', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    TextButton(onPressed: _showAddAddressDialog, child: const Text('+ Add')),
                  ],
                ),
                if (addr == null)
                  const Text('No saved address yet. Tap + Add above.',
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary))
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(addr.label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.navy)),
                      const SizedBox(height: 2),
                      Text('${addr.address} ${addr.pinCode}', style: const TextStyle(fontSize: 13)),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12)),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Payment Method', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    ComingSoonBadge(label: 'ONLINE PAY SOON'),
                  ],
                ),
                SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.payments_outlined, color: AppColors.navy, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text('Pay on delivery (Cash / UPI at shop)', style: TextStyle(fontSize: 13)),
                    ),
                    Icon(Icons.check_circle_rounded, color: AppColors.success, size: 18),
                  ],
                ),
              ],
            ),
          ),
          if (state.bookingNote.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Special Instructions', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(state.bookingNote, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.softSlate.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.verified_user_outlined, color: AppColors.navy),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Garments are tagged individually and inspected before delivery.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(fontSize: 13, color: AppColors.danger)),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: ElevatedButton(
            onPressed: _placing ? null : _place,
            child: _placing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white),
                  )
                : Text('Place Order · ₹${state.cartTotal.toStringAsFixed(0)}'),
          ),
        ),
      ),
    );
  }
}
