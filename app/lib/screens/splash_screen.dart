import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../brand.dart';
import '../api.dart';
import '../state/auth_provider.dart';
import '../theme.dart';
import '../widgets/brand_logo.dart';
import '../widgets/decor.dart';
import 'login_screen.dart';
import 'onboarding_screen.dart';
import 'shell.dart';

/// Pehli screen: logo animation, phir:
/// - pehli dafa  -> Onboarding
/// - logged in   -> Home
/// - warna       -> Login / Signup
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 2600);

  /// Logo, text aur progress bar ki ek dafa chalne wali animation.
  late final AnimationController _intro = AnimationController(vsync: this, duration: _duration)..forward();

  /// Logo ke gird phailti lehrein aur glow ki halki harkat (baar baar).
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))
    ..repeat();

  late final Animation<double> _logo =
      CurvedAnimation(parent: _intro, curve: const Interval(0.0, 0.45, curve: Curves.elasticOut));
  late final Animation<double> _title =
      CurvedAnimation(parent: _intro, curve: const Interval(0.25, 0.6, curve: Curves.easeOutCubic));
  late final Animation<double> _tagline =
      CurvedAnimation(parent: _intro, curve: const Interval(0.4, 0.75, curve: Curves.easeOut));
  late final Animation<double> _progress =
      CurvedAnimation(parent: _intro, curve: const Interval(0.3, 1.0, curve: Curves.easeInOutCubic));

  @override
  void initState() {
    super.initState();
    // Splash/onboarding ke dauran server jaagna shuru kar de (free hosting par so jata hai)
    Api.instance.wake();
    _next();
  }

  Future<void> _next() async {
    final results = await Future.wait([
      SharedPreferences.getInstance(),
      Future.delayed(_duration + const Duration(milliseconds: 150)),
    ]);
    if (!mounted) return;
    final prefs = results[0] as SharedPreferences;
    final onboardingDone = prefs.getBool(OnboardingScreen.doneKey) ?? false;
    final loggedIn = context.read<AuthProvider>().isLoggedIn;

    final Widget page;
    if (!onboardingDone) {
      page = const OnboardingScreen();
    } else if (loggedIn) {
      page = Shell(key: Shell.shellKey);
    } else {
      page = const LoginScreen(entry: true);
    }
    Navigator.of(context).pushReplacement(fadeRoute(page));
  }

  @override
  void dispose() {
    _intro.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: AppColors.navyDark,
        body: Stack(
          // Har layer poori screen par phaile (warna content left-top par chipak jata hai)
          fit: StackFit.expand,
          children: [
            // Background gradient
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.navyDeep, AppColors.navyDark, AppColors.navy],
                  ),
                ),
              ),
            ),
            // Halki harkat karte glow
            AnimatedBuilder(
              animation: _pulse,
              builder: (_, __) {
                final t = _pulse.value * 2 * math.pi;
                return Stack(children: [
                  Positioned(
                    top: -size.width * 0.35 + math.sin(t) * 12,
                    right: -size.width * 0.3,
                    child: GlowBlob(size: size.width * 1.0, color: AppColors.coral, opacity: 0.32),
                  ),
                  Positioned(
                    bottom: -size.width * 0.45 + math.cos(t) * 14,
                    left: -size.width * 0.4,
                    child: GlowBlob(size: size.width * 1.15, color: AppColors.gold, opacity: 0.16),
                  ),
                  Positioned(
                    top: size.height * 0.42,
                    left: -size.width * 0.25,
                    child: GlowBlob(size: size.width * 0.6, color: const Color(0xFF5B8BD0), opacity: 0.18),
                  ),
                ]);
              },
            ),
            SafeArea(
              child: Column(
                children: [
                  const Spacer(flex: 5),
                  // Logo + phailti lehrein
                  SizedBox(
                    width: 220,
                    height: 220,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        AnimatedBuilder(
                          animation: _pulse,
                          builder: (_, __) => Stack(
                            alignment: Alignment.center,
                            children: [_ring(_pulse.value), _ring((_pulse.value + 0.5) % 1)],
                          ),
                        ),
                        ScaleTransition(
                          scale: _logo,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.08),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                            ),
                            child: const BrandLogo(size: 104, onDark: true),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Naam
                  FadeTransition(
                    opacity: _title,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, 0.5), end: Offset.zero).animate(_title),
                      child: const Column(
                        children: [
                          Text(
                            Brand.splashTop,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 40,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 10,
                              height: 1,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            Brand.splashBottom,
                            style: TextStyle(
                              color: AppColors.coral,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  FadeTransition(
                    opacity: _tagline,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                      ),
                      child: const Text(
                        'Clothing  •  Shoes  •  General Store',
                        style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const Spacer(flex: 6),
                  // Progress bar
                  FadeTransition(
                    opacity: _tagline,
                    child: Column(
                      children: [
                        Container(
                          width: 150,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          alignment: Alignment.centerLeft,
                          child: AnimatedBuilder(
                            animation: _progress,
                            builder: (_, __) => FractionallySizedBox(
                              widthFactor: _progress.value,
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: AppColors.offerGradient,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Style that fits your life',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.45),
                            fontSize: 12,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Logo ke gird phailti hui ek lehar (0 = chhoti/tez, 1 = badi/gayab).
  Widget _ring(double t) {
    final d = 130 + 90 * t;
    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.22 * (1 - t)), width: 1.5),
      ),
    );
  }
}
