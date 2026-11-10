import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

class CartItem {
  final Product product;
  int quantity;
  final String? size;
  final String? color;

  CartItem({required this.product, required this.quantity, this.size, this.color});

  String get key => '${product.id}|${size ?? ''}|${color ?? ''}';
  double get lineTotal => product.finalPrice * quantity;

  Map<String, dynamic> toApi() => {
        'product_id': product.id,
        'quantity': quantity,
        'size': size,
        'color': color,
      };

  Map<String, dynamic> toJson() => {
        'product': product.toJson(),
        'quantity': quantity,
        'size': size,
        'color': color,
      };

  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
        product: Product.fromJson(j['product']),
        quantity: j['quantity'],
        size: j['size'],
        color: j['color'],
      );
}

class CartProvider extends ChangeNotifier {
  final List<CartItem> _items = [];

  List<CartItem> get items => List.unmodifiable(_items);
  int get count => _items.fold(0, (s, i) => s + i.quantity);
  double get subtotal => _items.fold(0, (s, i) => s + i.lineTotal);
  bool get isEmpty => _items.isEmpty;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('cart');
    if (raw == null) return;
    try {
      _items
        ..clear()
        ..addAll((jsonDecode(raw) as List).map((e) => CartItem.fromJson(e)));
      notifyListeners();
    } catch (_) {
      await prefs.remove('cart');
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cart', jsonEncode(_items.map((e) => e.toJson()).toList()));
  }

  /// Returns false if not enough stock.
  bool add(Product p, {int quantity = 1, String? size, String? color}) {
    final item = CartItem(product: p, quantity: quantity, size: size, color: color);
    final idx = _items.indexWhere((e) => e.key == item.key);
    final inCart = _items.where((e) => e.product.id == p.id).fold(0, (s, e) => s + e.quantity);
    if (inCart + quantity > p.stock) return false;
    if (idx >= 0) {
      _items[idx].quantity += quantity;
    } else {
      _items.add(item);
    }
    _persist();
    notifyListeners();
    return true;
  }

  bool setQuantity(CartItem item, int q) {
    if (q <= 0) {
      remove(item);
      return true;
    }
    final others = _items.where((e) => e.product.id == item.product.id && e.key != item.key).fold(0, (s, e) => s + e.quantity);
    if (others + q > item.product.stock) return false;
    item.quantity = q;
    _persist();
    notifyListeners();
    return true;
  }

  void remove(CartItem item) {
    _items.removeWhere((e) => e.key == item.key);
    _persist();
    notifyListeners();
  }

  void clear() {
    _items.clear();
    _persist();
    notifyListeners();
  }

  List<Map<String, dynamic>> toApi() => _items.map((e) => e.toApi()).toList();
}
