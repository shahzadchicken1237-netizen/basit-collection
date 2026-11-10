import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import 'shell.dart';

class OrderSuccessScreen extends StatefulWidget {
  final Order order;

  /// null = COD, true = online payment ho gayi, false = payment nahi hui
  final bool? paid;

  const OrderSuccessScreen({super.key, required this.order, this.paid});

  @override
  State<OrderSuccessScreen> createState() => _OrderSuccessScreenState();
}

class _OrderSuccessScreenState extends State<OrderSuccessScreen> with TickerProviderStateMixin {
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  late final AnimationController _confetti =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();

  bool get _failed => widget.paid == false;

  @override
  void initState() {
    super.initState();
    if (!_failed) {
      HapticFeedback.heavyImpact();
      _confetti.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _confetti.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final color = _failed ? AppColors.coral : AppColors.success;
    final scale = CurvedAnimation(parent: _intro, curve: const Interval(0, 0.7, curve: Curves.elasticOut));
    final fade = CurvedAnimation(parent: _intro, curve: const Interval(0.35, 1, curve: Curves.easeOut));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Shell.goTo(context, 0);
      },
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                child: Column(
                  children: [
                    const Spacer(flex: 2),
                    // Animated ✓ + lehrein
                    SizedBox(
                      width: 170,
                      height: 170,
                      child: Stack(alignment: Alignment.center, children: [
                        AnimatedBuilder(
                          animation: _pulse,
                          builder: (_, __) => Stack(alignment: Alignment.center, children: [
                            _ring(color, _pulse.value),
                            _ring(color, (_pulse.value + 0.5) % 1),
                          ]),
                        ),
                        ScaleTransition(
                          scale: scale,
                          child: Container(
                            width: 104,
                            height: 104,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: _failed
                                    ? [AppColors.coral, const Color(0xFFF2A65A)]
                                    : [AppColors.success, const Color(0xFF5BB58A)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 30, offset: const Offset(0, 14))],
                            ),
                            child: Icon(
                              _failed ? Icons.priority_high_rounded : Icons.check_rounded,
                              size: 56,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 18),
                    FadeTransition(
                      opacity: fade,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0, 0.2), end: Offset.zero).animate(fade),
                        child: Column(children: [
                          Text(
                            _failed ? 'Order saved' : 'Order placed! 🎉',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.navy),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _failed
                                ? 'Payment was not completed. Go to "Orders" to try paying again.'
                                : widget.paid == true
                                    ? 'Payment received. We will ship your order soon.'
                                    : 'We will contact you shortly to confirm. Pay in cash on delivery.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.muted, height: 1.5, fontSize: 13.5),
                          ),
                          const SizedBox(height: 24),
                          // Receipt card
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 24, offset: Offset(0, 10))],
                            ),
                            child: Column(children: [
                              Row(children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppColors.navyLight,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.receipt_long_rounded, color: AppColors.navy, size: 20),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    const Text('Order number', style: TextStyle(fontSize: 11, color: AppColors.muted)),
                                    Text('#${o.orderNumber}',
                                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy, fontSize: 15)),
                                  ]),
                                ),
                                IconButton(
                                  tooltip: 'Copy',
                                  icon: const Icon(Icons.copy_rounded, size: 18, color: AppColors.muted),
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: o.orderNumber));
                                    HapticFeedback.selectionClick();
                                    showMsg(context, 'Order number copied');
                                  },
                                ),
                              ]),
                              const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1)),
                              _row(Icons.shopping_bag_outlined, 'Items', '${o.items.fold<int>(0, (s, e) => s + e.quantity)}'),
                              _row(Icons.account_balance_wallet_outlined, 'Payment', paymentLabel(o.paymentMethod)),
                              _row(Icons.payments_outlined, 'Total', rs(o.total), bold: true),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                    const Spacer(flex: 3),
                    FadeTransition(
                      opacity: fade,
                      child: Column(children: [
                        GradientButton(
                          label: _failed ? 'Go to My Orders' : 'Track My Order',
                          icon: Icons.local_shipping_outlined,
                          onPressed: () => Shell.goTo(context, 3),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: () => Shell.goTo(context, 0),
                          child: const Text('Continue Shopping', style: TextStyle(color: AppColors.navy)),
                        ),
                      ]),
                    ),
                  ],
                ),
              ),
            ),
            if (!_failed)
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: _confetti,
                  builder: (_, __) => CustomPaint(painter: _ConfettiPainter(_confetti.value)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _ring(Color color, double t) {
    final d = 104 + 66 * t;
    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.12 * (1 - t)),
      ),
    );
  }

  Widget _row(IconData icon, String l, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Icon(icon, size: 16, color: AppColors.muted),
          const SizedBox(width: 8),
          Text(l, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          const Spacer(),
          Text(
            v,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              fontSize: bold ? 16 : 13,
              color: bold ? AppColors.navy : AppColors.text,
            ),
          ),
        ]),
      );
}

/// Upar se girte rangeen kaghaz ke tukre.
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);
  final double t;

  static final _rand = math.Random(7);
  static final _pieces = List.generate(70, (_) {
    return (
      x: _rand.nextDouble(),
      delay: _rand.nextDouble() * 0.35,
      speed: 0.7 + _rand.nextDouble() * 0.6,
      drift: (_rand.nextDouble() - 0.5) * 0.25,
      spin: (_rand.nextDouble() - 0.5) * 14,
      w: 6 + _rand.nextDouble() * 6,
      h: 8 + _rand.nextDouble() * 8,
      color: const [
        AppColors.coral,
        AppColors.gold,
        AppColors.navy,
        AppColors.success,
        Color(0xFF7E57C2),
        Color(0xFF5B8BD0),
      ][_rand.nextInt(6)],
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final paint = Paint();
    for (final p in _pieces) {
      final local = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final y = -40 + local * p.speed * (size.height + 80);
      final x = (p.x + math.sin(local * math.pi * 3) * p.drift) * size.width;
      final opacity = local > 0.8 ? (1 - local) / 0.2 : 1.0;
      paint.color = p.color.withValues(alpha: opacity.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(local * p.spin);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: p.w, height: p.h), const Radius.circular(2)),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
