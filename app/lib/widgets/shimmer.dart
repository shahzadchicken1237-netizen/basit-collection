import 'package:flutter/material.dart';

/// Loading ke dauran chamakti hui "skeleton" (spinner ki jagah).
/// Andar ke [SkeletonBox] par roshni ki lehar guzarti hai.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});
  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (rect) => LinearGradient(
          colors: const [Color(0xFFE8EBF0), Color(0xFFF7F8FA), Color(0xFFE8EBF0)],
          stops: const [0.35, 0.5, 0.65],
          transform: _Slide(_c.value * 2 - 1),
        ).createShader(rect),
        child: child,
      ),
    );
  }
}

class _Slide extends GradientTransform {
  const _Slide(this.p);
  final double p;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * p, 0, 0);
}

/// Skeleton ka ek khaali dabba.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height, this.radius = 14, this.circle = false});
  final double? width;
  final double? height;
  final double radius;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE8EBF0),
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(radius),
      ),
    );
  }
}

/// Product card ki shakal ka skeleton.
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: SkeletonBox(radius: 16)),
          Padding(
            padding: EdgeInsets.fromLTRB(4, 10, 4, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 110, height: 12, radius: 6),
                SizedBox(height: 8),
                SkeletonBox(width: 70, height: 12, radius: 6),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Products ki grid ka skeleton (Search / Category list ke liye).
class ProductGridSkeleton extends StatelessWidget {
  const ProductGridSkeleton({super.key, this.count = 6});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childAspectRatio: 0.6,
        ),
        itemCount: count,
        itemBuilder: (_, __) => const ProductCardSkeleton(),
      ),
    );
  }
}

/// Home screen ka poora skeleton.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        children: [
          const Row(children: [
            SkeletonBox(width: 40, height: 40, radius: 12),
            SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SkeletonBox(width: 90, height: 10, radius: 5),
              SizedBox(height: 8),
              SkeletonBox(width: 150, height: 16, radius: 6),
            ]),
            Spacer(),
            SkeletonBox(width: 40, height: 40, circle: true),
            SizedBox(width: 8),
            SkeletonBox(width: 40, height: 40, circle: true),
          ]),
          const SizedBox(height: 20),
          const SkeletonBox(height: 46, radius: 16),
          const SizedBox(height: 20),
          const SkeletonBox(height: 158, radius: 22),
          const SizedBox(height: 26),
          const SkeletonBox(width: 160, height: 16, radius: 6),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
              4,
              (_) => const Column(children: [
                SkeletonBox(width: 58, height: 58, circle: true),
                SizedBox(height: 8),
                SkeletonBox(width: 50, height: 10, radius: 5),
              ]),
            ),
          ),
          const SizedBox(height: 26),
          const SkeletonBox(width: 140, height: 16, radius: 6),
          const SizedBox(height: 16),
          const Row(children: [
            Expanded(child: SizedBox(height: 250, child: ProductCardSkeleton())),
            SizedBox(width: 14),
            Expanded(child: SizedBox(height: 250, child: ProductCardSkeleton())),
          ]),
        ],
      ),
    );
  }
}
