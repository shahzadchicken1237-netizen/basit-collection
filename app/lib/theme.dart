import 'package:flutter/material.dart';

import 'brand.dart';

/// App ka colour palette — brand ke hisaab se (lib/brand.dart).
///
/// Naam "navy" aur "coral" purane hain (har screen mein yahi istemal hote hain):
///   - navy  = primary (gehra rang: header, buttons, menu)
///   - coral = accent  (call-to-action, badges)
/// Basit Collections: Navy + Coral.   Basit Mart: Black + Gold.
/// Sale ke liye red aur success ke liye green dono apps mein same.
class AppColors {
  static const navy = isBasitMart ? Color(0xFF1A1A1A) : Color(0xFF1F3A5F); // primary
  static const navyDark = isBasitMart ? Color(0xFF0D0D0D) : Color(0xFF142842);
  static const navyDeep = isBasitMart ? Color(0xFF000000) : Color(0xFF0F2036); // splash/header ka sab se gehra
  static const navy2 = isBasitMart ? Color(0xFF3A3A3A) : Color(0xFF3D5A80); // gradient ka doosra rang
  static const navyLight = isBasitMart ? Color(0xFFF1EEE6) : Color(0xFFE8EEF5);
  static const coral = isBasitMart ? Color(0xFFB8891E) : Color(0xFFE07A5F); // accent / call-to-action
  static const coral2 = isBasitMart ? Color(0xFFD9AE45) : Color(0xFFF2A65A); // accent gradient ka doosra rang
  static const coralLight = isBasitMart ? Color(0xFFFAF1DA) : Color(0xFFFDECE7);
  static const ivory = isBasitMart ? Color(0xFFFAF8F3) : Color(0xFFF7F5F2); // background
  static const surface = Colors.white;
  static const text = Color(0xFF1F2933);
  static const muted = Color(0xFF6B7280);
  static const border = Color(0xFFE5E1DA);
  static const sale = Color(0xFFD64545);
  static const success = Color(0xFF2E7D5B);
  static const gold = Color(0xFFF2B544);
  static const shadow = isBasitMart ? Color(0x14000000) : Color(0x141F3A5F);

  /// App ka font (assets/fonts mein Poppins).
  static const font = 'Poppins';

  /// Poori app ke text ka size (1.0 = normal). Chhota/bada karna ho to sirf yahan badlein.
  static const textScale = 0.9;

  static const brandGradient = LinearGradient(
    colors: [navy, navy2],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const offerGradient = LinearGradient(
    colors: [coral, coral2],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.navy,
    primary: AppColors.navy,
    onPrimary: Colors.white,
    secondary: AppColors.coral,
    onSecondary: Colors.white,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    error: AppColors.sale,
  );

  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: AppColors.font);

  return base.copyWith(
    scaffoldBackgroundColor: AppColors.ivory,
    textTheme: base.textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.ivory,
      foregroundColor: AppColors.navy,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: AppColors.font, color: AppColors.navy, fontSize: 18, fontWeight: FontWeight.w700),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.coral,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size.fromHeight(46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: AppColors.font, fontSize: 14.5, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.navy,
        minimumSize: const Size.fromHeight(46),
        side: const BorderSide(color: AppColors.navy, width: 1.3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: AppColors.font, fontSize: 14.5, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.coral,
        textStyle: const TextStyle(fontFamily: AppColors.font, fontWeight: FontWeight.w600),
      ),
    ),
    // Screen badalte waqt smooth fade + slide
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.navy, width: 1.6),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: Colors.white,
      selectedColor: AppColors.navy,
      side: const BorderSide(color: AppColors.border),
      labelStyle: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600),
      secondaryLabelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.navyDark,
      contentTextStyle: const TextStyle(fontFamily: AppColors.font, color: Colors.white, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.coralLight,
      elevation: 3,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ),
    dividerColor: AppColors.border,
  );
}
