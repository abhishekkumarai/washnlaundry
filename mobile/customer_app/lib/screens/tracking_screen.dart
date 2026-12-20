import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../services/invoice_pdf.dart';
import '../theme/app_theme.dart';
import '../widgets/app_chrome.dart';
import 'auth_sheet.dart';
import 'help_screen.dart';
import 'orders_screen.dart';

class TrackingScreen extends StatelessWidget {
  const TrackingScreen({super.key});

  static const _stages = [
    ('PLACED', 'Order Placed'),
    ('PROCESSING', 'Processing & Wash'),
    ('IRONING', 'Steam Press'),
    ('READY', 'Ready for Delivery'),
    ('OUT_FOR_DELIVERY', 'Out for Delivery'),
    ('DELIVERED', 'Delivered'),
  ];

  int _stageIndex(String status) {
    final s = status.toUpperCase();
    for (var i = 0; i < _stages.length; i++) {
      if (_stages[i].$1 == s) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final order = state.trackedOrder;

    return Scaffold(
      appBar: WashHeaderBar(
        title: 'Tracking',
        actions: [
          if (state.isSignedIn)
            TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrdersScreen())),
              child: const Text('History', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
      body: !state.isSignedIn
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.local_shipping_outlined, size: 52, color: AppColors.navy),
                    const SizedBox(height: 12),
                    const Text('Sign in to track your orders',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    const Text('View live status stages, item breakdown, and invoices.',
                        textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                    const SizedBox(height: 18),
                    ElevatedButton(onPressed: () => showAuthSheet(context), child: const Text('Sign In')),
                  ],
                ),
              ),
            )
          : order == null
              ? const Center(
                  child: Text('No orders to track yet.', style: TextStyle(color: AppColors.textSecondary)),
                )
              : RefreshIndicator(
                  onRefresh: state.refreshAccountData,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(14)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('ORDER #${order.orderNumber}',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.white.withValues(alpha: 0.78),
                                        fontWeight: FontWeight.w700)),
                                const SizedBox(height: 4),
                                Text(order.displayStatus,
                                    style: const TextStyle(
                                        fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.white)),
                              ],
                            ),
                            Text('₹${order.totalAmount.toStringAsFixed(0)}',
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.mint)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
                        child: const Row(
                          children: [
                            Icon(Icons.map_outlined, color: AppColors.navy),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Live Rider GPS Tracking', style: TextStyle(fontWeight: FontWeight.w700)),
                                  Text('Real-time map & ETA coming soon.',
                                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                ],
                              ),
                            ),
                            ComingSoonBadge(),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Order Progress', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 14),
                            for (var i = 0; i < _stages.length; i++)
                              _TimelineStep(
                                label: _stages[i].$2,
                                reached: i <= _stageIndex(order.status),
                                current: i == _stageIndex(order.status),
                                isLast: i == _stages.length - 1,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
                        child: ExpansionTile(
                          title: Text('Item Breakdown (${order.items.length})',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          children: [
                            for (final item in order.items)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('${item.title} × ${item.quantity}', style: const TextStyle(fontSize: 13)),
                                    Text('₹${item.totalPrice.toStringAsFixed(0)}',
                                        style: const TextStyle(fontWeight: FontWeight.w700)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (order.address != null && order.address!.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
                          child: Row(
                            children: [
                              const Icon(Icons.location_on_outlined, color: AppColors.navy),
                              const SizedBox(width: 12),
                              Expanded(child: Text(order.address!, style: const TextStyle(fontSize: 13))),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => InvoicePdf.shareOrderInvoice(
                                order,
                                shopName: state.activeShop?.name ?? 'WashNLaundry',
                              ),
                              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                              label: const Text('Invoice PDF'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => HelpScreen(initialOrderNumber: order.orderNumber),
                                ),
                              ),
                              icon: const Icon(Icons.support_agent_rounded, size: 18),
                              label: const Text('Report Issue'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
    );
  }
}

class _TimelineStep extends StatelessWidget {
  final String label;
  final bool reached;
  final bool current;
  final bool isLast;

  const _TimelineStep({
    required this.label,
    required this.reached,
    required this.current,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: reached ? AppColors.navy : AppColors.border,
                border: current ? Border.all(color: AppColors.mint, width: 3) : null,
              ),
              child: reached ? const Icon(Icons.check, size: 11, color: AppColors.white) : null,
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 26,
                color: reached ? AppColors.navy : AppColors.border,
              ),
          ],
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: current ? FontWeight.w700 : (reached ? FontWeight.w600 : FontWeight.w400),
              color: reached ? AppColors.textPrimary : AppColors.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}
