import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../services/invoice_pdf.dart';
import '../theme/app_theme.dart';

class OrderPlacedScreen extends StatelessWidget {
  final CustomerOrder order;

  const OrderPlacedScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(
                child: CircleAvatar(
                  radius: 36,
                  backgroundColor: AppColors.mint,
                  child: Icon(Icons.check_rounded, size: 42, color: AppColors.mintText),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Pickup booked',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: AppColors.navy),
              ),
              const SizedBox(height: 6),
              Text(
                'Order #${order.orderNumber}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _RowInfo('Status', order.displayStatus),
                    if (order.scheduledDate != null && order.scheduledDate!.isNotEmpty)
                      _RowInfo('Pickup Date', order.scheduledDate!),
                    _RowInfo('Items', '${order.items.length}'),
                    _RowInfo('Estimated Total', '₹${order.totalAmount.toStringAsFixed(0)}'),
                    const Divider(height: 24),
                    const Text(
                      'Booked  →  Cleaning  →  Ready  →  Out for delivery  →  Delivered',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textLink),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  state.setTrackedOrder(order.orderNumber);
                  Navigator.of(context).popUntil((r) => r.isFirst);
                },
                child: const Text('Track Order'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => InvoicePdf.shareOrderInvoice(
                  order,
                  shopName: state.activeShop?.name ?? 'WashNLaundry',
                ),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('Download Invoice PDF'),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () {
                  state.setTab(0);
                  Navigator.of(context).popUntil((r) => r.isFirst);
                },
                child: const Text('Back to Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RowInfo extends StatelessWidget {
  final String label;
  final String value;

  const _RowInfo(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
