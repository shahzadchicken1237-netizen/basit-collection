import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../models.dart';

class AuthProvider extends ChangeNotifier {
  AppUser? user;
  bool ready = false;

  bool get isLoggedIn => user != null && Api.instance.token != null;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    final userJson = prefs.getString('user');
    if (token != null && userJson != null) {
      Api.instance.token = token;
      user = AppUser.fromJson(jsonDecode(userJson));
    }
    Api.instance.onUnauthorized = () {
      if (user != null) logout();
    };
    ready = true;
    notifyListeners();
  }

  Future<void> _save(Map<String, dynamic> res) async {
    Api.instance.token = res['access_token'];
    user = AppUser.fromJson(res['user']);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', res['access_token']);
    await prefs.setString('user', jsonEncode(user!.toJson()));
    notifyListeners();
  }

  Future<void> login(String login, String password) async {
    await _save(await Api.instance.login(login.trim(), password));
  }

  Future<void> register(String name, String phone, String? email, String password) async {
    await _save(await Api.instance.register(name.trim(), phone.trim(), email?.trim(), password));
  }

  Future<void> logout() async {
    Api.instance.token = null;
    user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('user');
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    await Api.instance.deleteAccount();
    await logout();
  }
}
