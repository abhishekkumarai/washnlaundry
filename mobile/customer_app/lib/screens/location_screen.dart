import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import 'shop_detail_screen.dart';

class LocationScreen extends StatefulWidget {
  const LocationScreen({super.key});

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  final _queryCtrl = TextEditingController();

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Find Your Laundry', style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Where should we look for laundries?',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.white),
                ),
                const SizedBox(height: 6),
                Text(
                  'Share your location or enter a pincode to see nearby shops taking online bookings.',
                  style: TextStyle(fontSize: 12, color: AppColors.white.withValues(alpha: 0.78)),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: state.locatingShop ? null : () => state.detectNearestShop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.mint,
                    foregroundColor: AppColors.mintText,
                  ),
                  icon: state.locatingShop
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.mintText),
                        )
                      : const Icon(Icons.my_location_rounded, size: 18),
                  label: Text(state.locatingShop ? 'Locating…' : 'Use my current location'),
                ),
              ],
            ),
          ),
          if (state.locationNote != null) ...[
            const SizedBox(height: 10),
            Text(state.locationNote!, style: const TextStyle(fontSize: 12, color: AppColors.textLink)),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _queryCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Enter pincode, area or shop name',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onSubmitted: (q) => state.refreshShops(query: q.trim()),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: AppColors.navyDark),
                onPressed: () => state.refreshShops(query: _queryCtrl.text.trim()),
                icon: const Icon(Icons.arrow_forward_rounded, color: AppColors.white),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Nearby Laundries (${state.shops.length})',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (state.shops.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
              child: Text(
                state.error ?? 'No laundries found for this search. Try clearing the filter.',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            )
          else
            for (final shop in state.shops) ...[
              InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ShopDetailScreen(shop: shop)),
                ),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: state.activeShop?.slug == shop.slug
                        ? AppColors.softBlue.withValues(alpha: 0.45)
                        : AppColors.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: state.activeShop?.slug == shop.slug ? AppColors.navy : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(color: AppColors.navyIconBg, borderRadius: BorderRadius.circular(12)),
                        child: const Icon(Icons.storefront_rounded, color: AppColors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(shop.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            Text(
                              [shop.city, shop.pinCode].where((s) => s.isNotEmpty).join(' · '),
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (shop.distanceKm != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Text(
                            '${shop.distanceKm!.toStringAsFixed(1)} km',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textLink),
                          ),
                        ),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                    ],
                  ),
                ),
              ),
            ],
        ],
      ),
    );
  }
}
