import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'screens/splash_screen.dart';
import 'state/auth_provider.dart';
import 'state/cart_provider.dart';
import 'state/wishlist_provider.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));

  final auth = AuthProvider();
  final cart = CartProvider();
  final wishlist = WishlistProvider();
  await Future.wait([auth.load(), cart.load(), wishlist.load()]);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: cart),
        ChangeNotifierProvider.value(value: wishlist),
      ],
      child: const BasitCollectionApp(),
    ),
  );
}

class BasitCollectionApp extends StatelessWidget {
  const BasitCollectionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Config.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // Poori app ka text thora chhota (naazuk look). Phone ki apni font-size
      // setting bhi saath chalti hai, bas us ka 90% istemal hota hai.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(mq.textScaler.scale(1) * AppColors.textScale)),
          child: child!,
        );
      },
      home: const SplashScreen(),
    );
  }
}
