import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../brand.dart';
import '../config.dart';
import '../models.dart';
import '../state/auth_provider.dart';
import '../state/cart_provider.dart';
import '../state/wishlist_provider.dart';
import '../theme.dart';
import '../widgets/brand_logo.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import 'login_screen.dart';
import 'shell.dart';
import 'wishlist_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  StoreInfo? _store;
  int? _orderCount;
  int? _countFor; // kis user ke orders gine gaye

  @override
  void initState() {
    super.initState();
    Api.instance.store().then((s) {
      if (mounted) setState(() => _store = s);
    }).catchError((_) {});
  }

  void _loadOrderCount(int userId) {
    _countFor = userId;
    Api.instance.orders().then((o) {
      if (mounted) setState(() => _orderCount = o.length);
    }).catchError((_) {});
  }

  Future<void> _open(Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      showMsg(context, 'Could not open the link', error: true);
    }
  }

  Future<bool> _confirm({
    required IconData icon,
    required String title,
    required String body,
    required String yes,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: Icon(icon, color: AppColors.sale, size: 32),
        title: Text(title, style: const TextStyle(fontSize: 18)),
        content: Text(body, textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel', style: TextStyle(color: AppColors.muted))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes, style: const TextStyle(color: AppColors.sale))),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _logout() async {
    if (!await _confirm(
      icon: Icons.logout_rounded,
      title: 'Log out?',
      body: 'You can log back in anytime.',
      yes: 'Log out',
    )) {
      return;
    }
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    await context.read<AuthProvider>().logout();
    setState(() => _orderCount = null);
  }

  Future<void> _deleteAccount() async {
    if (!await _confirm(
      icon: Icons.delete_forever_rounded,
      title: 'Delete account?',
      body: 'Your account and personal information will be permanently deleted. This cannot be undone.',
      yes: 'Delete',
    )) {
      return;
    }
    if (!mounted) return;
    try {
      await context.read<AuthProvider>().deleteAccount();
      if (mounted) showMsg(context, 'Account deleted');
    } catch (e) {
      if (mounted) showMsg(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    if (user == null) {
      _countFor = null;
      _orderCount = null;
    } else if (_countFor != user.id) {
      _loadOrderCount(user.id);
    }
    final wa = _store?.supportWhatsapp?.replaceAll(RegExp(r'[^0-9]'), '');
    final phone = _store?.supportPhone;
    final wish = context.watch<WishlistProvider>().count;
    final cart = context.watch<CartProvider>().count;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        body: ListView(
          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
          children: [
            _header(user),
            Transform.translate(
              offset: const Offset(0, -34),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(children: [
                  // Stats
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: const [BoxShadow(color: Color(0x161F3A5F), blurRadius: 24, offset: Offset(0, 10))],
                    ),
                    child: Row(children: [
                      _stat(Icons.receipt_long_rounded, user == null ? '–' : '${_orderCount ?? '…'}', 'Orders',
                          AppColors.navy, () => Shell.goTo(context, 3)),
                      _divider(),
                      _stat(Icons.favorite_rounded, '$wish', 'Wishlist', AppColors.sale,
                          () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WishlistScreen()))),
                      _divider(),
                      _stat(Icons.shopping_bag_rounded, '$cart', 'In Cart', AppColors.coral, () => Shell.goTo(context, 2)),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  _group('Shopping', [
                    _tile(Icons.receipt_long_rounded, 'My Orders', 'Track & manage your orders', AppColors.navy,
                        () => Shell.goTo(context, 3)),
                    _tile(Icons.favorite_rounded, 'My Wishlist', 'Products you saved', AppColors.sale,
                        () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WishlistScreen()))),
                    _tile(Icons.shopping_bag_rounded, 'My Cart', 'Ready to checkout', AppColors.coral,
                        () => Shell.goTo(context, 2)),
                  ]),
                  _group('Help & Support', [
                    if (wa != null && wa.isNotEmpty)
                      _tile(Icons.chat_rounded, 'Chat on WhatsApp', 'Quick replies from our team', AppColors.success,
                          () => _open(Uri.parse('https://wa.me/$wa'))),
                    if (phone != null && phone.isNotEmpty)
                      _tile(Icons.call_rounded, 'Call us', phone, const Color(0xFF5B8BD0),
                          () => _open(Uri(scheme: 'tel', path: phone))),
                    _tile(Icons.privacy_tip_rounded, 'Privacy Policy', 'How we protect your data', const Color(0xFF7E57C2),
                        () => _open(Uri.parse('${Config.apiUrl}/privacy-policy${isBasitMart ? '?app=basitmart' : ''}'))),
                  ]),
                  if (user != null)
                    _group('Account', [
                      _tile(Icons.logout_rounded, 'Log out', null, AppColors.navy, _logout),
                      _tile(Icons.delete_forever_rounded, 'Delete Account', null, AppColors.sale, _deleteAccount, danger: true),
                    ]),
                  const SizedBox(height: 6),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const BrandLogo(size: 22),
                    const SizedBox(width: 8),
                    // Version pubspec.yaml se khud aata hai (har release par badalne ki zaroorat nahi)
                    FutureBuilder<PackageInfo>(
                      future: PackageInfo.fromPlatform(),
                      builder: (_, snap) => Text(
                        '${Config.appName}${snap.hasData ? ' · v${snap.data!.version}' : ''}',
                        style: const TextStyle(color: AppColors.muted, fontSize: 11.5),
                      ),
                    ),
                  ]),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(AppUser? user) {
    final top = MediaQuery.paddingOf(context).top;
    final w = MediaQuery.sizeOf(context).width;
    final initials = user == null
        ? ''
        : user.name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).take(2).map((e) => e[0].toUpperCase()).join();
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.navyDeep, AppColors.navy, AppColors.navy2],
          ),
        ),
        child: Stack(children: [
          Positioned(top: -w * 0.3, right: -w * 0.25, child: GlowBlob(size: w * 0.8, color: AppColors.coral, opacity: 0.3)),
          Positioned(bottom: -w * 0.4, left: -w * 0.3, child: GlowBlob(size: w * 0.8, color: AppColors.gold, opacity: 0.12)),
          Padding(
            padding: EdgeInsets.fromLTRB(20, top + 14, 20, 58),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Profile', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 20),
              Row(children: [
                // Avatar with gradient ring
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.offerGradient),
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                    alignment: Alignment.center,
                    child: user == null
                        ? const Icon(Icons.person_rounded, size: 34, color: AppColors.navy)
                        : Text(initials, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.navy)),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: user == null
                      ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Hello, Guest 👋',
                              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text('Log in to track orders & more',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12)),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 34,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(130, 34),
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                textStyle: const TextStyle(fontFamily: AppColors.font, fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                              onPressed: () => ensureLoggedIn(context),
                              child: const Text('Log In / Sign Up'),
                            ),
                          ),
                        ])
                      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(user.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          if (user.phone != null) _info(Icons.phone_iphone_rounded, user.phone!),
                          if (user.email != null) _info(Icons.mail_outline_rounded, user.email!),
                        ]),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _info(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(children: [
          Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.7)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12)),
          ),
        ]),
      );

  Widget _stat(IconData icon, String value, String label, Color color, VoidCallback onTap) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Column(children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.navy)),
            Text(label, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
          ]),
        ),
      );

  Widget _divider() => Container(width: 1, height: 40, color: const Color(0xFFEFEDE8));

  Widget _group(String title, List<Widget> tiles) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 8),
            child: Text(title.toUpperCase(),
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 1)),
          ),
          Container(
            margin: const EdgeInsets.only(bottom: 18),
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
            child: Column(children: tiles),
          ),
        ],
      );

  Widget _tile(IconData icon, String title, String? subtitle, Color color, VoidCallback onTap, {bool danger = false}) =>
      InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                      color: danger ? AppColors.sale : AppColors.text,
                    )),
                if (subtitle != null) Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: danger ? AppColors.sale.withValues(alpha: 0.5) : const Color(0xFFC4C0B8)),
          ]),
        ),
      );
}
