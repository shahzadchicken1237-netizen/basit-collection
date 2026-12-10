import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../brand.dart';
import '../state/auth_provider.dart';
import '../theme.dart';
import '../widgets/brand_logo.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import 'shell.dart';

/// Agar user login nahi to login screen kholta hai. true = logged in.
Future<bool> ensureLoggedIn(BuildContext context) async {
  if (context.read<AuthProvider>().isLoggedIn) return true;
  final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
  return ok == true;
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.entry = false, this.startWithRegister = false});

  /// true = app ke shuru mein (splash/onboarding ke baad) khuli hai:
  /// back button nahi, login ke baad Home par jati hai, aur "guest" option hota hai.
  /// false = checkout waghera se khuli hai: login ke baad wapas pichli screen par.
  final bool entry;

  /// Signup tab se shuru karein.
  final bool startWithRegister;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late bool _register = widget.startWithRegister;
  bool _busy = false;
  bool _hide = true;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  void _goHome() {
    Navigator.of(context).pushAndRemoveUntil(fadeRoute(Shell(key: Shell.shellKey)), (_) => false);
  }

  void _setMode(bool register) {
    if (register == _register) return;
    HapticFeedback.selectionClick();
    _form.currentState?.reset();
    setState(() => _register = register);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final auth = context.read<AuthProvider>();
    try {
      if (_register) {
        await auth.register(_name.text, _phone.text, _email.text, _password.text);
      } else {
        await auth.login(_phone.text, _password.text);
      }
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      if (widget.entry) {
        _goHome();
      } else {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) showMsg(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: AppColors.ivory,
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            children: [
              // ---------- Header ----------
              _Header(
                topPadding: top,
                register: _register,
                showBack: !widget.entry,
              ),
              // ---------- Card (header ke upar chadha hua) ----------
              Transform.translate(
                offset: const Offset(0, -56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: const [
                        BoxShadow(color: Color(0x1A1F3A5F), blurRadius: 40, offset: Offset(0, 18)),
                      ],
                    ),
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _ModeSwitch(register: _register, onChanged: _busy ? null : _setMode),
                          const SizedBox(height: 22),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_register) ...[
                                  const _FieldLabel('Full name'),
                                  TextFormField(
                                    controller: _name,
                                    textCapitalization: TextCapitalization.words,
                                    textInputAction: TextInputAction.next,
                                    decoration: _dec('e.g. Ali Khan', Icons.person_outline_rounded),
                                    validator: (v) => (v ?? '').trim().length < 2 ? 'Please enter your name' : null,
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                _FieldLabel(_register ? 'Mobile number' : 'Mobile number or email'),
                                TextFormField(
                                  controller: _phone,
                                  textInputAction: TextInputAction.next,
                                  keyboardType: _register ? TextInputType.phone : TextInputType.emailAddress,
                                  decoration: _dec(
                                    _register ? '03xx xxxxxxx' : '03xx xxxxxxx or you@email.com',
                                    Icons.phone_iphone_rounded,
                                  ),
                                  validator: (v) {
                                    final t = (v ?? '').trim();
                                    if (t.isEmpty) return 'This field is required';
                                    if (_register && t.replaceAll(RegExp(r'[^0-9]'), '').length < 10) {
                                      return 'Please enter a valid mobile number';
                                    }
                                    return null;
                                  },
                                ),
                                if (_register) ...[
                                  const SizedBox(height: 16),
                                  const _FieldLabel('Email', optional: true),
                                  TextFormField(
                                    controller: _email,
                                    textInputAction: TextInputAction.next,
                                    keyboardType: TextInputType.emailAddress,
                                    decoration: _dec('you@email.com', Icons.mail_outline_rounded),
                                    validator: (v) {
                                      final t = (v ?? '').trim();
                                      if (t.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) {
                                        return 'Please enter a valid email';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                                const SizedBox(height: 16),
                                const _FieldLabel('Password'),
                                TextFormField(
                                  controller: _password,
                                  obscureText: _hide,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _busy ? null : _submit(),
                                  decoration: _dec(
                                    _register ? 'At least 6 characters' : 'Enter your password',
                                    Icons.lock_outline_rounded,
                                  ).copyWith(
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _hide ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                        color: AppColors.muted,
                                      ),
                                      onPressed: () => setState(() => _hide = !_hide),
                                    ),
                                  ),
                                  validator: (v) => (v ?? '').length < 6 ? 'At least 6 characters' : null,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 26),
                          GradientButton(
                            label: _register ? 'Create Account' : 'Log In',
                            busy: _busy,
                            onPressed: _submit,
                          ),
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _register ? 'Already have an account? ' : "Don't have an account? ",
                                style: const TextStyle(color: AppColors.muted),
                              ),
                              GestureDetector(
                                onTap: _busy ? null : () => _setMode(!_register),
                                child: Text(
                                  _register ? 'Log in' : 'Sign up',
                                  style: const TextStyle(color: AppColors.coral, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // ---------- Guest ----------
              if (widget.entry)
                Transform.translate(
                  offset: const Offset(0, -36),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      children: [
                        const Row(
                          children: [
                            Expanded(child: Divider()),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12),
                              child: Text('or', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
                            ),
                            Expanded(child: Divider()),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : _goHome,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              side: const BorderSide(color: AppColors.border, width: 1.4),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                              minimumSize: const Size.fromHeight(48),
                            ),
                            icon: const Icon(Icons.storefront_rounded),
                            label: const Text('Continue as guest'),
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'By continuing, you agree to our Terms & Privacy Policy',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _dec(String hint, IconData icon) {
    OutlineInputBorder border(Color c, [double w = 1.2]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c, width: w),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFFA0A7B1), fontWeight: FontWeight.w400),
      prefixIcon: Icon(icon, color: AppColors.navy.withValues(alpha: 0.7)),
      filled: true,
      fillColor: const Color(0xFFF6F7FA),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border(Colors.transparent),
      enabledBorder: border(Colors.transparent),
      focusedBorder: border(AppColors.navy, 1.6),
      errorBorder: border(AppColors.sale.withValues(alpha: 0.6)),
      focusedErrorBorder: border(AppColors.sale, 1.6),
    );
  }
}

/// Upar wala navy hissa: glow, logo aur welcome text.
class _Header extends StatelessWidget {
  const _Header({required this.topPadding, required this.register, required this.showBack});

  final double topPadding;
  final bool register;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(40)),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.navyDeep, AppColors.navy, AppColors.navy2],
          ),
        ),
        child: Stack(
          children: [
            Positioned(top: -w * 0.35, right: -w * 0.3, child: GlowBlob(size: w * 0.9, color: AppColors.coral, opacity: 0.35)),
            Positioned(bottom: -w * 0.5, left: -w * 0.35, child: GlowBlob(size: w, color: AppColors.gold, opacity: 0.14)),
            // Halki lakeerein (pattern)
            Positioned(
              top: topPadding + 40,
              right: 24,
              child: const _Ring(size: 90, opacity: 0.08),
            ),
            Positioned(
              top: topPadding + 120,
              left: -30,
              child: const _Ring(size: 120, opacity: 0.06),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, topPadding + 8, 20, 88),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 44,
                    child: Row(
                      children: [
                        if (showBack)
                          _GlassButton(
                            icon: Icons.arrow_back_ios_new_rounded,
                            onTap: () => Navigator.maybePop(context),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const BrandLogo(size: 52, onDark: true),
                  const SizedBox(height: 22),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (c, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(a),
                        child: c,
                      ),
                    ),
                    layoutBuilder: (cur, prev) =>
                        Stack(alignment: Alignment.topLeft, children: [...prev, if (cur != null) cur]),
                    child: Column(
                      key: ValueKey(register),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          register ? 'Create your\naccount ✨' : 'Welcome\nback 👋',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 27,
                            height: 1.15,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          register
                              ? 'Sign up to place and track your orders'
                              : 'Log in to continue shopping at ${Brand.name}',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 14.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.size, required this.opacity});
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: opacity), width: 14),
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(width: 44, height: 44, child: Icon(icon, color: Colors.white, size: 18)),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {this.optional = false});
  final String text;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text.rich(
        TextSpan(
          text: text,
          children: [
            if (optional)
              const TextSpan(
                text: '  (optional)',
                style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w500, fontSize: 12.5),
              ),
          ],
        ),
        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.text, fontSize: 13.5),
      ),
    );
  }
}

/// Login | Sign Up tabs, sliding indicator ke saath.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.register, required this.onChanged});
  final bool register;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, bool value) {
      final active = register == value;
      return Expanded(
        child: GestureDetector(
          onTap: onChanged == null ? null : () => onChanged!(value),
          behavior: HitTestBehavior.opaque,
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 250),
              style: TextStyle(
                color: active ? Colors.white : AppColors.muted,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
              child: Text(label),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F3F7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            alignment: register ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  gradient: AppColors.brandGradient,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(color: AppColors.navy.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4)),
                  ],
                ),
              ),
            ),
          ),
          Row(children: [tab('Log In', false), tab('Sign Up', true)]),
        ],
      ),
    );
  }
}
