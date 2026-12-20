import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_chrome.dart';
import 'schedule_screen.dart';

class CatalogScreen extends StatefulWidget {
  final String? initialCategory;
  final bool embedded;

  const CatalogScreen({super.key, this.initialCategory, this.embedded = false});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  String _search = '';
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final categories = state.categories;
    final visible = categories.where((c) {
      if (_selectedCategory != null && c.name != _selectedCategory) return false;
      return true;
    }).map((c) {
      if (_search.trim().isEmpty) return c;
      final q = _search.trim().toLowerCase();
      final filtered = c.items.where((i) => i.name.toLowerCase().contains(q) || c.name.toLowerCase().contains(q)).toList();
      return ServiceCategory(id: c.id, name: c.name, items: filtered);
    }).where((c) => c.items.isNotEmpty).toList();

    final content = Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 100),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.activeShop?.name ?? 'WashNLaundry',
                      style: TextStyle(fontSize: 11, color: AppColors.white.withValues(alpha: 0.78), letterSpacing: 0.5),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Select services & garments',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Search shirts, dry clean, shoes...',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _search = v),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _CategoryChip(
                      label: 'All',
                      selected: _selectedCategory == null,
                      onTap: () => setState(() => _selectedCategory = null),
                    ),
                    for (final c in categories) ...[
                      const SizedBox(width: 8),
                      _CategoryChip(
                        label: c.name,
                        selected: _selectedCategory == c.name,
                        onTap: () => setState(() => _selectedCategory = c.name),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (state.loadingCatalog && categories.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (visible.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
                  child: Text(
                    state.error ?? 'No services match your search.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                )
              else
                for (final cat in visible) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(cat.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text(
                        '${cat.items.length} Items',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final item in cat.items) ...[
                    _ItemRow(item: item),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 10),
                ],
            ],
          ),
        ),
        if (state.cartCount > 0)
          SafeArea(
            top: false,
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${state.cartCount} item${state.cartCount == 1 ? '' : 's'} selected',
                          style: TextStyle(fontSize: 11, color: AppColors.white.withValues(alpha: 0.8)),
                        ),
                        Text(
                          '₹${state.cartTotal.toStringAsFixed(0)} estimated',
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.white),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ScheduleScreen()),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.mint,
                      foregroundColor: AppColors.mintText,
                      minimumSize: const Size(124, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: const Text('Schedule'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );

    if (widget.embedded) {
      return Scaffold(
        appBar: const WashHeaderBar(title: 'Bookings'),
        body: content,
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Select Services', style: TextStyle(fontWeight: FontWeight.w700))),
      body: content,
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.navyDark : AppColors.card,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? AppColors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  final ServiceItem item;

  const _ItemRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final qty = state.quantityFor(item);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: qty > 0 ? AppColors.navy : AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.dry_cleaning_outlined, color: AppColors.navy, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                Text('₹${item.price.toStringAsFixed(0)} / ${item.unitShort}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          if (qty == 0)
            OutlinedButton(
              onPressed: () => state.incrementItem(item),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.navy),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(64, 34),
              ),
              child: const Text('Add', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
            )
          else
            Row(
              children: [
                IconButton.filledTonal(
                  onPressed: () => state.decrementItem(item),
                  style: IconButton.styleFrom(backgroundColor: AppColors.card, minimumSize: const Size(32, 32)),
                  icon: const Icon(Icons.remove, size: 16),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text('$qty', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                IconButton.filled(
                  onPressed: () => state.incrementItem(item),
                  style: IconButton.styleFrom(backgroundColor: AppColors.navyDark, minimumSize: const Size(32, 32)),
                  icon: const Icon(Icons.add, size: 16, color: AppColors.white),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
