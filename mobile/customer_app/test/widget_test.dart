import 'package:flutter_test/flutter_test.dart';
import 'package:washnlaundry_customer/models/models.dart';
import 'package:washnlaundry_customer/providers/app_state.dart';

void main() {
  test('ServiceCategory parses min price and item units', () {
    final cat = ServiceCategory.fromJson({
      'id': 1,
      'name': 'Dry Cleaning',
      'items': [
        {'id': 10, 'name': 'Suit', 'price': 250, 'unit': 'PIECE'},
        {'id': 11, 'name': 'Shirt', 'price': 99, 'unit': 'PIECE'},
      ],
    });
    expect(cat.items.length, 2);
    expect(cat.minPrice, 99);
    expect(cat.items.first.unitShort, 'Pc');
  });

  test('CustomerOrder maps active and completed statuses', () {
    final active = CustomerOrder.fromJson({
      'order_number': 'WL-001',
      'status': 'OUT_FOR_DELIVERY',
      'total_amount': 450,
      'items': [
        {'item_title': 'Shirt', 'service_type': 'Dry Cleaning', 'quantity': 2, 'total_price': 200},
      ],
    });
    expect(active.isActive, true);
    expect(active.displayStatus, 'Out for Delivery');
    expect(active.primaryServiceTitle, 'Dry Cleaning');

    final done = CustomerOrder.fromJson({'order_number': 'WL-002', 'status': 'DELIVERED'});
    expect(done.isActive, false);
    expect(done.displayStatus, 'Completed');
  });

  test('AppState cart increments, decrements, and totals cleanly', () {
    final state = AppState();
    const shirt = ServiceItem(id: 1, name: 'Shirt', categoryName: 'Ironing', price: 20);
    state.incrementItem(shirt);
    state.incrementItem(shirt);
    expect(state.cartCount, 2);
    expect(state.cartTotal, 40);
    state.decrementItem(shirt);
    expect(state.cartCount, 1);
    state.decrementItem(shirt);
    expect(state.cartCount, 0);
  });
}
