import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../brand.dart';
import '../theme.dart';
import '../widgets/brand_logo.dart';
import 'login_screen.dart';

class _Chip {
  const _Chip(this.icon, this.label);
  final IconData icon;
  final String label;
}

class _OnboardPage {
  const _OnboardPage({
    required this.icon,
    required this.title,
    required this.highlight,
    required this.text,
    required this.color,
    required this.colorEnd,
    required this.bg,
    required this.chips,
  });

  final IconData icon;

  /// Title ka pehla hissa (navy) aur [highlight] wala hissa rangeen.
  final String title;
  final String highlight;
  final String text;
  final Color color;
  final Color colorEnd;
  final Color bg;
  final List<_Chip> chips;
}

const _pages = [
  _OnboardPage(
    icon: Icons.checkroom_rounded,
    title: 'Everything in ',
    highlight: 'one place',
    text: 'Clothing, shoes and everyday essentials — all at ${Brand.name}, at the best prices.',
    color: AppColors.navy,
    colorEnd: AppColors.navy2,
    bg: AppColors.navyLight,
    chips: [_Chip(Icons.auto_awesome_rounded, 'New Arrivals'), _Chip(Icons.local_offer_rounded, 'Up to 50% OFF')],
  ),
  _OnboardPage(
    icon: Icons.local_shipping_rounded,
    title: 'Delivered to ',
    highlight: 'your door',
    text: 'Add what you love to your cart, place your order and get it delivered straight to your doorstep.',
    color: AppColors.coral,
    colorEnd: AppColors.coral2,
    bg: AppColors.coralLight,
    chips: [_Chip(Icons.bolt_rounded, 'Fast Delivery'), _Chip(Icons.location_on_rounded, 'Track Orders')],
  ),
  _OnboardPage(
    icon: Icons.verified_user_rounded,
    title: 'Easy & secure ',
    highlight: 'payments',
    text: 'Cash on Delivery, PayFast or Debit/Credit card — pay the way you prefer.',
    color: AppColors.success,
    colorEnd: Color(0xFF5BB58A),
    bg: Color(0xFFE5F3EC),
    chips: [_Chip(Icons.lock_rounded, '100% Secure'), _Chip(Icons.payments_rounded, 'Cash on Delivery')],
  ),
];

