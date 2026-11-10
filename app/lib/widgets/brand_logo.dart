import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Basit Collection ka logo: rounded square par shopping bag, coral handle aur "B".
///
/// Ye code se draw hota hai (har size par sharp). Yahi design
/// `tool/generate_logo.py` Android app icon ke liye PNG mein banata hai -
/// design badlein to dono jagah badlein.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 72, this.onDark = false});

  final double size;

  /// Dark (navy) background par: safed square aur navy bag.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.26),
        boxShadow: [
          BoxShadow(
            color: onDark ? Colors.black26 : AppColors.shadow,
            blurRadius: size * 0.3,
            offset: Offset(0, size * 0.1),
          ),
        ],
      ),
      child: CustomPaint(painter: _LogoPainter(onDark: onDark)),
    );
  }
}

class _LogoPainter extends CustomPainter {
  _LogoPainter({required this.onDark});
  final bool onDark;

  static const _navyDark = Color(0xFF142842);
  static const _navyLight = Color(0xFF3D5A80);

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 100; // 1 unit
    Offset p(double x, double y) => Offset(x * u, y * u);
    final full = Offset.zero & size;

    // Background
    final bgPaint = Paint();
    if (onDark) {
      bgPaint.color = Colors.white;
    } else {
      bgPaint.shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_navyDark, AppColors.navy, _navyLight],
      ).createShader(full);
    }
    canvas.drawRRect(RRect.fromRectAndRadius(full, Radius.circular(26 * u)), bgPaint);

    final bagColor = onDark ? AppColors.navy : Colors.white;
    final detailColor = onDark ? Colors.white : AppColors.navy;

    // Handle (coral)
    const hw = 4.6;
    final handle = Paint()
      ..color = AppColors.coral
      ..style = PaintingStyle.stroke
      ..strokeWidth = hw * u;
    canvas.drawArc(
      Rect.fromCircle(center: p(50, 36), radius: (16 - hw / 2) * u),
      math.pi,
      math.pi,
      false,
      handle,
    );
    final legs = Paint()..color = AppColors.coral;
    canvas.drawRect(Rect.fromPoints(p(34, 35.5), p(34 + hw, 46)), legs);
    canvas.drawRect(Rect.fromPoints(p(66 - hw, 35.5), p(66, 46)), legs);

    // Bag body: upar se patli, neeche se chaudi, gol kone
    const r = 7.0;
    final body = Path()
      ..addPolygon([
        p(28 + r, 38 + r),
        p(72 - r, 38 + r),
        p(78 - r, 84 - r),
        p(22 + r, 84 - r),
      ], true);
    canvas.drawPath(body, Paint()..color = bagColor);
    canvas.drawPath(
      body,
      Paint()
        ..color = bagColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * r * u
        ..strokeJoin = StrokeJoin.round,
    );

    // Handle lagne ki jagah do daire
    final dot = Paint()..color = detailColor;
    canvas.drawCircle(p(34 + hw / 2, 47.5), 2.4 * u, dot);
    canvas.drawCircle(p(66 - hw / 2, 47.5), 2.4 * u, dot);

    // "B"
    final tp = TextPainter(
      text: TextSpan(
        text: 'B',
        style: TextStyle(color: detailColor, fontSize: 30 * u, fontWeight: FontWeight.w900, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, p(50, 65.5) - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.onDark != onDark;
}

/// Splash / onboarding se agli screen par halka fade transition.
Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
    );
