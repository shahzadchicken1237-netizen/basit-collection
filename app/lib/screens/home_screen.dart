import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../brand.dart';
import '../api.dart';
import '../models.dart';
import '../state/auth_provider.dart';
import '../state/cart_provider.dart';
import '../state/wishlist_provider.dart';
import '../theme.dart';
import '../widgets/brand_logo.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import '../widgets/shimmer.dart';
import 'product_detail_screen.dart';
import 'product_list_screen.dart';
import 'shell.dart';
import 'wishlist_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeData? _data;
  String? _error;

  /// Load 6 second se lamba ho jaye (free server jaag raha ho) to tasalli ka message
  bool _slow = false;
  Timer? _slowTimer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    _slowTimer?.cancel();
    if (_data == null) {
      _slowTimer = Timer(const Duration(seconds: 6), () {
        if (mounted && _data == null && _error == null) setState(() => _slow = true);
      });
    }
    try {
      final d = await Api.instance.home();
      if (mounted) {
        setState(() {
          _data = d;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      _slowTimer?.cancel();
      if (mounted && _slow) setState(() => _slow = false);
    }
  }

  void _openList({String title = 'Products', int? categoryId, bool onSale = false}) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProductListScreen(title: title, categoryId: categoryId, onSale: onSale)),
    );
  }

  void _openSearch() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ProductListScreen(title: 'Search', searchMode: true)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _data == null
          ? SafeArea(
              child: _error != null
                  ? ErrorRetry(
                      message: _error!,
                      onRetry: () {
                        setState(() => _error = null);
                        _load();
                      },
                    )
                  : Stack(children: [
                      const HomeSkeleton(),
                      if (_slow) const _WakingBanner(),
                    ]),
            )
          : RefreshIndicator(
              color: AppColors.coral,
              onRefresh: _load,
              child: _content(_data!),
            ),
    );
  }

  Widget _content(HomeData d) {
    final maxOff = d.sale.fold<int>(0, (m, p) => p.discountPercent > m ? p.discountPercent : m);
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: SafeArea(bottom: false, child: _header())),
        if ((d.store.announcement ?? '').isNotEmpty) SliverToBoxAdapter(child: _announcement(d.store.announcement!)),
        if (d.banners.isNotEmpty) SliverToBoxAdapter(child: _BannerCarousel(banners: d.banners, onTap: _onBanner)),
        if (d.categories.isNotEmpty) SliverToBoxAdapter(child: _categories(d.categories)),
        if (d.sale.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: SectionHeader(
              'Hot Deals',
              leading: const _SectionIcon(icon: Icons.local_fire_department_rounded, color: AppColors.sale),
              tag: maxOff > 0 ? 'Up to $maxOff% OFF' : null,
              onSeeAll: () => _openList(title: 'Hot Deals', onSale: true),
            ),
          ),
          SliverToBoxAdapter(child: HorizontalProducts(products: d.sale)),
        ],
        if (d.featured.isNotEmpty) ...[
          const SliverToBoxAdapter(
            child: SectionHeader(
              'Featured',
              leading: _SectionIcon(icon: Icons.auto_awesome_rounded, color: AppColors.gold),
            ),
          ),
          SliverToBoxAdapter(child: HorizontalProducts(products: d.featured)),
        ],
        if (d.newArrivals.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: SectionHeader(
              'New Arrivals',
              leading: const _SectionIcon(icon: Icons.new_releases_rounded, color: AppColors.navy),
              onSeeAll: () => _openList(title: 'New Arrivals'),
            ),
          ),
          SliverToBoxAdapter(child: ProductGrid(products: d.newArrivals, shrinkWrap: true)),
        ],
        SliverToBoxAdapter(child: SizedBox(height: 12 + MediaQuery.paddingOf(context).bottom)),
      ],
    );
  }

  // ---------------- Header ----------------

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Widget _header() {
    final user = context.watch<AuthProvider>().user;
    final first = (user?.name ?? '').trim().split(' ').first;
    final wishCount = context.watch<WishlistProvider>().count;
    final cartCount = context.watch<CartProvider>().count;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const BrandLogo(size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$_greeting 👋', style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    Text(
                      first.isEmpty ? Brand.name : first,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.navy, height: 1.25),
                    ),
                  ],
                ),
              ),
              _RoundIconButton(
                icon: Icons.favorite_border_rounded,
                badge: wishCount,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WishlistScreen())),
              ),
              const SizedBox(width: 10),
              _RoundIconButton(
                icon: Icons.shopping_bag_outlined,
                badge: cartCount,
                onTap: () => Shell.goTo(context, 2),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: _openSearch,
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 20, offset: Offset(0, 8))],
                    ),
                    child: const Row(children: [
                      Icon(Icons.search_rounded, color: AppColors.navy, size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Search clothes, shoes & more',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: AppColors.muted, fontSize: 13.5),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Material(
                color: Colors.transparent,
                child: Ink(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: AppColors.brandGradient,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(color: AppColors.navy.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 8)),
                    ],
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _openSearch,
                    child: const Icon(Icons.tune_rounded, color: Colors.white, size: 20),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _announcement(String text) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.navyLight, AppColors.navyLight.withValues(alpha: 0.5)]),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          child: const Icon(Icons.campaign_rounded, color: AppColors.navy, size: 16),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w500, fontSize: 12.5)),
        ),
      ]),
    );
  }

  // ---------------- Categories ----------------

  Widget _categories(List<Category> cats) {
    const palettes = [
      [AppColors.coralLight, AppColors.coral],
      [AppColors.navyLight, AppColors.navy],
      [Color(0xFFDDF1E6), AppColors.success],
      [Color(0xFFFFF1D1), Color(0xFFD99A1E)],
      [Color(0xFFEDE3F8), Color(0xFF7E57C2)],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader('Shop by Category', onSeeAll: () => Shell.goTo(context, 1)),
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: cats.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (_, i) {
              final c = cats[i];
              final pal = palettes[i % palettes.length];
              final hasImage = (c.imageUrl ?? '').isNotEmpty;
              return GestureDetector(
                onTap: () => _openList(title: c.name, categoryId: c.id),
                child: SizedBox(
                  width: 66,
                  child: Column(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [pal[1], pal[1].withValues(alpha: 0.35)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: Container(
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          padding: const EdgeInsets.all(3),
                          child: ClipOval(
                            child: hasImage
                                ? NetImage(c.imageUrl, placeholderIcon: categoryIcon(c.icon), iconSize: 26)
                                : ColoredBox(
                                    color: pal[0],
                                    child: Icon(categoryIcon(c.icon), color: pal[1], size: 23),
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: AppColors.text),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  void _onBanner(BannerItem b) {
    if (b.productId != null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailScreen(productId: b.productId!)));
    } else if (b.categoryId != null) {
      _openList(title: b.title, categoryId: b.categoryId);
    } else if (b.promoCode != null) {
      Clipboard.setData(ClipboardData(text: b.promoCode!));
      HapticFeedback.lightImpact();
      showMsg(context, 'Promo code "${b.promoCode}" copied. Apply it at checkout!');
    } else {
      _openList(title: 'Hot Deals', onSale: true);
    }
  }
}

// ---------------- Chhote widgets ----------------

class _SectionIcon extends StatelessWidget {
  const _SectionIcon({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)),
      child: Icon(icon, color: color, size: 16),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({required this.icon, required this.onTap, this.badge = 0});
  final IconData icon;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Badge(
      isLabelVisible: badge > 0,
      label: Text('$badge', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
      backgroundColor: AppColors.coral,
      offset: const Offset(-2, 2),
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(side: BorderSide(color: Color(0xFFEDEAE4))),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 40, height: 40, child: Icon(icon, color: AppColors.navy, size: 19)),
        ),
      ),
    );
  }
}

class _BannerCarousel extends StatefulWidget {
  final List<BannerItem> banners;
  final void Function(BannerItem) onTap;

  const _BannerCarousel({required this.banners, required this.onTap});

  @override
  State<_BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<_BannerCarousel> {
  final _controller = PageController(viewportFraction: 0.9);
  int _page = 0;
  Timer? _timer;

  static const _gradients = [
    LinearGradient(colors: [AppColors.navyDark, AppColors.navy2], begin: Alignment.topLeft, end: Alignment.bottomRight),
    LinearGradient(colors: [AppColors.coral, AppColors.coral2], begin: Alignment.topLeft, end: Alignment.bottomRight),
    LinearGradient(colors: [Color(0xFF2E7D5B), Color(0xFF5BB58A)], begin: Alignment.topLeft, end: Alignment.bottomRight),
  ];
  static const _icons = [Icons.shopping_bag_rounded, Icons.local_shipping_rounded, Icons.card_giftcard_rounded];

  @override
  void initState() {
    super.initState();
    if (widget.banners.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (!_controller.hasClients) return;
        final next = (_page + 1) % widget.banners.length;
        _controller.animateToPage(next, duration: const Duration(milliseconds: 550), curve: Curves.easeOutCubic);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      const SizedBox(height: 16),
      SizedBox(
        height: 158,
        child: PageView.builder(
          controller: _controller,
          itemCount: widget.banners.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) {
            final b = widget.banners[i];
            final hasImage = (b.imageUrl ?? '').isNotEmpty;
            return GestureDetector(
              onTap: () => widget.onTap(b),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 6),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: _gradients[i % _gradients.length],
                  boxShadow: [
                    BoxShadow(
                      color: _gradients[i % _gradients.length].colors.first.withValues(alpha: 0.3),
                      blurRadius: 18,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Stack(fit: StackFit.expand, children: [
                  if (hasImage) NetImage(b.imageUrl),
                  if (hasImage)
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [Color(0xE6142842), Color(0x00142842)], stops: [0.1, 0.9]),
                      ),
                    ),
                  if (!hasImage) ...[
                    Positioned(
                      right: -40,
                      top: -40,
                      child: Container(
                        width: 170,
                        height: 170,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.08)),
                      ),
                    ),
                    Positioned(
                      right: 18,
                      bottom: 14,
                      child: Icon(_icons[i % _icons.length], size: 80, color: Colors.white.withValues(alpha: 0.18)),
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (b.promoCode != null)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text('CODE: ${b.promoCode}',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 10.5, letterSpacing: 0.8)),
                          ),
                        SizedBox(
                          width: 220,
                          child: Text(
                            b.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700, height: 1.15),
                          ),
                        ),
                        if (b.subtitle != null) ...[
                          const SizedBox(height: 4),
                          SizedBox(
                            width: 210,
                            child: Text(
                              b.subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.fromLTRB(12, 5, 8, 5),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text(
                              b.promoCode != null ? 'Copy Code' : 'Shop Now',
                              style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w600, fontSize: 11),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_forward_rounded, color: AppColors.navy, size: 13),
                          ]),
                        ),
                      ],
                    ),
                  ),
                ]),
              ),
            );
          },
        ),
      ),
      if (widget.banners.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              widget.banners.length,
              (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == _page ? AppColors.coral : const Color(0xFFDCD8D0),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// "Store tayyar ho raha hai" — jab server jaagne mein waqt le.
class _WakingBanner extends StatelessWidget {
  const _WakingBanner();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 20,
      right: 20,
      bottom: 24,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.navy,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: AppColors.navy.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 8))],
        ),
        child: const Row(children: [
          SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.coral)),
          SizedBox(width: 14),
          Expanded(
            child: Text(
              'Getting the store ready… this can take a few seconds.',
              style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
        ]),
      ),
    );
  }
}
