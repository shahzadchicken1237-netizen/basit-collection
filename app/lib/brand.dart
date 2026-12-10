/// Ek hi code se do apps: "Basit Collections" aur "Basit Mart".
///
/// Kaun si app banani hai, ye build ke waqt BRAND batata hai:
///   flutter run   --flavor basit     --dart-define=BRAND=basit
///   flutter run   --flavor basitmart --dart-define=BRAND=basitmart
/// (tool/build_basit.ps1 aur tool/build_basitmart.ps1 ye khud karte hain)
///
/// Android ka package name, phone par app ka naam, icon aur signing key
/// android/app/build.gradle.kts ke "productFlavors" mein hain.
library;

const String brandId = String.fromEnvironment('BRAND', defaultValue: 'basit');

/// true = Basit Mart (Black + Gold), false = Basit Collections (Navy + Coral)
const bool isBasitMart = brandId == 'basitmart';

class Brand {
  /// Poora naam (app ka title, home header, login waghera)
  static const String name = isBasitMart ? 'Basit Mart' : 'Basit Collections';

  /// Splash screen ka bada naam (do hisson mein)
  static const String splashTop = 'BASIT';
  static const String splashBottom = isBasitMart ? 'M A R T' : 'C O L L E C T I O N';

  /// Logo ke bag par likha harf
  static const String logoLetter = 'B';
}
