import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/location_service.dart';

class CartLine {
  final ServiceItem item;
  int quantity;

  CartLine({required this.item, this.quantity = 1});

  double get subtotal => item.price * quantity;
}

class AppState extends ChangeNotifier {
  final ApiClient api = ApiClient();

  static const _kToken = 'wnl_customer_token';
  static const _kEmail = 'wnl_customer_email';
  static const _kShopSlug = 'wnl_customer_shop_slug';
  static const _kShopName = 'wnl_customer_shop_name';

  bool initializing = true;
  bool loadingCatalog = false;
  bool loadingOrders = false;
  bool locatingShop = false;
  String? error;
  String? locationNote;

  String? token;
  String? userEmail;
  String? customerName;
  String? customerPhone;
  String shopRole = '';

  List<ShopSummary> shops = [];
  ShopSummary? activeShop;

  List<ServiceCategory> categories = [];
  List<BookingDay> bookingDays = [];
  List<CustomerAddress> addresses = [];
  List<CustomerOrder> orders = [];

  final Map<String, CartLine> _cart = {};
  String? selectedDate;
  int? selectedSlotId;
  int? selectedAddressId;
  String bookingNote = '';
  String? trackedOrderNumber;
  int currentTab = 0; // 0 Home, 1 Bookings, 2 Tracking, 3 Profile

  AppState() {
    api.tokenProvider = () => token;
    api.tenantProvider = () => activeShop?.slug;
    _restore();
  }

  bool get isSignedIn => token != null && token!.isNotEmpty;
  String get displayFirstName {
    final n = (customerName ?? '').trim();
    if (n.isNotEmpty) return n.split(RegExp(r'\s+')).first;
    if (userEmail != null && userEmail!.contains('@')) return userEmail!.split('@').first;
    return 'Guest';
  }

  List<CartLine> get cartLines => _cart.values.toList();
  int get cartCount => _cart.values.fold(0, (s, l) => s + l.quantity);
  double get cartTotal => _cart.values.fold(0.0, (s, l) => s + l.subtotal);

  CustomerOrder? get activeOrder {
    for (final o in orders) {
      if (o.isActive) return o;
    }
    return null;
  }

  CustomerOrder? get trackedOrder {
    if (trackedOrderNumber != null) {
      for (final o in orders) {
        if (o.orderNumber == trackedOrderNumber) return o;
      }
    }
    return activeOrder ?? (orders.isNotEmpty ? orders.first : null);
  }

  CustomerAddress? get selectedAddress {
    if (selectedAddressId != null) {
      for (final a in addresses) {
        if (a.id == selectedAddressId) return a;
      }
    }
    for (final a in addresses) {
      if (a.isDefault) return a;
    }
    return addresses.isNotEmpty ? addresses.first : null;
  }

  void setTab(int index) {
    currentTab = index;
    notifyListeners();
  }

