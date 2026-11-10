import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../models.dart';
import '../state/cart_provider.dart';
import '../state/wishlist_provider.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import '../widgets/product_card.dart';
import 'shell.dart';

class ProductDetailScreen extends StatefulWidget {
  final int productId;
  final Product? initial;

  const ProductDetailScreen({super.key, required this.productId, this.initial});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  Product? _p;
  List<Product> _related = [];
  String? _error;
  String? _size;
  String? _color;
  int _qty = 1;
  int _imageIndex = 0;
  bool _descOpen = false;

  @override
  void initState() {
    super.initState();
    _p = widget.initial;
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await Api.instance.product(widget.productId);
      if (!mounted) return;
      setState(() {
        _p = p;
        _error = null;
        if (p.colors.length == 1) _color = p.colors.first;
        if (p.sizes.length == 1) _size = p.sizes.first;
      });
      final r = await Api.instance.related(widget.productId);
      if (mounted) setState(() => _related = r);
    } catch (e) {
      if (mounted && _p == null) setState(() => _error = e.toString());
    }
  }

  void _addToCart() {
    final p = _p!;
    if (p.sizes.isNotEmpty && _size == null) {
      HapticFeedback.heavyImpact();
      showMsg(context, 'Please select a size', error: true);
      return;
    }
    if (p.colors.isNotEmpty && _color == null) {
      HapticFeedback.heavyImpact();
      showMsg(context, 'Please select a color', error: true);
      return;
    }
    final ok = context.read<CartProvider>().add(p, quantity: _qty, size: _size, color: _color);
    if (!ok) {
      showMsg(context, 'Not enough stock (only ${p.stock} left)', error: true);
      return;
    }
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Row(children: [
          Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
          SizedBox(width: 10),
          Text('Added to cart'),
        ]),
        action: SnackBarAction(
          label: 'VIEW CART',
          textColor: AppColors.coral,
          onPressed: () => Shell.goTo(context, 2),
        ),
      ));
  }

  @override
  Widget build(BuildContext context) {
    if (_p == null) {
      return Scaffold(
        appBar: AppBar(),
        body: _error != null
            ? ErrorRetry(message: _error!, onRetry: _load)
            : const Center(child: CircularProgressIndicator(color: AppColors.coral)),
      );
    }
    final p = _p!;
    final w = MediaQuery.sizeOf(context).width;
    return AnnotatedRegion(
      value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark),
      child: Scaffold(
        body: Stack(
          children: [
            CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _gallery(p, w)),
                SliverToBoxAdapter(
                  child: Transform.translate(
                    offset: const Offset(0, -26),
                    child: _details(p),
                  ),
                ),
                if (_related.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Transform.translate(
                      offset: const Offset(0, -20),
                      child: const SectionHeader('You may also like'),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Transform.translate(
                      offset: const Offset(0, -20),
                      child: HorizontalProducts(products: _related),
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 8)),
              ],
            ),
            // Upar ke tairte buttons
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                  child: Row(
                    children: [
                      _GlassIcon(icon: Icons.arrow_back_ios_new_rounded, onTap: () => Navigator.pop(context), size: 16),
                      const Spacer(),
                      Consumer<WishlistProvider>(
                        builder: (_, wl, __) {
                          final wished = wl.contains(p.id);
                          return _GlassIcon(
                            icon: wished ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                            color: wished ? AppColors.sale : AppColors.navy,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              final added = wl.toggle(p);
                              showMsg(context, added ? 'Saved to wishlist ♥' : 'Removed from wishlist');
                            },
                          );
                        },
                      ),
                      const SizedBox(width: 10),
                      Consumer<CartProvider>(
                        builder: (_, cart, __) => Badge(
                          isLabelVisible: cart.count > 0,
                          label: Text('${cart.count}', style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700)),
                          backgroundColor: AppColors.coral,
                          offset: const Offset(-2, 2),
                          child: _GlassIcon(icon: Icons.shopping_bag_outlined, onTap: () => Shell.goTo(context, 2)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _bottomBar(p),
      ),
    );
  }

  // ---------------- Tasveerein ----------------

  Widget _gallery(Product p, double w) {
    final h = w * 1.02;
    return SizedBox(
      height: h,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xFFF1F3F7)),
          if (p.images.isEmpty)
            const NetImage(null, iconSize: 80, placeholderIcon: Icons.shopping_bag_outlined)
          else
            PageView.builder(
              itemCount: p.images.length,
              onPageChanged: (i) => setState(() => _imageIndex = i),
              itemBuilder: (_, i) => NetImage(p.images[i]),
            ),
          if (p.images.length > 1)
            Positioned(
              bottom: 40,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      p.images.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 2.5),
                        width: i == _imageIndex ? 16 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == _imageIndex ? Colors.white : Colors.white54,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------- Tafseel wali safed sheet ----------------

  Widget _details(Product p) {
    final desc = p.description ?? '';
    final longDesc = desc.length > 140;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.ivory,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if ((p.brand ?? '').isNotEmpty) _Pill(text: p.brand!.toUpperCase(), color: AppColors.navy),
              if ((p.brand ?? '').isNotEmpty) const SizedBox(width: 8),
              _stockPill(p),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            p.name,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.navy, height: 1.25),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                rs(p.finalPrice),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: p.onSale ? AppColors.coral : AppColors.navy,
                  height: 1.1,
                ),
              ),
              if (p.onSale) ...[
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    rs(p.price),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.muted,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(gradient: AppColors.offerGradient, borderRadius: BorderRadius.circular(20)),
                  child: Text(
                    '-${p.discountPercent}%',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11),
                  ),
                ),
              ],
            ],
          ),
          if (p.onSale)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'You save ${rs(p.price - p.finalPrice)}',
                style: const TextStyle(color: AppColors.success, fontWeight: FontWeight.w600, fontSize: 12.5),
              ),
            ),

          // Color
          if (p.colors.isNotEmpty) ...[
            _label('Color', _color),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: p.colors.map((c) => _ColorSwatch(
                    name: c,
                    selected: _color == c,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _color = c);
                    },
                  )).toList(),
            ),
          ],

          // Size
          if (p.sizes.isNotEmpty) ...[
            _label('Size', _size),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: p.sizes.map((s) => _SizeChip(
                    label: s,
                    selected: _size == s,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _size = s);
                    },
                  )).toList(),
            ),
          ],

          // Description
          if (desc.isNotEmpty) ...[
            _label('Description', null),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              alignment: Alignment.topCenter,
              child: Text(
                desc,
                maxLines: _descOpen || !longDesc ? null : 3,
                overflow: _descOpen || !longDesc ? null : TextOverflow.ellipsis,
                style: const TextStyle(height: 1.6, color: AppColors.muted, fontSize: 13.5),
              ),
            ),
            if (longDesc)
              GestureDetector(
                onTap: () => setState(() => _descOpen = !_descOpen),
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _descOpen ? 'Show less' : 'Read more',
                    style: const TextStyle(color: AppColors.coral, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ),
          ],

          const SizedBox(height: 20),
          const Row(children: [
            _Perk(icon: Icons.local_shipping_rounded, title: 'Delivery', text: 'Nationwide', color: AppColors.navy),
            SizedBox(width: 10),
            _Perk(icon: Icons.payments_rounded, title: 'COD', text: 'Available', color: AppColors.success),
            SizedBox(width: 10),
            _Perk(icon: Icons.verified_user_rounded, title: 'Payment', text: '100% Secure', color: AppColors.coral),
          ]),
        ],
      ),
    );
  }

  Widget _stockPill(Product p) {
    if (!p.inStock) return const _Pill(text: 'Out of stock', color: AppColors.sale, icon: Icons.cancel_rounded);
    if (p.stock <= 5) {
      return _Pill(text: 'Only ${p.stock} left', color: const Color(0xFFD99A1E), icon: Icons.local_fire_department_rounded);
    }
    return const _Pill(text: 'In stock', color: AppColors.success, icon: Icons.check_circle_rounded);
  }

  Widget _label(String t, String? value) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 12),
        child: Row(
          children: [
            Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.navy)),
            if (value != null) ...[
              const Text('  ·  ', style: TextStyle(color: AppColors.muted)),
              Text(value, style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w500, fontSize: 13.5)),
            ],
          ],
        ),
      );

  // ---------------- Neeche ka bar ----------------

  Widget _bottomBar(Product p) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 24, offset: Offset(0, -6))],
      ),
      child: p.inStock
          ? Row(children: [
              _QtyStepper(
                value: _qty,
                onMinus: _qty > 1 ? () => setState(() => _qty--) : null,
                onPlus: _qty < p.stock ? () => setState(() => _qty++) : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GradientButton(
                  label: 'Add to Cart',
                  icon: Icons.shopping_bag_outlined,
                  onPressed: _addToCart,
                ),
              ),
            ])
          : Container(
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFFF1F3F7), borderRadius: BorderRadius.circular(16)),
              child: const Text('Out of stock', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
            ),
    );
  }
}

