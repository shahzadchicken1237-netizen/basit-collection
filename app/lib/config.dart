import 'brand.dart';

/// Backend ka address.
///
/// - Live server (default):  https://basit-collection-api.onrender.com
/// - Local backend, asal phone (same WiFi): http://<computer-ka-IP>:8000
/// - Local backend, Android emulator:       http://10.0.2.2:8000
///
/// Run karte waqt badal sakte hain:
///   flutter run --dart-define=API_URL=http://192.168.100.7:8000
class Config {
  static const String apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://basit-collection-api.onrender.com',
  );

  static const String appName = Brand.name;

  /// Relative image path (/uploads/x.jpg) ko poora URL banata hai.
  static String imageUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http')) return path;
    return '$apiUrl${path.startsWith('/') ? '' : '/'}$path';
  }
}
