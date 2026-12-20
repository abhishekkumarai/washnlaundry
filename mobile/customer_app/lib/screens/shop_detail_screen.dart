import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import 'auth_sheet.dart';

class ShopDetailScreen extends StatefulWidget {
  final ShopSummary shop;

  const ShopDetailScreen({super.key, required this.shop});

  @override
  State<ShopDetailScreen> createState() => _ShopDetailScreenState();
}

class _ShopDetailScreenState extends State<ShopDetailScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _busy = false;
  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _nameCtrl.text = state.customerName ?? '';
    _phoneCtrl.text = state.customerPhone ?? '';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectAndMaybeJoin({required bool join}) async {
    final state = context.read<AppState>();
    setState(() {
      _busy = true;
      _statusMessage = null;
      _isError = false;
    });

    await state.selectShop(widget.shop, reload: !join);

    if (!join) {
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      return;
    }

    if (!state.isSignedIn) {
      if (!mounted) return;
      final ok = await showAuthSheet(context);
      if (!ok || !mounted) {
        setState(() => _busy = false);
        return;
      }
    }

    final err = await state.ensureJoined(
      name: _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : null,
      phone: _phoneCtrl.text.trim().isNotEmpty ? _phoneCtrl.text.trim() : null,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      setState(() {
        _isError = true;
        _statusMessage = err;
      });
      return;
    }
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    final state = context.watch<AppState>();
    final isSelected = state.activeShop?.slug == shop.slug;

    return Scaffold(
      appBar: AppBar(title: Text(shop.name, style: const TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.storefront_rounded, size: 32, color: AppColors.mint),
                const SizedBox(height: 10),
                Text(shop.name,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.white)),
                const SizedBox(height: 4),
                Text(
                  [shop.address, shop.city, shop.pinCode].where((s) => s.isNotEmpty).join(', '),
                  style: TextStyle(fontSize: 13, color: AppColors.white.withValues(alpha: 0.8)),
                ),
                if (shop.distanceKm != null) ...[
                  const SizedBox(height: 8),
                  Text('${shop.distanceKm!.toStringAsFixed(1)} km away',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.mint)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (shop.phone.isNotEmpty || shop.whatsapp.isNotEmpty || shop.email.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  if (shop.phone.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => launchUrl(Uri.parse('tel:${shop.phone}')),
                      icon: const Icon(Icons.call_outlined),
                      label: const Text('Call'),
                    ),
                  if (shop.whatsapp.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => launchUrl(Uri.parse('https://wa.me/${shop.whatsapp}')),
                      icon: const Icon(Icons.chat_outlined),
                      label: const Text('WhatsApp'),
                    ),
                  if (shop.email.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => launchUrl(Uri.parse('mailto:${shop.email}')),
                      icon: const Icon(Icons.email_outlined),
                      label: const Text('Email'),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  state.isSignedIn ? 'Join ${shop.name} to book pickups' : 'Browse or join ${shop.name}',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Existing customers at another WashNLaundry shop can leave these blank to reuse their details.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Full name (optional)')),
                const SizedBox(height: 10),
                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Mobile number (optional)'),
                ),
                if (_statusMessage != null) ...[
                  const SizedBox(height: 10),
                  Text(_statusMessage!,
                      style: TextStyle(fontSize: 12, color: _isError ? AppColors.danger : AppColors.success)),
                ],
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: _busy ? null : () => _selectAndMaybeJoin(join: true),
                  child: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white),
                        )
                      : Text(state.isSignedIn ? 'Select & Join Shop' : 'Sign In & Join Shop'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _busy ? null : () => _selectAndMaybeJoin(join: false),
                  child: Text(isSelected ? 'Already Selected — Browse Services' : 'Browse Services as Guest'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