/// 3 pages ka intro. Sirf pehli dafa dikhaya jata hai.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  /// SharedPreferences key: onboarding dekh liya gaya hai ya nahi.
  static const doneKey = 'onboarding_done';

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with SingleTickerProviderStateMixin {
  final _controller = PageController();
  int _index = 0;

  /// Floating badges ki halki upar-neeche harkat.
  late final AnimationController _float =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3000))..repeat();

  bool get _isLast => _index == _pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    _float.dispose();
    super.dispose();
  }

  Future<void> _finish({bool register = false}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(OnboardingScreen.doneKey, true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(fadeRoute(LoginScreen(entry: true, startWithRegister: register)));
  }

  void _nextPage() {
    HapticFeedback.lightImpact();
    if (_isLast) {
      _finish();
    } else {
      _controller.nextPage(duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = _pages[_index];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOut,
        color: page.bg,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            children: [
              // ---------- Upar: illustration ----------
              Expanded(
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 16, 0),
                        child: Row(
                          children: [
                            const BrandLogo(size: 38),
                            const SizedBox(width: 10),
                            const Text(
                              Brand.name,
                              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: AppColors.navy),
                            ),
                            const Spacer(),
                            AnimatedOpacity(
                              opacity: _isLast ? 0 : 1,
                              duration: const Duration(milliseconds: 250),
                              child: _SkipPill(onTap: _isLast ? null : _finish),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: PageView.builder(
                          controller: _controller,
                          itemCount: _pages.length,
                          onPageChanged: (i) {
                            HapticFeedback.selectionClick();
                            setState(() => _index = i);
                          },
                          itemBuilder: (_, i) => _Illustration(page: _pages[i], float: _float),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // ---------- Neeche: safed sheet ----------
              Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(28, 32, 28, 20 + MediaQuery.paddingOf(context).bottom),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(36)),
                  boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 30, offset: Offset(0, -6))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween(begin: const Offset(0.08, 0), end: Offset.zero).animate(anim),
                          child: child,
                        ),
                      ),
                      layoutBuilder: (current, previous) =>
                          Stack(alignment: Alignment.topLeft, children: [...previous, if (current != null) current]),
                      child: _PageText(key: ValueKey(_index), page: page),
                    ),
                    const SizedBox(height: 28),
                    Row(
                      children: [
                        _Dots(index: _index, color: page.color),
                        const Spacer(),
                        _NextButton(
                          page: page,
                          progress: (_index + 1) / _pages.length,
                          isLast: _isLast,
                          onTap: _nextPage,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 36,
                      child: AnimatedOpacity(
                        opacity: _isLast ? 1 : 0,
                        duration: const Duration(milliseconds: 250),
                        child: _isLast
                            ? Row(
                                children: [
                                  const Text('New here? ', style: TextStyle(color: AppColors.muted)),
                                  GestureDetector(
                                    onTap: () => _finish(register: true),
                                    child: const Text(
                                      'Create an account',
                                      style: TextStyle(color: AppColors.coral, fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ],
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkipPill extends StatelessWidget {
  const _SkipPill({required this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.85),
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text('Skip', style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration({required this.page, required this.float});
  final _OnboardPage page;
  final Animation<double> float;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final art = math.min(c.maxWidth * 0.78, c.maxHeight * 0.82).clamp(180.0, 330.0);
      return Center(
        child: SizedBox(
          width: art,
          height: art,
          child: AnimatedBuilder(
            animation: float,
            builder: (_, __) {
              final t = float.value * 2 * math.pi;
              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  // Peeche ke daire
                  Container(
                    width: art,
                    height: art,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ),
                  Container(
                    width: art * 0.76,
                    height: art * 0.76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                  // Beech ka rangeen icon
                  Transform.translate(
                    offset: Offset(0, math.sin(t) * 6),
                    child: Container(
                      width: art * 0.5,
                      height: art * 0.5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [page.color, page.colorEnd],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: page.color.withValues(alpha: 0.4),
                            blurRadius: 36,
                            offset: const Offset(0, 16),
                          ),
                        ],
                      ),
                      child: Icon(page.icon, size: art * 0.24, color: Colors.white),
                    ),
                  ),
                  // Chhote sitare / dots
                  Positioned(top: art * 0.1, left: art * 0.18, child: _Sparkle(color: page.color, size: 10)),
                  Positioned(bottom: art * 0.16, right: art * 0.12, child: _Sparkle(color: page.colorEnd, size: 14)),
                  Positioned(top: art * 0.5, right: art * 0.02, child: const _Sparkle(color: AppColors.gold, size: 8)),
                  // Floating badges
                  Positioned(
                    top: art * 0.12 + math.sin(t) * 8,
                    right: -art * 0.06,
                    child: _FloatingChip(chip: page.chips[0], color: page.color),
                  ),
                  Positioned(
                    bottom: art * 0.1 + math.cos(t) * 8,
                    left: -art * 0.08,
                    child: _FloatingChip(chip: page.chips[1], color: page.color),
                  ),
                ],
              );
            },
          ),
        ),
      );
    });
  }
}

class _Sparkle extends StatelessWidget {
  const _Sparkle({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.55), shape: BoxShape.circle),
    );
  }
}

class _FloatingChip extends StatelessWidget {
  const _FloatingChip({required this.chip, required this.color});
  final _Chip chip;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 10)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Icon(chip.icon, size: 16, color: color),
          ),
          const SizedBox(width: 8),
          Text(chip.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: AppColors.text)),
        ],
      ),
    );
  }
}

class _PageText extends StatelessWidget {
  const _PageText({super.key, required this.page});
  final _OnboardPage page;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: page.title,
            children: [TextSpan(text: page.highlight, style: TextStyle(color: page.color))],
          ),
          style: const TextStyle(
            fontSize: 26,
            height: 1.15,
            fontWeight: FontWeight.w900,
            color: AppColors.navy,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 12),
        Text(page.text, style: const TextStyle(fontSize: 15, height: 1.55, color: AppColors.muted)),
      ],
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.index, required this.color});
  final int index;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(_pages.length, (i) {
        final active = i == index;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          margin: const EdgeInsets.only(right: 6),
          width: active ? 28 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: active ? color : AppColors.border,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}

/// Gol "Next" button, jis ke gird progress ka daira hai.
class _NextButton extends StatelessWidget {
  const _NextButton({required this.page, required this.progress, required this.isLast, required this.onTap});
  final _OnboardPage page;
  final double progress;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 78,
      height: 78,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 78,
            height: 78,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => CircularProgressIndicator(
                value: v,
                strokeWidth: 3,
                strokeCap: StrokeCap.round,
                backgroundColor: AppColors.border,
                valueColor: AlwaysStoppedAnimation(page.color),
              ),
            ),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [page.color, page.colorEnd]),
              boxShadow: [
                BoxShadow(color: page.color.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 8)),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                  child: Icon(
                    isLast ? Icons.check_rounded : Icons.arrow_forward_rounded,
                    key: ValueKey(isLast),
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
