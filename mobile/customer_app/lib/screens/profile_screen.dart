import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_chrome.dart';
import 'addresses_screen.dart';
import 'auth_sheet.dart';
import 'help_screen.dart';
import 'location_screen.dart';
import 'orders_screen.dart';
import 'shop_detail_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _editProfileDialog(BuildContext context, AppState state) async {
    final nameCtrl = TextEditingController(text: state.customerName ?? '');
    final phoneCtrl = TextEditingController(text: state.customerPhone ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full name')),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Mobile number'),
            ),
          ],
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
    if (ok == true && context.mounted) {
      final err = await state.updateProfile(name: nameCtrl.text, phone: phoneCtrl.text);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err ?? 'Profile updated.')),
        );
      }
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Scaffold(
      appBar: const WashHeaderBar(title: 'Profile'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(16)),
            child: state.isSignedIn
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const CircleAvatar(
                            radius: 26,
                            backgroundColor: AppColors.mint,
                            child: Icon(Icons.person_rounded, color: AppColors.mintText, size: 28),
                          ),
                          TextButton.icon(
                            onPressed: () => _editProfileDialog(context, state),
                            style: TextButton.styleFrom(foregroundColor: AppColors.mint),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Edit'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(state.customerName ?? state.displayFirstName,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.white)),
                      const SizedBox(height: 2),
                      Text(state.userEmail ?? '',
                          style: TextStyle(fontSize: 13, color: AppColors.white.withValues(alpha: 0.78))),
                      if (state.customerPhone != null && state.customerPhone!.isNotEmpty)
                        Text(state.customerPhone!,
                            style: TextStyle(fontSize: 13, color: AppColors.white.withValues(alpha: 0.78))),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Browsing as Guest',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.white)),
                      const SizedBox(height: 6),
                      Text('Sign in with email & password or OTP to save addresses and book pickups.',
                          style: TextStyle(fontSize: 13, color: AppColors.white.withValues(alpha: 0.78))),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: () => showAuthSheet(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.mint,
                          foregroundColor: AppColors.mintText,
                        ),
                        child: const Text('Sign In / Create Account'),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 20),
          _SectionCard(
            title: 'Selected Laundry Shop',
            trailing: TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LocationScreen())),
              child: const Text('Find Nearby'),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(state.activeShop?.name ?? 'No shop selected',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 4),
                Text(
                  state.activeShop != null
                      ? [state.activeShop!.city, state.activeShop!.pinCode].where((e) => e.isNotEmpty).join(' · ')
                      : 'Tap Find Nearby or Use GPS to find your nearest laundry.',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                if (state.activeShop != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ShopDetailScreen(shop: state.activeShop!)),
                      ),
                      child: const Text('View Laundry Page / Join'),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _SectionCard(
            title: 'Saved Payment Methods',
            trailing: ComingSoonBadge(),
            child: Text(
              'Online UPI & card payments are coming soon. Pay on delivery is available today.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'Delivery Addresses',
            trailing: state.isSignedIn
                ? TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AddressesScreen()),
                    ),
                    child: const Text('Manage'),
                  )
                : null,
            child: !state.isSignedIn
                ? const Text('Sign in to manage saved pickup addresses.',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary))
                : state.addresses.isEmpty
                    ? const Text('No saved addresses yet.',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary))
                    : Column(
                        children: [
                          for (final a in state.addresses)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.location_on_outlined, color: AppColors.navy),
                              title: Text(a.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                              subtitle: Text('${a.address} ${a.pinCode}', style: const TextStyle(fontSize: 12)),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                                onPressed: () => state.deleteAddress(a.id),
                              ),
                            ),
                        ],
                      ),
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'App Preferences & Support',
            child: Column(
              children: [
                if (state.isSignedIn)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.receipt_long_outlined, color: AppColors.navy),
                    title: const Text('Order History & Invoices'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrdersScreen())),
                  ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.help_outline_rounded, color: AppColors.navy),
                  title: const Text('Help, FAQ & Report Issue'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpScreen())),
                ),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.notifications_none_rounded, color: AppColors.navy),
                  title: Text('Push Notifications'),
                  trailing: ComingSoonBadge(),
                ),
                if (state.activeShop != null && state.activeShop!.phone.isNotEmpty)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.call_outlined, color: AppColors.navy),
                    title: Text('Call ${state.activeShop!.name}'),
                    subtitle: Text(state.activeShop!.phone),
                    onTap: () => launchUrl(Uri.parse('tel:${state.activeShop!.phone}')),
                  ),
              ],
            ),
          ),
          if (state.isSignedIn) ...[
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: state.signOut,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: const BorderSide(color: AppColors.danger),
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Sign Out'),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Widget child;

  const _SectionCard({required this.title, this.trailing, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ?trailing,
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
