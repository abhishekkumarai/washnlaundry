import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ApiClient {
  static String get baseUrl {
    const defined = String.fromEnvironment('API_BASE_URL', defaultValue: '');
    if (defined.isNotEmpty) return defined;
    if (kIsWeb) return 'http://127.0.0.1:8000/api';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api';
    }
    return 'http://127.0.0.1:8000/api';
  }

  String? Function()? tokenProvider;
  String? Function()? tenantProvider;

  static const _timeout = Duration(seconds: 30);

  Uri _uri(String path, [Map<String, String>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$baseUrl$normalized').replace(
      queryParameters: (query == null || query.isEmpty) ? null : query,
    );
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool auth = true,
    Map<String, String>? extraHeaders,
  }) async {
    final uri = _uri(path, query);
    final token = auth ? tokenProvider?.call() : null;
    final tenant = tenantProvider?.call();
    final headers = <String, String>{
      if (method == 'POST' || method == 'PATCH') 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      if (tenant != null && tenant.isNotEmpty) 'X-Tenant-ID': tenant,
      ...?extraHeaders,
    };

    try {
      late http.Response res;
      switch (method) {
        case 'GET':
          res = await http.get(uri, headers: headers).timeout(_timeout);
          break;
        case 'POST':
          res = await http.post(uri, headers: headers, body: jsonEncode(body ?? {})).timeout(_timeout);
          break;
        case 'PATCH':
          res = await http.patch(uri, headers: headers, body: jsonEncode(body ?? {})).timeout(_timeout);
          break;
        case 'DELETE':
          res = await http.delete(uri, headers: headers).timeout(_timeout);
          break;
        default:
          throw ApiException('Unsupported method $method');
      }

      if (res.statusCode >= 200 && res.statusCode < 300) {
        if (res.body.isEmpty) return null;
        return jsonDecode(res.body);
      }

      throw ApiException(_extractError(res.body, res.statusCode), statusCode: res.statusCode);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Unable to reach server ($baseUrl). Check that the backend is running.');
    }
  }

  static String _extractError(String body, int statusCode) {
    if (statusCode >= 500) return 'Server error. Please try again shortly.';
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        if (decoded['detail'] != null) return decoded['detail'].toString();
        if (decoded['error'] != null) return decoded['error'].toString();
        if (decoded['non_field_errors'] is List && (decoded['non_field_errors'] as List).isNotEmpty) {
          return (decoded['non_field_errors'] as List).first.toString();
        }
        for (final entry in decoded.entries) {
          final v = entry.value;
          if (v is List && v.isNotEmpty) return v.first.toString();
          if (v is String && v.isNotEmpty) return v;
        }
      }
    } catch (_) {}
    return 'Request failed ($statusCode).';
  }

  // ── Shops & Public Catalog (Guest-friendly) ─────────────────────────────

  Future<List<ShopSummary>> searchShops(String q, {double? lat, double? lng}) async {
    final data = await _send(
      'GET',
      '/customer/shops/',
      auth: false,
      query: {
        'q': q,
        if (lat != null) 'lat': lat.toStringAsFixed(5),
        if (lng != null) 'lng': lng.toStringAsFixed(5),
      },
    ) as Map<String, dynamic>;
    return ((data['shops'] as List?) ?? const [])
        .map((e) => ShopSummary.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<ServiceCategory>> fetchRateCard() async {
    final data = await _send('GET', '/customer/rate-card/', auth: false) as Map<String, dynamic>;
    return ((data['categories'] as List?) ?? const [])
        .map((e) => ServiceCategory.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  // ── Auth (Email+Password & Email OTP) ───────────────────────────────────

  Future<Map<String, dynamic>> login(String email, String password) async =>
      Map<String, dynamic>.from(
        await _send('POST', '/auth/login/', auth: false, body: {
          'email': email,
          'password': password,
        }) as Map,
      );

  Future<void> signUp({
    required String email,
    required String password,
    required String name,
    required String phone,
  }) async {
    await _send('POST', '/auth/signup/', auth: false, body: {
      'email': email,
      'password': password,
      'name': name,
      'phone': phone,
    });
  }

  Future<void> requestEmailCode(String email) async {
    await _send('POST', '/auth/email-code/request/', auth: false, body: {'email': email});
  }

  Future<Map<String, dynamic>> verifyEmailCode(String email, String code) async =>
      Map<String, dynamic>.from(
        await _send('POST', '/auth/email-code/verify/', auth: false, body: {
          'email': email,
          'code': code,
        }) as Map,
      );

  Future<Map<String, dynamic>> fetchMe() async =>
      Map<String, dynamic>.from(await _send('GET', '/me/') as Map);

  Future<Map<String, dynamic>> fetchCustomerMe() async =>
      Map<String, dynamic>.from(await _send('GET', '/customer/me/') as Map);

  Future<Map<String, dynamic>> updateCustomerMe(Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(await _send('PATCH', '/customer/me/', body: body) as Map);

  Future<Map<String, dynamic>> joinShop({String? name, String? phone}) async =>
      Map<String, dynamic>.from(
        await _send('POST', '/customer/join/', body: {
          if (name != null && name.isNotEmpty) 'name': name,
          if (phone != null && phone.isNotEmpty) 'phone': phone,
        }) as Map,
      );

  // ── Booking, Orders & Addresses ─────────────────────────────────────────

  Future<(List<ServiceCategory>, List<BookingDay>)> fetchBookingOptions() async {
    final data = await _send('GET', '/customer/booking-options/') as Map<String, dynamic>;
    final cats = ((data['categories'] as List?) ?? const [])
        .map((e) => ServiceCategory.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final days = ((data['days'] as List?) ?? const [])
        .map((e) => BookingDay.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return (cats, days);
  }

  Future<CustomerOrder> placeOrder(Map<String, dynamic> body, String idempotencyKey) async {
    final data = await _send(
      'POST',
      '/customer/orders/',
      body: body,
      extraHeaders: {'Idempotency-Key': idempotencyKey},
    ) as Map<String, dynamic>;
    final orderMap = data['order'] is Map ? Map<String, dynamic>.from(data['order'] as Map) : data;
    return CustomerOrder.fromJson(orderMap);
  }

  Future<List<CustomerOrder>> fetchOrders() async {
    final data = await _send('GET', '/customer/orders/');
    final list = data is Map ? ((data['orders'] ?? data['results'] ?? const []) as List) : (data as List);
    return list.map((e) => CustomerOrder.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<CustomerOrder> fetchOrderDetail(String orderNumber) async {
    final data = await _send('GET', '/customer/orders/${Uri.encodeComponent(orderNumber)}/')
        as Map<String, dynamic>;
    final orderMap = data['order'] is Map ? Map<String, dynamic>.from(data['order'] as Map) : data;
    return CustomerOrder.fromJson(orderMap);
  }

  Future<void> reportIssue(String orderNumber, String category, String message) async {
    await _send(
      'POST',
      '/customer/orders/${Uri.encodeComponent(orderNumber)}/issues/',
      body: {'category': category, 'message': message},
    );
  }

  Future<List<CustomerAddress>> fetchAddresses() async {
    final data = await _send('GET', '/customer/addresses/') as Map<String, dynamic>;
    return ((data['addresses'] as List?) ?? const [])
        .map((e) => CustomerAddress.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<CustomerAddress> saveAddress(Map<String, dynamic> body, {int? id}) async {
    final data = await (id == null
        ? _send('POST', '/customer/addresses/', body: body)
        : _send('PATCH', '/customer/addresses/$id/', body: body)) as Map<String, dynamic>;
    final addrMap = data['address'] is Map ? Map<String, dynamic>.from(data['address'] as Map) : data;
    return CustomerAddress.fromJson(addrMap);
  }

  Future<void> deleteAddress(int id) async {
    await _send('DELETE', '/customer/addresses/$id/');
  }
}
