import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../screens/product_detail_screen.dart';
import '../state/cart_provider.dart';
import '../state/wishlist_provider.dart';
import '../theme.dart';
import 'common.dart';

class ProductCard extends StatelessWidget {
  final Product product;
  final double? width;

  const ProductCard({super.key, required this.product, this.width});

  void _open(BuildContext context) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProductDetailScreen(productId: product.id, initial: product)),
      );

  /// "+" button: size/color wale product ki detail kholta hai, warna seedha cart mein.
  void _quickAdd(BuildContext context) {
    final p = product;
    if (p.sizes.isNotEmpty || p.colors.isNotEmpty) {
      _open(context);
      return;
    }
    HapticFeedback.lightImpact();
    final ok = context.read<CartProvider>().add(p);
    showMsg(context, ok ? 'Added to cart ✓' : 'Not enough stock available', error: !ok);
  }

  @override
  Widget build(BuildContext context) {
    final p = product;
    final wished = context.select<WishlistProvider, bool>((w) => w.contains(p.id));
    return SizedBox(
      width: width,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        shadowColor: AppColors.shadow,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(context),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFF0EEEA)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ---------- Tasveer ----------
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ColoredBox(color: Color(0xFFF4F5F8)),
                          NetImage(p.image),
                          if (p.onSale && p.discountPercent > 0)
                            Positioned(
                              top: 8,
                              left: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  gradient: AppColors.offerGradient,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '-${p.discountPercent}%',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11),
                                ),
                              ),
                            ),
                          Positioned(
                            top: 6,
                            right: 6,
                            child: _HeartButton(
                              active: wished,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                context.read<WishlistProvider>().toggle(p);
                              },
                            ),
                          ),
                          if (!p.inStock)
                            Container(
                              color: const Color(0xB3FFFFFF),
                              alignment: Alignment.center,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.navy,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  'Out of stock',
                                  style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 11.5),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                // ---------- Naam + qeemat ----------
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 2, 7, 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if ((p.brand ?? '').isNotEmpty)
                        Text(
                          p.brand!.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            letterSpacing: 0.8,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted,
                          ),
                        ),
                      Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12.5, color: AppColors.text),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(child: _Price(p: p)),
                          if (p.inStock) _AddButton(onTap: () => _quickAdd(context)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Price extends StatelessWidget {
  const _Price({required this.p});
  final Product p;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          rs(p.finalPrice),
          maxLines: 1,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: p.onSale ? AppColors.coral : AppColors.navy,
            height: 1.2,
          ),
        ),
        if (p.onSale)
          Text(
            rs(p.price),
            maxLines: 1,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.muted,
              decoration: TextDecoration.lineThrough,
              height: 1.2,
            ),
          ),
      ],
    );
  }
}

class _HeartButton extends StatelessWidget {
  const _HeartButton({required this.active, required this.onTap});
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Icon(
              active ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              key: ValueKey(active),
              size: 16,
              color: active ? AppColors.sale : AppColors.navy,
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.navy,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: const SizedBox(
          width: 30,
          height: 30,
          child: Icon(Icons.add_rounded, color: Colors.white, size: 18),
        ),
      ),
    );
  }
}

class ProductGrid extends StatelessWidget {
  final List<Product> products;
  final ScrollController? controller;
  final bool shrinkWrap;

  const ProductGrid({super.key, required this.products, this.controller, this.shrinkWrap = false});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      controller: controller,
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.64,
      ),
      itemCount: products.length,
      itemBuilder: (_, i) => ProductCard(product: products[i]),
    );
  }
}

class HorizontalProducts extends StatelessWidget {
  final List<Product> products;

  const HorizontalProducts({super.key, required this.products});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 236,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: products.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) => ProductCard(product: products[i], width: 146),
      ),
    );
  }
}