// ---------------- Chhote widgets ----------------

class _GlassIcon extends StatelessWidget {
  const _GlassIcon({required this.icon, required this.onTap, this.color = AppColors.navy, this.size = 19});
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.9),
      shape: const CircleBorder(),
      elevation: 0,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 40, height: 40, child: Icon(icon, color: color, size: size)),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
        Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 11, letterSpacing: 0.3)),
      ]),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({required this.name, required this.selected, required this.onTap});
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = swatchColor(name);
    final light = c != null && c.computeLuminance() > 0.7;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: selected ? AppColors.coral : Colors.transparent, width: 2),
            ),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c ?? Colors.white,
                border: Border.all(color: light || c == null ? AppColors.border : Colors.transparent),
              ),
              child: c == null
                  ? Center(
                      child: Text(
                        name.characters.first.toUpperCase(),
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy, fontSize: 13),
                      ),
                    )
                  : (selected
                      ? Icon(Icons.check_rounded, size: 16, color: light ? AppColors.navy : Colors.white)
                      : null),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            name,
            style: TextStyle(
              fontSize: 10.5,
              color: selected ? AppColors.navy : AppColors.muted,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class _SizeChip extends StatelessWidget {
  const _SizeChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        constraints: const BoxConstraints(minWidth: 46),
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: selected ? AppColors.brandGradient : null,
          color: selected ? null : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? Colors.transparent : const Color(0xFFE6E3DD)),
          boxShadow: selected
              ? [BoxShadow(color: AppColors.navy.withValues(alpha: 0.25), blurRadius: 10, offset: const Offset(0, 4))]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: selected ? Colors.white : AppColors.text,
          ),
        ),
      ),
    );
  }
}

class _Perk extends StatelessWidget {
  const _Perk({required this.icon, required this.title, required this.text, required this.color});
  final IconData icon;
  final String title;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 6),
          Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.navy)),
          Text(text, style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
        ]),
      ),
    );
  }
}

/// − 1 + wali pill.
class _QtyStepper extends StatelessWidget {
  const _QtyStepper({required this.value, required this.onMinus, required this.onPlus});
  final int value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, VoidCallback? onTap) => InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap();
                },
          child: SizedBox(
            width: 36,
            height: 42,
            child: Icon(icon, size: 18, color: onTap == null ? AppColors.border : AppColors.navy),
          ),
        );
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(color: const Color(0xFFF1F3F7), borderRadius: BorderRadius.circular(16)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        btn(Icons.remove_rounded, onMinus),
        SizedBox(
          width: 26,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.navy),
          ),
        ),
        btn(Icons.add_rounded, onPlus),
      ]),
    );
  }
}
