import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/cart_provider.dart';
import '../theme.dart';
import 'cart_screen.dart';
import 'categories_screen.dart';
import 'home_screen.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';

/// Bottom navigation: Home, Categories, Cart, Orders, Profile.
class Shell extends StatefulWidget {
  const Shell({super.key});

  static final GlobalKey<ShellState> shellKey = GlobalKey<ShellState>();

  /// Kisi bhi screen se tab badalne ke liye (0 Home, 1 Categories, 2 Cart, 3 Orders, 4 Profile)
  static void goTo(BuildContext context, int tab) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    shellKey.currentState?.setTab(tab);
  }

  @override
  State<Shell> createState() => ShellState();
}

class ShellState extends State<Shell> {
  int _index = 0;
  final _ordersKey = GlobalKey<OrdersScreenState>();

  void setTab(int i) {
    setState(() => _index = i);
    if (i == 3) _ordersKey.currentState?.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final cartCount = context.watch<CartProvider>().count;
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setTab(0);
      },
      child: Scaffold(
        // Content menu ke neeche tak jata hai; menu tairta hua dikhta hai
        extendBody: true,
        body: IndexedStack(
          index: _index,
          children: [
            const HomeScreen(),
            const CategoriesScreen(),
            const CartScreen(),
            OrdersScreen(key: _ordersKey),
            const ProfileScreen(),
          ],
        ),
        bottomNavigationBar: _FloatingNavBar(
          index: _index,
          cartCount: cartCount,
          onTap: (i) {
            if (i != _index) HapticFeedback.selectionClick();
            setTab(i);
          },
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.icon, this.activeIcon, this.label);
  final IconData icon;
  final IconData activeIcon;
  final String label;
}

const _navItems = [
  _NavItem(Icons.home_outlined, Icons.home_rounded, 'Home'),
  _NavItem(Icons.grid_view_outlined, Icons.grid_view_rounded, 'Categories'),
  _NavItem(Icons.shopping_bag_outlined, Icons.shopping_bag_rounded, 'Cart'),
  _NavItem(Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Orders'),
  _NavItem(Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
];

/// Neeche tairta hua navy menu. Paanchon tabs barabar chaudai ke; chune hue tab
/// ke icon ke peeche coral pill aati hai, kuch bhi apni jagah se nahi hilta.
class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({required this.index, required this.cartCount, required this.onTap});
  final int index;
  final int cartCount;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 0, 18, 12 + MediaQuery.paddingOf(context).bottom),
      child: Container(
        height: 62,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [AppColors.navyDark, AppColors.navy]),
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(color: AppColors.navy.withValues(alpha: 0.3), blurRadius: 24, offset: const Offset(0, 10)),
          ],
        ),
        child: Row(
          children: List.generate(_navItems.length, (i) {
            final item = _navItems[i];
            final active = i == index;
            return Expanded(
              child: Semantics(
                selected: active,
                button: true,
                label: item.label,
                child: InkResponse(
                  onTap: () => onTap(i),
                  radius: 34,
                  highlightColor: Colors.transparent,
                  splashColor: Colors.white.withValues(alpha: 0.08),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        width: 44,
                        height: 27,
                        decoration: BoxDecoration(
                          gradient: active ? AppColors.offerGradient : null,
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: active
                              ? [
                                  BoxShadow(
                                    color: AppColors.coral.withValues(alpha: 0.45),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: Badge(
                          isLabelVisible: i == 2 && cartCount > 0,
                          label: Text('$cartCount', style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700)),
                          backgroundColor: active ? AppColors.navy : AppColors.coral,
                          offset: const Offset(7, -5),
                          child: Icon(
                            active ? item.activeIcon : item.icon,
                            color: active ? Colors.white : Colors.white.withValues(alpha: 0.55),
                            size: 19,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 250),
                        style: TextStyle(
                          fontFamily: AppColors.font,
                          fontSize: 10,
                          height: 1.1,
                          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                          color: active ? Colors.white : Colors.white.withValues(alpha: 0.55),
                        ),
                        child: Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
