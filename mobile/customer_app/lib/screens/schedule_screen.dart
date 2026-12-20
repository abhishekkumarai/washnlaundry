import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../theme/app_theme.dart';
import 'auth_sheet.dart';
import 'checkout_screen.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  final _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _noteController.text = context.read<AppState>().bookingNote;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final lines = state.cartLines;
    final days = state.bookingDays;
    BookingDay? selectedDay;
    for (final d in days) {
      if (d.date == state.selectedDate) selectedDay = d;
    }
    selectedDay ??= days.isNotEmpty ? days.first : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Schedule Pickup', style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(state.activeShop?.name ?? 'WashNLaundry',
                    style: TextStyle(fontSize: 12, color: AppColors.white.withValues(alpha: 0.78))),
                const SizedBox(height: 4),
                const Text('Schedule your doorstep pickup',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.white)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Selected Items', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('+ Add More'),
              ),
            ],
          ),
          for (final line in lines) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(line.item.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('${line.item.categoryName} · ₹${line.item.price.toStringAsFixed(0)}/${line.item.unitShort}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  Text('x${line.quantity}  ', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('₹${line.subtotal.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          const Text('Pickup Schedule', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          if (!state.isSignedIn)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Sign in to see live pickup slots and confirm your booking.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ),
                  TextButton(
                    onPressed: () => showAuthSheet(context),
                    child: const Text('Sign In'),
                  ),
                ],
              ),
            )
          else if (days.isEmpty)
            const Text('No pickup slots available for this shop yet.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary))
          else ...[
            SizedBox(
              height: 68,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: days.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final d = days[idx];
                  final parsed = DateTime.tryParse(d.date);
                  final isSelected = selectedDay?.date == d.date;
                  return InkWell(
                    onTap: () => state.setSchedule(
                      d.date,
                      d.slots.isNotEmpty ? d.slots.first.id : null,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 74,
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.navyDark : AppColors.chipMuted,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            parsed != null ? DateFormat('EEE').format(parsed) : '',
                            style: TextStyle(
                              fontSize: 11,
                              color: isSelected ? AppColors.white.withValues(alpha: 0.8) : AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            parsed != null ? DateFormat('d MMM').format(parsed) : d.date,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isSelected ? AppColors.white : AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 18),
            const Text('Available Time Slots', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final slot in (selectedDay?.slots ?? const <TimeSlotOption>[]))
                  InkWell(
                    onTap: () => state.setSchedule(selectedDay!.date, slot.id),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: state.selectedSlotId == slot.id ? AppColors.navyDark : AppColors.chipMuted,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        slot.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: state.selectedSlotId == slot.id ? AppColors.white : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          const Text('Note', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _noteController,
            maxLines: 3,
            onChanged: state.setBookingNote,
            decoration: const InputDecoration(
              hintText: 'e.g., Use gentle detergent, extra starch on collars, ring doorbell.',
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Order Summary', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const Divider(height: 20),
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${line.item.name} x ${line.quantity}',
                            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                        Text('₹${line.subtotal.toStringAsFixed(0)}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('ESTIMATED TOTAL',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                        Text('₹${state.cartTotal.toStringAsFixed(0)}',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('TURNAROUND',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                        Text('2–4 Days', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.navy)),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: ElevatedButton(
            onPressed: lines.isEmpty
                ? null
                : () async {
                    if (!state.isSignedIn) {
                      final ok = await showAuthSheet(context);
                      if (!ok || !context.mounted) return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CheckoutScreen()),
                    );
                  },
            child: const Text('Continue to Checkout'),
          ),
        ),
      ),
    );
  }
}