  void setTrackedOrder(String orderNumber) {
    trackedOrderNumber = orderNumber;
    currentTab = 2;
    notifyListeners();
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      token = prefs.getString(_kToken);
      userEmail = prefs.getString(_kEmail);
      final savedSlug = prefs.getString(_kShopSlug);
      final savedName = prefs.getString(_kShopName);
      if (savedSlug != null && savedSlug.isNotEmpty) {
        activeShop = ShopSummary(slug: savedSlug, name: savedName ?? savedSlug);
      }

      await refreshShops();
      if (activeShop == null) {
        await detectNearestShop(silent: true);
      }
      if (activeShop != null) {
        await loadCatalog();
      }
      if (isSignedIn) {
        await refreshAccountData();
      }
    } catch (_) {
      // Allow UI to render cleanly even if local backend isn't running yet.
    } finally {
      initializing = false;
      notifyListeners();
    }
  }

  Future<void> refreshShops({String query = '', double? lat, double? lng}) async {
    try {
      shops = await api.searchShops(query, lat: lat, lng: lng);
      if (activeShop == null && shops.isNotEmpty) {
        await selectShop(shops.first, reload: false);
      } else if (activeShop != null) {
        for (final s in shops) {
          if (s.slug == activeShop!.slug) {
            activeShop = s;
            break;
          }
        }
      }
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    }
    notifyListeners();
  }

  Future<void> detectNearestShop({bool silent = false}) async {
    locatingShop = true;
    if (!silent) locationNote = null;
    notifyListeners();
    try {
      final loc = await LocationService.currentPosition();
      if (loc.hasCoords) {
        await refreshShops(lat: loc.lat, lng: loc.lng);
        if (shops.isNotEmpty) {
          await selectShop(shops.first);
          locationNote = shops.first.distanceKm != null
              ? 'Nearest: ${shops.first.name} (${shops.first.distanceKm!.toStringAsFixed(1)} km)'
              : 'Selected: ${shops.first.name}';
        } else {
          locationNote = 'No shops found near your location.';
        }
      } else if (!silent) {
        locationNote = loc.error ?? 'Could not detect GPS location.';
      }
    } finally {
      locatingShop = false;
      notifyListeners();
    }
  }

  Future<void> selectShop(ShopSummary shop, {bool reload = true}) async {
    final changed = activeShop?.slug != shop.slug;
    activeShop = shop;
    if (changed) {
      _cart.clear();
      selectedDate = null;
      selectedSlotId = null;
      bookingDays = [];
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kShopSlug, shop.slug);
    await prefs.setString(_kShopName, shop.name);
    notifyListeners();
    if (reload) {
      await loadCatalog();
      if (isSignedIn) {
        await refreshAccountData();
      }
    }
  }

  Future<void> loadCatalog() async {
    if (activeShop == null) return;
    loadingCatalog = true;
    error = null;
    notifyListeners();
    try {
      if (isSignedIn) {
        try {
          final (cats, days) = await api.fetchBookingOptions();
          categories = cats;
          bookingDays = days;
          if (bookingDays.isNotEmpty && selectedDate == null) {
            selectedDate = bookingDays.first.date;
            if (bookingDays.first.slots.isNotEmpty) {
              selectedSlotId = bookingDays.first.slots.first.id;
            }
          }
          return;
        } on ApiException {
          // If user hasn't joined this shop yet, fall back to public rate card.
        }
      }
      categories = await api.fetchRateCard();
    } on ApiException catch (e) {
      error = e.message;
    } finally {
      loadingCatalog = false;
      notifyListeners();
    }
  }

  // ── Cart & Booking ──────────────────────────────────────────────────────

  int quantityFor(ServiceItem item) => _cart[item.cartKey]?.quantity ?? 0;

  void incrementItem(ServiceItem item) {
    final key = item.cartKey;
    if (_cart.containsKey(key)) {
      _cart[key]!.quantity += 1;
    } else {
      _cart[key] = CartLine(item: item, quantity: 1);
    }
    notifyListeners();
  }

  void decrementItem(ServiceItem item) {
    final key = item.cartKey;
    final line = _cart[key];
    if (line == null) return;
    if (line.quantity <= 1) {
      _cart.remove(key);
    } else {
      line.quantity -= 1;
    }
    notifyListeners();
  }

  void clearCart() {
    _cart.clear();
    notifyListeners();
  }

  void setSchedule(String date, int? slotId) {
    selectedDate = date;
    selectedSlotId = slotId;
    notifyListeners();
  }

  void setBookingNote(String value) {
    bookingNote = value;
  }

  void setSelectedAddress(int id) {
    selectedAddressId = id;
    notifyListeners();
  }

  // ── Auth ────────────────────────────────────────────────────────────────

  Future<String?> loginWithPassword(String email, String password) async {
    try {
      final res = await api.login(email.trim(), password);
      await _persistSession(res['token'].toString(), (res['email'] ?? email).toString());
      await refreshAccountData();
      await loadCatalog();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> signUpWithPassword({
    required String email,
    required String password,
    required String name,
    required String phone,
  }) async {
    try {
      await api.signUp(
        email: email.trim(),
        password: password,
        name: name.trim(),
        phone: phone.trim(),
      );
      customerName = name.trim();
      customerPhone = phone.trim();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> requestOtp(String email) async {
    try {
      await api.requestEmailCode(email.trim());
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> verifyOtp(String email, String code) async {
    try {
      final res = await api.verifyEmailCode(email.trim(), code.trim());
      await _persistSession(res['token'].toString(), (res['email'] ?? email).toString());
      await refreshAccountData();
      await loadCatalog();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<void> _persistSession(String newToken, String email) async {
    token = newToken;
    userEmail = email;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kToken, newToken);
    await prefs.setString(_kEmail, email);
    notifyListeners();
  }

  Future<void> signOut() async {
    token = null;
    userEmail = null;
    customerName = null;
    customerPhone = null;
    shopRole = '';
    orders = [];
    addresses = [];
    bookingDays = [];
    trackedOrderNumber = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kToken);
    await prefs.remove(_kEmail);
    notifyListeners();
    await loadCatalog();
  }

  Future<void> refreshAccountData() async {
    if (!isSignedIn) return;
    loadingOrders = true;
    notifyListeners();
    try {
      final me = await api.fetchMe();
      shopRole = (me['role'] ?? '').toString();
      userEmail = (me['email'] ?? userEmail)?.toString();
      if (me['customer'] is Map) {
        final c = Map<String, dynamic>.from(me['customer'] as Map);
        customerName = c['name']?.toString();
        customerPhone = c['phone']?.toString();
      }
      if (activeShop != null) {
        try {
          orders = await api.fetchOrders();
          addresses = await api.fetchAddresses();
          if (selectedAddress == null && addresses.isNotEmpty) {
            selectedAddressId = addresses.first.id;
          }
        } on ApiException {
          // Customer might not have joined the currently selected shop yet.
        }
      }
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await signOut();
      } else {
        error = e.message;
      }
    } finally {
      loadingOrders = false;
      notifyListeners();
    }
  }

  Future<String?> ensureJoined({String? name, String? phone}) async {
    if (!isSignedIn) return 'Please sign in first.';
    try {
      await api.joinShop(name: name, phone: phone);
      await refreshAccountData();
      await loadCatalog();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<(CustomerOrder?, String?)> submitBooking() async {
    if (!isSignedIn) return (null, 'Please sign in to place a booking.');
    if (activeShop == null) return (null, 'Please select a laundry shop first.');
    if (_cart.isEmpty) return (null, 'Add at least one item to your bag.');
    final addr = selectedAddress;
    if (addr == null) return (null, 'Please add or choose a pickup address.');
    if (selectedDate == null || selectedSlotId == null) {
      return (null, 'Please choose a pickup date and time slot.');
    }

    final payload = {
      'items': [
        for (final line in _cart.values)
          {
            if (line.item.id != null) 'item_id': line.item.id,
            'name': line.item.name,
            'quantity': line.quantity,
          },
      ],
      'pickup_date': selectedDate,
      'slot_id': selectedSlotId,
      'address_id': addr.id,
      if (bookingNote.trim().isNotEmpty) 'notes': bookingNote.trim(),
    };

    try {
      final key = 'mob-${DateTime.now().microsecondsSinceEpoch}';
      final order = await api.placeOrder(payload, key);
      orders.insert(0, order);
      trackedOrderNumber = order.orderNumber;
      _cart.clear();
      bookingNote = '';
      notifyListeners();
      return (order, null);
    } on ApiException catch (e) {
      return (null, e.message);
    }
  }

  Future<String?> saveAddress({
    required String label,
    required String address,
    required String pinCode,
    String instructions = '',
    bool isDefault = false,
    int? id,
  }) async {
    try {
      final saved = await api.saveAddress(
        {
          'label': label,
          'address': address,
          'pin_code': pinCode,
          'instructions': instructions,
          'is_default': isDefault,
        },
        id: id,
      );
      addresses = await api.fetchAddresses();
      selectedAddressId = saved.id;
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> deleteAddress(int id) async {
    try {
      await api.deleteAddress(id);
      addresses.removeWhere((a) => a.id == id);
      if (selectedAddressId == id) {
        selectedAddressId = addresses.isNotEmpty ? addresses.first.id : null;
      }
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> reportIssue(String orderNumber, String category, String message) async {
    try {
      await api.reportIssue(orderNumber, category, message);
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> updateProfile({required String name, required String phone}) async {
    try {
      await api.updateCustomerMe({'name': name.trim(), 'phone': phone.trim()});
      customerName = name.trim();
      customerPhone = phone.trim();
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }
}
