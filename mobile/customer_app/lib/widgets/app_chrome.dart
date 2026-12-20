import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';

class ComingSoonBadge extends StatelessWidget {
  final String label;
  final bool onDark;

  const ComingSoonBadge({super.key, this.label = 'COMING SOON', this.onDark = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: onDark ? AppColors.mint : AppColors.softSlate,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: onDark ? AppColors.mintText : AppColors.softSlateText,
        ),
      ),
    );
  }
}

class WashHeaderBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showShopPicker;
  final List<Widget>? actions;

  const WashHeaderBar({
    super.key,
    required this.title,
    this.showShopPicker = true,
    this.actions,
  });

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return AppBar(
      toolbarHeight: 64,
      backgroundColor: AppColors.surface,
      titleSpacing: 20,
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: Color(0xFFF0F4F8),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.local_laundry_service_rounded, size: 18, color: AppColors.navy),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (showShopPicker && state.activeShop != null)
                  GestureDetector(
                    onTap: () => showShopPickerSheet(context),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            state.activeShop!.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, color: AppColors.textLink, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: AppColors.textLink),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        ...?actions,
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: InkWell(
            onTap: () => state.setTab(3),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(color: AppColors.navyDark, shape: BoxShape.circle),
              child: const Icon(Icons.person_rounded, size: 16, color: AppColors.white),
            ),
          ),
        ),
      ],
    );
  }
}

class WashBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const WashBottomNav({super.key, required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.home_rounded, 'Home'),
      (Icons.calendar_today_rounded, 'Bookings'),
      (Icons.local_shipping_outlined, 'Tracking'),
      (Icons.person_outline_rounded, 'Profile'),
    ];
    return Container(
      height: 76,
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.94),
        boxShadow: const [
          BoxShadow(color: Color(0x0A000000), blurRadius: 8, offset: Offset(0, -1)),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (var i = 0; i < items.length; i++)
            InkWell(
              onTap: () => onTap(i),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 68,
                height: 60,
                decoration: BoxDecoration(
                  color: currentIndex == i ? AppColors.navy : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      items[i].$1,
                      size: 20,
                      color: currentIndex == i ? AppColors.white : AppColors.textSecondary,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      items[i].$2,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                        color: currentIndex == i ? AppColors.white : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> showShopPickerSheet(BuildContext context) async {
  final controller = TextEditingController();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) {
      return Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Consumer<AppState>(
          builder: (context, state, _) {
            return SizedBox(
              height: 420,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('Choose your laundry', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: controller,
                          decoration: const InputDecoration(
                            hintText: 'Search by name, city or pincode',
                            prefixIcon: Icon(Icons.search_rounded),
                          ),
                          onSubmitted: (q) => state.refreshShops(query: q.trim()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(backgroundColor: AppColors.navy),
                        onPressed: state.locatingShop ? null : () => state.detectNearestShop(),
                        tooltip: 'Use GPS',
                        icon: state.locatingShop
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white),
                              )
                            : const Icon(Icons.my_location_rounded, color: AppColors.white),
                      ),
                    ],
                  ),
                  if (state.locationNote != null) ...[
                    const SizedBox(height: 8),
                    Text(state.locationNote!, style: const TextStyle(fontSize: 12, color: AppColors.textLink)),
                  ],
                  const SizedBox(height: 12),
                  Expanded(
                    child: state.shops.isEmpty
                        ? Center(
                            child: Text(
                              state.error ?? 'No laundries found.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.textSecondary),
                            ),
                          )
                        : ListView.separated(
                            itemCount: state.shops.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final shop = state.shops[idx];
                              final selected = state.activeShop?.slug == shop.slug;
                              return InkWell(
                                onTap: () async {
                                  await state.selectShop(shop);
                                  if (ctx.mounted) Navigator.pop(ctx);
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: selected ? AppColors.softBlue.withValues(alpha: 0.45) : AppColors.card,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: selected ? AppColors.navy : Colors.transparent),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.storefront_rounded, color: AppColors.navy),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(shop.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                            Text(
                                              [shop.city, shop.pinCode].where((s) => s.isNotEmpty).join(' · '),
                                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (shop.distanceKm != null)
                                        Text(
                                          '${shop.distanceKm!.toStringAsFixed(1)} km',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textLink),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    },
  );
  controller.dispose();
}
