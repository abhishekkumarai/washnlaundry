class ShopSummary {
  final String slug;
  final String name;
  final String city;
  final String address;
  final String pinCode;
  final String phone;
  final String whatsapp;
  final String email;
  final double? distanceKm;

  const ShopSummary({
    required this.slug,
    required this.name,
    this.city = '',
    this.address = '',
    this.pinCode = '',
    this.phone = '',
    this.whatsapp = '',
    this.email = '',
    this.distanceKm,
  });

  factory ShopSummary.fromJson(Map<String, dynamic> json) => ShopSummary(
        slug: (json['slug'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        city: (json['city'] ?? '').toString(),
        address: (json['address'] ?? '').toString(),
        pinCode: (json['pin_code'] ?? '').toString(),
        phone: (json['phone'] ?? '').toString(),
        whatsapp: (json['whatsapp'] ?? '').toString(),
        email: (json['email'] ?? '').toString(),
        distanceKm: (json['distance_km'] as num?)?.toDouble(),
      );
}

class ServiceItem {
  final int? id;
  final String name;
  final String categoryName;
  final double price;
  final String unit;

  const ServiceItem({
    this.id,
    required this.name,
    required this.categoryName,
    required this.price,
    this.unit = 'PIECE',
  });

  String get unitShort {
    switch (unit.toUpperCase()) {
      case 'KG':
        return 'Kg';
      case 'SQFT':
        return 'Sq.ft';
      case 'SET':
        return 'Set';
      case 'PAIR':
        return 'Pair';
      default:
        return 'Pc';
    }
  }

  String get cartKey => id != null ? 'id:$id' : '$categoryName::$name';

  factory ServiceItem.fromJson(Map<String, dynamic> json, String categoryName) => ServiceItem(
        id: (json['id'] as num?)?.toInt(),
        name: (json['name'] ?? '').toString(),
        categoryName: categoryName,
        price: (json['price'] as num?)?.toDouble() ?? 0,
        unit: (json['unit'] ?? 'PIECE').toString(),
      );
}

class ServiceCategory {
  final int? id;
  final String name;
  final List<ServiceItem> items;

  const ServiceCategory({
    this.id,
    required this.name,
    required this.items,
  });

  double get minPrice {
    if (items.isEmpty) return 0;
    return items.map((i) => i.price).reduce((a, b) => a < b ? a : b);
  }

  factory ServiceCategory.fromJson(Map<String, dynamic> json) {
    final catName = (json['name'] ?? '').toString();
    final rawItems = (json['items'] as List?) ?? const [];
    return ServiceCategory(
      id: (json['id'] as num?)?.toInt(),
      name: catName,
      items: rawItems
          .map((e) => ServiceItem.fromJson(Map<String, dynamic>.from(e as Map), catName))
          .toList(),
    );
  }
}

class TimeSlotOption {
  final int id;
  final String label;
  final int? remaining;

  const TimeSlotOption({
    required this.id,
    required this.label,
    this.remaining,
  });

  factory TimeSlotOption.fromJson(Map<String, dynamic> json) => TimeSlotOption(
        id: (json['id'] as num).toInt(),
        label: (json['label'] ?? '').toString(),
        remaining: (json['remaining'] as num?)?.toInt(),
      );
}

class BookingDay {
  final String date;
  final List<TimeSlotOption> slots;

  const BookingDay({required this.date, required this.slots});

  factory BookingDay.fromJson(Map<String, dynamic> json) => BookingDay(
        date: (json['date'] ?? '').toString(),
        slots: ((json['slots'] as List?) ?? const [])
            .map((e) => TimeSlotOption.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class CustomerAddress {
  final int id;
  final String label;
  final String address;
  final String pinCode;
  final String instructions;
  final bool isDefault;

  const CustomerAddress({
    required this.id,
    required this.label,
    required this.address,
    this.pinCode = '',
    this.instructions = '',
    this.isDefault = false,
  });

  factory CustomerAddress.fromJson(Map<String, dynamic> json) => CustomerAddress(
        id: (json['id'] as num).toInt(),
        label: (json['label'] ?? 'HOME').toString(),
        address: (json['address'] ?? '').toString(),
        pinCode: (json['pin_code'] ?? '').toString(),
        instructions: (json['instructions'] ?? '').toString(),
        isDefault: json['is_default'] == true,
      );
}

class OrderLine {
  final String title;
  final String serviceType;
  final int quantity;
  final double unitPrice;
  final double totalPrice;

  const OrderLine({
    required this.title,
    this.serviceType = '',
    this.quantity = 1,
    this.unitPrice = 0,
    this.totalPrice = 0,
  });

  factory OrderLine.fromJson(Map<String, dynamic> json) => OrderLine(
        title: (json['item_title'] ?? json['title'] ?? json['name'] ?? 'Item').toString(),
        serviceType: (json['service_type'] ?? '').toString(),
        quantity: (json['quantity'] as num?)?.toInt() ?? 1,
        unitPrice: (json['unit_price'] as num?)?.toDouble() ?? 0,
        totalPrice: (json['total_price'] as num?)?.toDouble() ?? 0,
      );
}

class CustomerOrder {
  final String orderNumber;
  final String status;
  final String paymentStatus;
  final double totalAmount;
  final double paidAmount;
  final double dueAmount;
  final String? scheduledDate;
  final String? createdAt;
  final String? address;
  final String? notes;
  final List<OrderLine> items;

  const CustomerOrder({
    required this.orderNumber,
    required this.status,
    this.paymentStatus = 'UNPAID',
    this.totalAmount = 0,
    this.paidAmount = 0,
    this.dueAmount = 0,
    this.scheduledDate,
    this.createdAt,
    this.address,
    this.notes,
    this.items = const [],
  });

  bool get isActive => !const {'DELIVERED', 'CANCELLED'}.contains(status.toUpperCase());

  String get displayStatus {
    switch (status.toUpperCase()) {
      case 'PLACED':
        return 'Order Placed';
      case 'PROCESSING':
        return 'Processing';
      case 'IRONING':
        return 'Steam Press';
      case 'READY':
        return 'Ready';
      case 'OUT_FOR_DELIVERY':
        return 'Out for Delivery';
      case 'DELIVERED':
        return 'Completed';
      case 'CANCELLED':
        return 'Cancelled';
      default:
        return status;
    }
  }

  String get primaryServiceTitle =>
      items.isNotEmpty && items.first.serviceType.isNotEmpty ? items.first.serviceType : 'Laundry Order';

  factory CustomerOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List?) ?? const [];
    return CustomerOrder(
      orderNumber: (json['order_number'] ?? '').toString(),
      status: (json['status'] ?? 'PLACED').toString(),
      paymentStatus: (json['payment_status'] ?? 'UNPAID').toString(),
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
      paidAmount: (json['paid_amount'] as num?)?.toDouble() ?? 0,
      dueAmount: (json['due_amount'] as num?)?.toDouble() ?? 0,
      scheduledDate: json['scheduled_date']?.toString(),
      createdAt: json['created_at']?.toString(),
      address: (json['pickup_address'] ?? json['address'])?.toString(),
      notes: json['notes']?.toString(),
      items: rawItems
          .map((e) => OrderLine.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}
