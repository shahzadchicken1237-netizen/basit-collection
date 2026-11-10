import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

/// Pasandeeda (❤️) products. Phone mein save hote hain.
class WishlistProvider extends ChangeNotifier {
  final List<Product> _items = [];

  List<Product> get items => List.unmodifiable(_items);
  int get count => _items.length;
  bool contains(int productId) => _items.any((p) => p.id == productId);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('wishlist');
    if (raw == null) return;
    try {
      _items
        ..clear()
        ..addAll((jsonDecode(raw) as List).map((e) => Product.fromJson(e)));
      notifyListeners();
    } catch (_) {
      await prefs.remove('wishlist');
    }
  }

  /// true = add hua, false = hata diya gaya.
  bool toggle(Product p) {
    final i = _items.indexWhere((e) => e.id == p.id);
    final added = i < 0;
    if (added) {
      _items.insert(0, p);
    } else {
      _items.removeAt(i);
    }
    notifyListeners();
    _persist();
    return added;
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('wishlist', jsonEncode(_items.map((e) => e.toJson()).toList()));
  }
}
