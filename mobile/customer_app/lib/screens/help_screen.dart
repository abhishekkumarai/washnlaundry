import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import 'auth_sheet.dart';

class HelpScreen extends StatefulWidget {
  final String? initialOrderNumber;

  const HelpScreen({super.key, this.initialOrderNumber});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  String? _selectedOrder;
  String _category = 'LATE';
  final _messageCtrl = TextEditingController();
  bool _submitting = false;
  String? _feedback;
  bool _isError = false;

  static const _faqs = [
    ('How does pricing work?', 'Prices are shown per piece, kg, pair, or set directly from the selected laundry shop rate card.'),
    ('How do pickup & delivery slots work?', 'Choose an available day and time window during checkout. Delivery returns to the same address.'),
    ('How do I pay?', 'Pay on delivery via Cash or UPI at the shop. Online payment is coming soon.'),
    ('What if an item is damaged or missing?', 'Use the Report an Issue form below with your order number so the shop team can resolve it quickly.'),
    ('Can I cancel or reschedule?', 'Contact the laundry directly using Call, WhatsApp, or Email below before pickup starts.'),
  ];

  @override
  void initState() {
    super.initState();
    _selectedOrder = widget.initialOrderNumber;
  }

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitIssue() async {
    final state = context.read<AppState>();
    if (!state.isSignedIn) {
      await showAuthSheet(context);
      return;
    }
    if (_selectedOrder == null || _selectedOrder!.isEmpty || _messageCtrl.text.trim().isEmpty) {
      setState(() {
        _isError = true;
        _feedback = 'Select an order and describe the issue.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _feedback = null;
      _isError = false;
    });
    final err = await state.reportIssue(_selectedOrder!, _category, _messageCtrl.text.trim());
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _isError = err != null;
      _feedback = err ?? 'Issue reported to the shop team.';
      if (err == null) _messageCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final shop = state.activeShop;
    final orders = state.orders;
    if (_selectedOrder == null && orders.isNotEmpty) {
      _selectedOrder = orders.first.orderNumber;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support', style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          if (shop != null && (shop.phone.isNotEmpty || shop.whatsapp.isNotEmpty || shop.email.isNotEmpty))
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(14)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Contact ${shop.name}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.white)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (shop.phone.isNotEmpty)
                        ActionChip(
                          avatar: const Icon(Icons.call_outlined, size: 16),
                          label: const Text('Call'),
                          onPressed: () => launchUrl(Uri.parse('tel:${shop.phone}')),
                        ),
                      if (shop.whatsapp.isNotEmpty)
                        ActionChip(
                          avatar: const Icon(Icons.chat_outlined, size: 16),
                          label: const Text('WhatsApp'),
                          onPressed: () => launchUrl(Uri.parse('https://wa.me/${shop.whatsapp}')),
                        ),
                      if (shop.email.isNotEmpty)
                        ActionChip(
                          avatar: const Icon(Icons.email_outlined, size: 16),
                          label: const Text('Email'),
                          onPressed: () => launchUrl(Uri.parse('mailto:${shop.email}')),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          const Text('Frequently Asked Questions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (final faq in _faqs)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12)),
              child: ExpansionTile(
                title: Text(faq.$1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                children: [
                  Text(faq.$2, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                ],
              ),
            ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Report an Issue on an Order', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                if (orders.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: _selectedOrder,
                    decoration: const InputDecoration(labelText: 'Order'),
                    items: [
                      for (final o in orders)
                        DropdownMenuItem(value: o.orderNumber, child: Text('#${o.orderNumber} · ${o.displayStatus}')),
                    ],
                    onChanged: (v) => setState(() => _selectedOrder = v),
                  )
                else
                  const Text('Sign in and place an order to report an order issue.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const [
                    DropdownMenuItem(value: 'LATE', child: Text('Late delivery')),
                    DropdownMenuItem(value: 'MISSING', child: Text('Missing item')),
                    DropdownMenuItem(value: 'DAMAGED', child: Text('Damaged garment')),
                    DropdownMenuItem(value: 'STAIN', child: Text('Stain remaining')),
                    DropdownMenuItem(value: 'BILLING', child: Text('Billing issue')),
                    DropdownMenuItem(value: 'OTHER', child: Text('Other')),
                  ],
                  onChanged: (v) => setState(() => _category = v ?? 'OTHER'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _messageCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(hintText: 'Tell us what happened…'),
                ),
                if (_feedback != null) ...[
                  const SizedBox(height: 10),
                  Text(_feedback!, style: TextStyle(fontSize: 12, color: _isError ? AppColors.danger : AppColors.success)),
                ],
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: _submitting ? null : _submitIssue,
                  child: Text(_submitting ? 'Submitting…' : 'Submit Issue'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
