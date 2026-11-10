import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../models.dart';
import '../state/cart_provider.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import 'checkout_screen.dart';
import 'login_screen.dart';
import 'product_detail_screen.dart';
import 'shell.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  /// Delivery fee aur free-delivery ki had (server se). Na mile to bar nahi dikhta.
  StoreInfo? _store;

  @override
  void initState() {
    super.initState();
    Api.instance.store().then((s) {
      if (mounted) setState(() => _store = s);
    }).catchError((_) {});
  }

  Future<void> _confirmClear(CartProvider cart) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.delete_sweep_rounded, color: AppColors.sale, size: 32),
        title: const Text('Clear cart?', style: TextStyle(fontSize: 18)),
        content: const Text('All items will be removed from your cart.', textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel', style: TextStyle(color: AppColors.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Clear all', style: TextStyle(color: AppColors.sale)),
          ),
        ],
      ),
    );
    if (ok == true) cart.clear();
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('My Cart'),
            if (!cart.isEmpty)
              Text(
                '${cart.count} ${cart.count == 1 ? 'item' : 'items'}',
                style: const TextStyle(fontSize: 12, color: AppColors.muted, fontWeight: FontWeight.w500),
              ),
          ],
        ),
        actions: [
          if (!cart.isEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Material(
                color: AppColors.sale.withValues(alpha: 0.08),
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: 'Clear all',
                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.sale, size: 20),
                  onPressed: () => _confirmClear(cart),
                ),
              ),
            ),
        ],
      ),
      body: cart.isEmpty
          ? EmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'Your cart is empty',
              subtitle: 'Looks like you haven\'t added anything yet',
              action: SizedBox(
                width: 200,
                child: ElevatedButton(onPressed: () => Shell.goTo(context, 0), child: const Text('Start shopping')),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              children: [
                if (_store?.freeDeliveryAbove != null) _FreeDeliveryBar(subtotal: cart.subtotal, target: _store!.freeDeliveryAbove!),
                for (final item in cart.items)
                  Padding(padding: const EdgeInsets.only(bottom: 12), child: _CartTile(item: item)),
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.swipe_left_rounded, size: 14, color: AppColors.muted),
                      SizedBox(width: 6),
                      Text('Swipe left to remove an item', style: TextStyle(fontSize: 11, color: AppColors.muted)),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: cart.isEmpty ? null : _summary(cart),
    );
  }

  Widget _summary(CartProvider cart) {
    final s = _store;
    double? delivery;
    if (s != null) {
      delivery = (s.freeDeliveryAbove != null && cart.subtotal >= s.freeDeliveryAbove!) ? 0 : s.deliveryFee;
    }
    final total = cart.subtotal + (delivery ?? 0);

    Widget line(String a, String b, {Color? color}) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            Text(a, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            const Spacer(),
            Text(b, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: color ?? AppColors.text)),
          ]),
        );

    return Container(
      // Neeche tairte menu ke upar rahe
      padding: EdgeInsets.fromLTRB(20, 18, 20, 14 + MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [BoxShadow(color: Color(0x12000000), blurRadius: 24, offset: Offset(0, -6))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        line('Subtotal', rs(cart.subtotal)),
        line(
          'Delivery',
          delivery == null ? 'At checkout' : (delivery == 0 ? 'FREE' : rs(delivery)),
          color: delivery == 0 ? AppColors.success : null,
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: _DashedLine(),
        ),
        Row(children: [
          const Text('Total', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.navy)),
          const SizedBox(width: 6),
          const Text('(promo at checkout)', style: TextStyle(fontSize: 11, color: AppColors.muted)),
          const Spacer(),
          Text(rs(total), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.navy)),
        ]),
        const SizedBox(height: 14),
        GradientButton(
          label: 'Checkout',
          icon: Icons.arrow_forward_rounded,
          onPressed: () async {
            HapticFeedback.lightImpact();
            if (await ensureLoggedIn(context) && mounted) {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckoutScreen()));
            }
          },
        ),
      ]),
    );
  }
}

/// "Rs 1,200 aur daalein, delivery free" wali progress bar.
class _FreeDeliveryBar extends StatelessWidget {
  const _FreeDeliveryBar({required this.subtotal, required this.target});
  final double subtotal;
  final double target;

