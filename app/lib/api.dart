import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'models.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, [this.statusCode]);
  @override
  String toString() => message;
}

class Api {
  Api._();
  static final Api instance = Api._();

  String? token;
  void Function()? onUnauthorized;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && v.toString().isNotEmpty) q[k] = v.toString();
    });
    return Uri.parse('${Config.apiUrl}$path').replace(queryParameters: q.isEmpty ? null : q);
  }

  Future<dynamic> _send(Future<http.Response> Function() call) async {
    http.Response res;
    try {
      // Free server (Render) so jaye to jaagne mein ~30-50 sec lagte hain, is liye lamba intezar
      res = await call().timeout(const Duration(seconds: 60));
    } on SocketException {
      throw ApiException('Please check your internet connection');
    } on TimeoutException {
      throw ApiException('The server is waking up — please try again in a few seconds');
    } on http.ClientException {
      throw ApiException('Could not connect to the server');
    }

    final body = res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    if (res.statusCode >= 200 && res.statusCode < 300) return body;

    if (res.statusCode == 401) onUnauthorized?.call();
    throw ApiException(_errorMessage(body), res.statusCode);
  }

  String _errorMessage(dynamic body) {
    if (body is Map && body['detail'] != null) {
      final d = body['detail'];
      if (d is String) return d;
      if (d is List && d.isNotEmpty) {
        final first = d.first;
        final field = (first['loc'] as List?)?.last?.toString() ?? '';
        const names = {
          'phone': 'Phone number',
          'customer_phone': 'Phone number',
          'password': 'Password (at least 6 characters)',
          'name': 'Name',
          'customer_name': 'Name',
          'email': 'Email',
          'address': 'Address',
          'city': 'City',
        };
        return '${names[field] ?? field} is not valid';
      }
    }
    return 'Something went wrong, please try again';
  }

  Future<dynamic> get(String path, [Map<String, dynamic>? query]) =>
      _send(() => http.get(_uri(path, query), headers: _headers));

  Future<dynamic> post(String path, [Object? body]) =>
      _send(() => http.post(_uri(path), headers: _headers, body: jsonEncode(body ?? {})));

  Future<dynamic> patch(String path, Object body) =>
      _send(() => http.patch(_uri(path), headers: _headers, body: jsonEncode(body)));

  Future<dynamic> delete(String path) => _send(() => http.delete(_uri(path), headers: _headers));

  /// Server ko jaga deta hai (app khulte hi). Jawab ka intezar ya error — kuch nahi.
  void wake() {
    http.get(_uri('/health')).timeout(const Duration(seconds: 70)).then((_) {}, onError: (_) {});
  }

  // ---------- Catalog ----------
  Future<HomeData> home() async => HomeData.fromJson(await get('/home'));

  Future<StoreInfo> store() async => StoreInfo.fromJson(await get('/store'));

  Future<List<Category>> categories() async =>
      (await get('/categories') as List).map((e) => Category.fromJson(e)).toList();

  Future<ProductPage> products({
    int? categoryId,
    String? q,
    bool onSale = false,
    String sort = 'new',
    int page = 1,
  }) async {
    final j = await get('/products', {
      'category_id': categoryId,
      'q': q,
      'on_sale': onSale ? 'true' : null,
      'sort': sort,
      'page': page,
      'page_size': 20,
    });
    return ProductPage((j['items'] as List).map((e) => Product.fromJson(e)).toList(), j['total']);
  }

  Future<Product> product(int id) async => Product.fromJson(await get('/products/$id'));

  Future<List<Product>> related(int id) async =>
      (await get('/products/$id/related') as List).map((e) => Product.fromJson(e)).toList();

  // ---------- Auth ----------
  Future<Map<String, dynamic>> login(String login, String password) async =>
      await post('/auth/login', {'login': login, 'password': password});

  Future<Map<String, dynamic>> register(String name, String phone, String? email, String password) async =>
      await post('/auth/register', {
        'name': name,
        'phone': phone,
        if (email != null && email.isNotEmpty) 'email': email,
        'password': password,
      });

  Future<void> deleteAccount() => delete('/auth/me');

  // ---------- Cart & Orders ----------
  Future<Quote> quote(List<Map<String, dynamic>> items, String? promo) async =>
      Quote.fromJson(await post('/cart/quote', {'items': items, 'promo_code': promo}));

  /// Returns (order, paymentUrl)
  Future<(Order, String?)> placeOrder(Map<String, dynamic> data) async {
    final j = await post('/orders', data);
    return (Order.fromJson(j['order']), j['payment_url'] as String?);
  }

  Future<List<Order>> orders() async => (await get('/orders') as List).map((e) => Order.fromJson(e)).toList();

  Future<Order> order(int id) async => Order.fromJson(await get('/orders/$id'));

  Future<Order> cancelOrder(int id) async => Order.fromJson(await post('/orders/$id/cancel'));

  Future<String?> retryPayment(int id) async => (await post('/orders/$id/pay'))['payment_url'];
}
