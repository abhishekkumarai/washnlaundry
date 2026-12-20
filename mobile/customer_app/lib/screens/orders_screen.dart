import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../services/invoice_pdf.dart';
import '../theme/app_theme.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  String _search = '';
  int _filter = 0; // 0 All, 1 Active, 2 Completed

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final filtered = state.orders.where((o) {
      if (_filter == 1 && !o.isActive) return false;
      if (_filter == 2 && o.isActive) return false;
      if (_search.trim().isNotEmpty) {
        final q = _search.trim().toLowerCase();
        return o.orderNumber.toLowerCase().contains(q) || o.primaryServiceTitle.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Order History & Invoices', style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search by order # or service',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (v) => setState(() => _search = v),
          ),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('All')),
              ButtonSegment(value: 1, label: Text('Active')),
              ButtonSegment(value: 2, label: Text('Completed')),
            ],
            selected: {_filter},
            onSelectionChanged: (s) => setState(() => _filter = s.first),
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text('No matching orders found.', style: TextStyle(color: AppColors.textSecondary)),
              ),
            )
          else
            for (final order in filtered) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('#${order.orderNumber}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: AppColors.softSlate, borderRadius: BorderRadius.circular(999)),
                          child: Text(order.displayStatus,
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.softSlateText)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${order.primaryServiceTitle} · ${order.items.length} item${order.items.length == 1 ? '' : 's'}',
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatDate(order.createdAt, order.scheduledDate),
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                    const Divider(height: 20),
                    Row(
                      children: [
                        Text('₹${order.totalAmount.toStringAsFixed(2)}',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () {
                            state.setTrackedOrder(order.orderNumber);
                            Navigator.pop(context);
                          },
                          icon: const Icon(Icons.track_changes_rounded, size: 16),
                          label: const Text('Track'),
                        ),
                        TextButton.icon(
                          onPressed: () => InvoicePdf.shareOrderInvoice(
                            order,
                            shopName: state.activeShop?.name ?? 'WashNLaundry',
                          ),
                          icon: const Icon(Icons.download_rounded, size: 16),
                          label: const Text('PDF'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }

  String _formatDate(String? createdAt, String? fallback) {
    final dt = DateTime.tryParse(createdAt ?? '');
    if (dt != null) return DateFormat('dd MMM yyyy, h:mm a').format(dt.toLocal());
    return fallback ?? '';
  }
}
