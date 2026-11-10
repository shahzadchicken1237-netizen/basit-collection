/// Backend ka address.
///
/// - Android emulator:      http://10.0.2.2:8000   (default)
/// - Asal phone (same WiFi): http://<computer-ka-IP>:8000   e.g. http://192.168.1.5:8000
/// - Live server:            https://api.basitcollection.pk
///
/// Run karte waqt badal sakte hain:
///   flutter run --dart-define=API_URL=http://192.168.1.5:8000
class Config {
  static const String apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  static const String appName = 'Basit Collection';

  /// Relative image path (/uploads/x.jpg) ko poora URL banata hai.
  static String imageUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http')) return path;
    return '$apiUrl${path.startsWith('/') ? '' : '/'}$path';
  }
}