  @override
  Widget build(BuildContext context) {
    final done = subtotal >= target;
    final progress = (subtotal / target).clamp(0.0, 1.0);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: done ? const Color(0xFFE5F3EC) : Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(
              done ? Icons.celebration_rounded : Icons.local_shipping_rounded,
              size: 18,
              color: done ? AppColors.success : AppColors.navy,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                done
                    ? const TextSpan(text: 'Yay! You get FREE delivery 🎉')
                    : TextSpan(children: [
                        const TextSpan(text: 'Add '),
                        TextSpan(
                          text: rs(target - subtotal),
                          style: const TextStyle(color: AppColors.coral, fontWeight: FontWeight.w700),
                        ),
                        const TextSpan(text: ' more for FREE delivery'),
                      ]),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: done ? AppColors.success : AppColors.text,
                ),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                backgroundColor: const Color(0xFFEDEFF3),
                valueColor: AlwaysStoppedAnimation(done ? AppColors.success : AppColors.coral),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CartTile extends StatelessWidget {
  final CartItem item;

  const _CartTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartProvider>();
    final p = item.product;
    return Dismissible(
      key: ValueKey(item.key),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [AppColors.sale.withValues(alpha: 0.6), AppColors.sale]),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.delete_outline_rounded, color: Colors.white),
          Text('Remove', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
        ]),
      ),
      onDismissed: (_) {
        HapticFeedback.mediumImpact();
        cart.remove(item);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text('${p.name} removed'),
            action: SnackBarAction(
              label: 'UNDO',
              textColor: AppColors.coral,
              onPressed: () => cart.add(p, quantity: item.quantity, size: item.size, color: item.color),
            ),
          ));
      },
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ProductDetailScreen(productId: p.id, initial: p)),
        ),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 78,
                height: 86,
                child: Stack(fit: StackFit.expand, children: [
                  const ColoredBox(color: Color(0xFFF1F3F7)),
                  NetImage(p.image, iconSize: 26),
                ]),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.text, height: 1.3),
                  ),
                  if (item.size != null || item.color != null) ...[
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      if (item.size != null) _VariantChip(text: 'Size ${item.size}'),
                      if (item.color != null) _VariantChip(text: item.color!, dot: swatchColor(item.color!)),
                    ]),
                  ],
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                          rs(item.lineTotal),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                            color: p.onSale ? AppColors.coral : AppColors.navy,
                          ),
                        ),
                        if (item.quantity > 1)
                          Text('${rs(p.finalPrice)} each', style: const TextStyle(fontSize: 10.5, color: AppColors.muted)),
                      ]),
                    ),
                    _qtyPill(context, cart),
                  ]),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _qtyPill(BuildContext context, CartProvider cart) {
    Widget btn(IconData icon, VoidCallback onTap, {Color color = AppColors.navy}) => InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: SizedBox(width: 30, height: 30, child: Icon(icon, size: 16, color: color)),
        );
    return Container(
      decoration: BoxDecoration(color: const Color(0xFFF1F3F7), borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        btn(
          item.quantity == 1 ? Icons.delete_outline_rounded : Icons.remove_rounded,
          () => cart.setQuantity(item, item.quantity - 1),
          color: item.quantity == 1 ? AppColors.sale : AppColors.navy,
        ),
        SizedBox(
          width: 22,
          child: Text(
            '${item.quantity}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy),
          ),
        ),
        btn(Icons.add_rounded, () {
          if (!cart.setQuantity(item, item.quantity + 1)) {
            showMsg(context, 'Not enough stock available', error: true);
          }
        }),
      ]),
    );
  }
}

class _VariantChip extends StatelessWidget {
  const _VariantChip({required this.text, this.dot});
  final String text;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: const Color(0xFFF1F3F7), borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (dot != null) ...[
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle, border: Border.all(color: AppColors.border)),
          ),
          const SizedBox(width: 5),
        ],
        Text(text, style: const TextStyle(fontSize: 10.5, color: AppColors.muted, fontWeight: FontWeight.w500)),
      ]),
    );
  }
}

class _DashedLine extends StatelessWidget {
  const _DashedLine();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, c) {
      final n = (c.maxWidth / 8).floor();
      return Row(
        children: List.generate(
          n,
          (_) => Expanded(
            child: Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              color: const Color(0xFFE3E0DA),
            ),
          ),
        ),
      );
    });
  }
}
