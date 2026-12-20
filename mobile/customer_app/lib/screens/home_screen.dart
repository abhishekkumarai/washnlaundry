import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_chrome.dart';
import 'auth_sheet.dart';
import 'catalog_screen.dart';
import 'orders_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static IconData _iconForCategory(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('dry')) return Icons.checkroom_rounded;
    if (lower.contains('shoe')) return Icons.hiking_rounded;
    if (lower.contains('sofa') || lower.contains('home') || lower.contains('house')) {
      return Icons.chair_rounded;
    }
    if (lower.contains('iron')) return Icons.iron_rounded;
    return Icons.local_laundry_service_rounded;
  }

  static Color _bgForIndex(int idx) {
    const colors = [
      AppColors.softBlue,
      AppColors.softSlate,
      AppColors.mintTint,
      Color(0x66B0C8F0),
    ];
    return colors[idx % colors.length];
  }

  static Color _fgForIndex(int idx) {
    const colors = [
      Color(0xFF001C3A),
      AppColors.softSlateText,
      Color(0xFF005048),
      Color(0xFF304869),
    ];
    return colors[idx % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final active = state.activeOrder;
    final topCategories = state.categories.take(4).toList();
    final recentOrders = state.orders.take(3).toList();

    return Scaffold(
      appBar: const WashHeaderBar(title: 'Home'),
      body: RefreshIndicator(
        onRefresh: () async {
          await state.refreshShops();
          await state.loadCatalog();
          if (state.isSignedIn) await state.refreshAccountData();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            _HeroCard(
              name: state.displayFirstName,
              onSchedule: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CatalogScreen()),
              ),
            ),
            if (state.error != null && state.categories.isEmpty) ...[
              const SizedBox(height: 16),
              _InlineNotice(
                message: state.error!,
                actionLabel: 'Retry',
                onAction: () async {
                  await state.refreshShops();
                  await state.loadCatalog();
                },
              ),
            ],
            if (active != null) ...[
              const SizedBox(height: 20),
              _ActiveOrderCard(
                order: active,
                onTrack: () => state.setTrackedOrder(active.orderNumber),
              ),
            ],
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Our Services', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CatalogScreen()),
                  ),
                  child: const Text(
                    'View All',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textLink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (state.loadingCatalog && topCategories.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (topCategories.isEmpty)
              const _EmptyServicesCard()
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: topCategories.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 1.18,
                ),
                itemBuilder: (_, idx) {
                  final cat = topCategories[idx];
                  return _ServiceCard(
                    title: cat.name,
                    priceLabel: cat.minPrice > 0
                        ? 'Starts at ₹${cat.minPrice.toStringAsFixed(0)}/${cat.items.first.unitShort}'
                        : 'View rates',
                    icon: _iconForCategory(cat.name),
                    iconBg: _bgForIndex(idx),
                    iconColor: _fgForIndex(idx),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => CatalogScreen(initialCategory: cat.name)),
                    ),
                  );
                },
              ),
            const SizedBox(height: 24),
            const _PromoCard(),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Recent Orders', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                TextButton(
                  onPressed: () {
                    if (!state.isSignedIn) {
                      showAuthSheet(context);
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const OrdersScreen()),
                      );
                    }
                  },
                  child: const Text(
                    'History',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textLink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (!state.isSignedIn)
              _InlineNotice(
                message: 'Sign in to view your orders, track status, and download invoices.',
                actionLabel: 'Sign In',
                onAction: () => showAuthSheet(context),
              )
            else if (recentOrders.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
                child: const Text(
                  'No orders yet. Schedule your first doorstep pickup!',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
              )
            else
              ...recentOrders.map(
                (order) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RecentOrderTile(
                    order: order,
                    onTap: () => state.setTrackedOrder(order.orderNumber),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final String name;
  final VoidCallback onSchedule;

  const _HeroCard({required this.name, required this.onSchedule});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'WELCOME BACK, ${name.toUpperCase()}',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 0.6,
                  color: AppColors.white.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const ComingSoonBadge(label: 'REWARDS SOON', onDark: true),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Ready for fresh\nlaundry?',
            style: TextStyle(
              fontSize: 22,
              height: 1.25,
              fontWeight: FontWeight.w700,
              color: AppColors.white,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Loyalty points & rewards are coming soon.',
            style: TextStyle(fontSize: 12, color: AppColors.white.withValues(alpha: 0.72)),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: onSchedule,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.mint,
                foregroundColor: AppColors.mintText,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.local_shipping_outlined, size: 18),
              label: const Text('Schedule Pickup Now'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActiveOrderCard extends StatelessWidget {
  final CustomerOrder order;
  final VoidCallback onTrack;

  const _ActiveOrderCard({required this.order, required this.onTrack});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: AppColors.navyIconBg, borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.local_shipping_rounded, color: AppColors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ACTIVE ORDER #${order.orderNumber}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      order.displayStatus,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: AppColors.softSlate, borderRadius: BorderRadius.circular(999)),
                child: Text(
                  order.scheduledDate ?? 'Active',
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.softSlateText),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${order.items.length} item${order.items.length == 1 ? '' : 's'} · Total ₹${order.totalAmount.toStringAsFixed(0)}',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: onTrack,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.navyDark,
              minimumSize: const Size(124, 38),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            icon: const Text('Track Order', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            label: const Icon(Icons.arrow_forward_rounded, size: 15),
          ),
        ],
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  final String title;
  final String priceLabel;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final VoidCallback onTap;

  const _ServiceCard({
    required this.title,
    required this.priceLabel,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(priceLabel, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PromoCard extends StatelessWidget {
  const _PromoCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.navyPromo, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ComingSoonBadge(label: 'SPECIAL OFFERS COMING SOON', onDark: true),
          const SizedBox(height: 12),
          const Text(
            'Promo codes & seasonal\ndiscounts',
            style: TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w700, color: AppColors.white),
          ),
          const SizedBox(height: 6),
          Text(
            'Offers and coupons will appear here once enabled by your laundry shop.',
            style: TextStyle(fontSize: 12, color: AppColors.white.withValues(alpha: 0.78)),
          ),
        ],
      ),
    );
  }
}

class _RecentOrderTile extends StatelessWidget {
  final CustomerOrder order;
  final VoidCallback onTap;

  const _RecentOrderTile({required this.order, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dt = DateTime.tryParse(order.createdAt ?? '');
    final dateText = dt != null ? DateFormat('MMM d').format(dt.toLocal()) : (order.scheduledDate ?? '');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: const Color(0xFFE6E5E5), borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.local_laundry_service_outlined, size: 20, color: AppColors.navy),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(order.primaryServiceTitle, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  Text('#${order.orderNumber} · $dateText',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('₹${order.totalAmount.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text(order.displayStatus,
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyServicesCard extends StatelessWidget {
  const _EmptyServicesCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          const Icon(Icons.storefront_outlined, color: AppColors.navy),
          const SizedBox(width: 12),
          const Expanded(
            child: Text('Select a laundry shop to browse services and prices.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => showShopPickerSheet(context),
            child: const Text('Choose'),
          ),
        ],
      ),
    );
  }
}

class _InlineNotice extends StatelessWidget {
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  const _InlineNotice({required this.message, required this.actionLabel, required this.onAction});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Expanded(child: Text(message, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary))),
          const SizedBox(width: 8),
          TextButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}
