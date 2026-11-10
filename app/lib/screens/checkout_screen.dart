import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../models.dart';
import '../state/auth_provider.dart';
import '../state/cart_provider.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import 'order_success_screen.dart';
import 'payment_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _notes = TextEditingController();
  final _promo = TextEditingController();

  Quote? _quote;
  String? _appliedPromo;
  String? _promoMsg;
  bool _promoOk = false;
  List<String> _methods = ['cod'];
  String _method = 'cod';
  bool _loadingQuote = true;
  bool _placing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _name.text = user?.name ?? '';
    _phone.text = user?.phone ?? '';
    for (final c in [_name, _phone, _address, _city]) {
      c.addListener(_onAddressChanged);
    }
    _loadSavedAddress();
    _init();
  }

  void _onAddressChanged() => setState(() {});

  bool get _addressDone =>
      _name.text.trim().length >= 2 &&
      _phone.text.replaceAll(RegExp(r'[^0-9]'), '').length >= 10 &&
      _address.text.trim().length >= 5 &&
      _city.text.trim().length >= 2;

  @override
  void dispose() {
    for (final c in [_name, _phone, _address, _city, _notes, _promo]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadSavedAddress() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('address');
    if (raw == null) return;
    final a = jsonDecode(raw) as Map<String, dynamic>;
    if (!mounted) return;
    setState(() {
      _name.text = a['name'] ?? _name.text;
      _phone.text = a['phone'] ?? _phone.text;
      _address.text = a['address'] ?? '';
      _city.text = a['city'] ?? '';
    });
  }

  Future<void> _init() async {
    try {
      final store = await Api.instance.store();
      if (mounted && store.paymentMethods.isNotEmpty) {
        setState(() {
          _methods = store.paymentMethods;
          _method = _methods.first;
        });
      }
    } catch (_) {}
    await _refreshQuote();
  }

  Future<void> _refreshQuote({String? promo}) async {
    setState(() {
      _loadingQuote = true;
      _error = null;
    });
    try {
      final q = await Api.instance.quote(context.read<CartProvider>().toApi(), promo ?? _appliedPromo);
      if (!mounted) return;
      setState(() {
        _quote = q;
        if (promo != null) {
          _promoOk = q.promoCode != null;
          _promoMsg = q.promoMessage;
          _appliedPromo = q.promoCode;
          if (_promoOk) HapticFeedback.mediumImpact();
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loadingQuote = false);
    }
  }

  Future<void> _placeOrder() async {
    if (!_form.currentState!.validate()) {
      HapticFeedback.heavyImpact();
      showMsg(context, 'Please complete your delivery address', error: true);
      return;
    }
    final cart = context.read<CartProvider>();
    setState(() => _placing = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'address',
        jsonEncode({'name': _name.text, 'phone': _phone.text, 'address': _address.text, 'city': _city.text}),
      );
      final (order, paymentUrl) = await Api.instance.placeOrder({
        'items': cart.toApi(),
        'promo_code': _appliedPromo,
        'payment_method': _method,
        'customer_name': _name.text.trim(),
        'customer_phone': _phone.text.trim(),
        'address': _address.text.trim(),
        'city': _city.text.trim(),
        'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      });
      cart.clear();
      if (!mounted) return;

      bool? paid;
      if (paymentUrl != null) {
        paid = await Navigator.push<bool>(
          context,
          MaterialPageRoute(builder: (_) => PaymentScreen(url: paymentUrl)),
        );
      }
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => OrderSuccessScreen(order: order, paid: paid)),
      );
    } catch (e) {
      if (mounted) showMsg(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Checkout'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(54),
          child: _Steps(addressDone: _addressDone, paymentDone: _addressDone),
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          children: [
            _section(
              step: 1,
              title: 'Delivery Address',
              icon: Icons.location_on_rounded,
              color: AppColors.coral,
              done: _addressDone,
              child: Column(children: [
                _field(_name, 'Full name', Icons.person_outline_rounded,
                    caps: TextCapitalization.words,
                    validator: (v) => (v ?? '').trim().length < 2 ? 'Please enter your name' : null),
                _field(_phone, 'Mobile number', Icons.phone_iphone_rounded,
                    keyboard: TextInputType.phone,
                    validator: (v) =>
                        (v ?? '').replaceAll(RegExp(r'[^0-9]'), '').length < 10 ? 'Please enter a valid number' : null),
                _field(_address, 'House #, street, area', Icons.home_outlined,
                    maxLines: 2,
                    validator: (v) => (v ?? '').trim().length < 5 ? 'Please enter your full address' : null),
                _field(_city, 'City', Icons.location_city_rounded,
                    caps: TextCapitalization.words,
                    validator: (v) => (v ?? '').trim().length < 2 ? 'Please enter your city' : null),
                _field(_notes, 'Delivery notes (optional)', Icons.sticky_note_2_outlined, last: true),
              ]),
            ),
            _section(
              step: 2,
              title: 'Payment Method',
              icon: Icons.account_balance_wallet_rounded,
              color: AppColors.navy,
              done: true,
              child: Column(children: _methods.map(_methodTile).toList()),
            ),
            _section(
              title: 'Promo Code',
              icon: Icons.local_offer_rounded,
              color: const Color(0xFF7E57C2),
              child: _promoBox(),
            ),
            _section(
              step: 3,
              title: 'Order Summary',
              icon: Icons.receipt_long_rounded,
              color: AppColors.success,
              child: _summary(),
            ),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_rounded, size: 13, color: AppColors.muted),
                SizedBox(width: 6),
                Text('Your information is safe & secure', style: TextStyle(fontSize: 11, color: AppColors.muted)),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: _bottomBar(),
    );
  }

  // ---------------- Hisse ----------------

  Widget _section({
    int? step,
    required String title,
    required IconData icon,
    required Color color,
    required Widget child,
    bool done = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.navy)),
          ),
          if (step != null)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: done
                  ? const Icon(Icons.check_circle_rounded, key: ValueKey(true), color: AppColors.success, size: 20)
                  : Text('Step $step',
                      key: const ValueKey(false),
                      style: const TextStyle(fontSize: 11, color: AppColors.muted, fontWeight: FontWeight.w500)),
            ),
        ]),
        const SizedBox(height: 14),
        child,
      ]),
    );
  }

  Widget _field(
    TextEditingController c,
    String hint,
    IconData icon, {
    TextInputType? keyboard,
    TextCapitalization caps = TextCapitalization.none,
    int maxLines = 1,
    bool last = false,
    String? Function(String?)? validator,
  }) {
    OutlineInputBorder b(Color col, [double w = 1.2]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: col, width: w),
        );
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 10),
      child: TextFormField(
        controller: c,
        keyboardType: keyboard,
        textCapitalization: caps,
        maxLines: maxLines,
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        validator: validator,
        style: const TextStyle(fontSize: 14),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Color(0xFFA0A7B1), fontSize: 13.5),
          prefixIcon: Icon(icon, size: 19, color: AppColors.navy.withValues(alpha: 0.6)),
          filled: true,
          fillColor: const Color(0xFFF6F7FA),
          border: b(Colors.transparent),
          enabledBorder: b(Colors.transparent),
          focusedBorder: b(AppColors.navy, 1.5),
          errorBorder: b(AppColors.sale.withValues(alpha: 0.6)),
          focusedErrorBorder: b(AppColors.sale, 1.5),
        ),
      ),
    );
  }

  Widget _methodTile(String m) {
    const icons = {
      'cod': Icons.payments_rounded,
      'payfast': Icons.account_balance_rounded,
      'card': Icons.credit_card_rounded,
    };
    const colors = {'cod': AppColors.success, 'payfast': AppColors.navy, 'card': Color(0xFF7E57C2)};
    const subtitles = {
      'cod': 'Pay in cash when your order arrives',
      'payfast': 'Bank account, JazzCash, Easypaisa',
      'card': 'Visa / Mastercard (secure page)',
    };
    final sel = _method == m;
    final color = colors[m] ?? AppColors.navy;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _method = m);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: sel ? AppColors.coralLight.withValues(alpha: 0.6) : const Color(0xFFF6F7FA),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: sel ? AppColors.coral : Colors.transparent, width: 1.5),
        ),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Icon(icons[m] ?? Icons.payment, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(paymentLabel(m), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.text)),
              Text(subtitles[m] ?? '', style: const TextStyle(color: AppColors.muted, fontSize: 11)),
            ]),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: sel ? AppColors.offerGradient : null,
              border: sel ? null : Border.all(color: const Color(0xFFCFCBC4), width: 1.5),
            ),
            child: sel ? const Icon(Icons.check_rounded, size: 14, color: Colors.white) : null,
          ),
        ]),
      ),
    );
  }

  Widget _promoBox() {
    if (_appliedPromo != null) {
      return Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(
          color: const Color(0xFFE5F3EC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
        ),
        child: Row(children: [
          const Icon(Icons.verified_rounded, color: AppColors.success, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$_appliedPromo applied',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.success, fontSize: 13.5)),
              if (_promoMsg != null) Text(_promoMsg!, style: const TextStyle(fontSize: 11.5, color: AppColors.text)),
            ]),
          ),
          IconButton(
            tooltip: 'Remove',
            icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.muted),
            onPressed: () {
              _promo.clear();
              setState(() {
                _appliedPromo = null;
                _promoMsg = null;
              });
              _refreshQuote();
            },
          ),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.only(left: 12, right: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF6F7FA),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFDCD7EE), style: BorderStyle.solid),
        ),
        child: Row(children: [
          const Icon(Icons.confirmation_number_outlined, size: 19, color: Color(0xFF7E57C2)),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _promo,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 1),
              decoration: const InputDecoration(
                hintText: 'Enter promo code',
                hintStyle: TextStyle(color: Color(0xFFA0A7B1), fontSize: 13.5, letterSpacing: 0, fontWeight: FontWeight.w400),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
              ),
            ),
          ),
          SizedBox(
            height: 36,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(72, 36),
                backgroundColor: AppColors.navy,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
              ),
              onPressed: _loadingQuote
                  ? null
                  : () {
                      final code = _promo.text.trim();
                      if (code.isEmpty) return;
                      FocusScope.of(context).unfocus();
                      _refreshQuote(promo: code);
                    },
              child: const Text('Apply', style: TextStyle(fontSize: 13)),
            ),
          ),
        ]),
      ),
      if (_promoMsg != null && !_promoOk) ...[
        const SizedBox(height: 8),
        Row(children: [
          const Icon(Icons.error_outline_rounded, size: 15, color: AppColors.sale),
          const SizedBox(width: 6),
          Expanded(child: Text(_promoMsg!, style: const TextStyle(color: AppColors.sale, fontSize: 12, fontWeight: FontWeight.w500))),
        ]),
      ],
    ]);
  }

  Widget _summary() {
    if (_loadingQuote && _quote == null) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Center(child: CircularProgressIndicator(color: AppColors.coral, strokeWidth: 2.5)),
      );
    }
    if (_error != null) {
      return Column(children: [
        Text(_error!, style: const TextStyle(color: AppColors.sale)),
        TextButton(onPressed: () => _refreshQuote(), child: const Text('Try again')),
      ]);
    }
    final q = _quote!;
    Widget row(String l, String v, {Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Text(l, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            const Spacer(),
            Text(v, style: TextStyle(color: color ?? AppColors.text, fontWeight: FontWeight.w600, fontSize: 13)),
          ]),
        );
    final items = context.read<CartProvider>().items;
    return Column(children: [
      ...items.map((i) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Stack(fit: StackFit.expand, children: [
                    const ColoredBox(color: Color(0xFFF1F3F7)),
                    NetImage(i.product.image, iconSize: 18),
                  ]),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(i.product.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
                  Text(
                    [if (i.size != null) 'Size ${i.size}', if (i.color != null) i.color!, 'Qty ${i.quantity}'].join(' · '),
                    style: const TextStyle(fontSize: 10.5, color: AppColors.muted),
                  ),
                ]),
              ),
              Text(rs(i.lineTotal), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            ]),
          )),
      const Divider(height: 18),
      row('Subtotal', rs(q.subtotal)),
      if (q.discount > 0) row('Discount (${q.promoCode})', '- ${rs(q.discount)}', color: AppColors.success),
      row('Delivery', q.deliveryFee == 0 ? 'FREE' : rs(q.deliveryFee), color: q.deliveryFee == 0 ? AppColors.success : null),
      const Divider(height: 18),
      Row(children: [
        const Text('Total', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy, fontSize: 15)),
        const Spacer(),
        Text(rs(q.total), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy, fontSize: 17)),
      ]),
    ]);
  }

  Widget _bottomBar() {
    final total = _quote?.total;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 14, 16, 12 + MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: Color(0x12000000), blurRadius: 24, offset: Offset(0, -6))],
      ),
      child: Row(children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Total', style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Text(
                total == null ? '—' : rs(total),
                key: ValueKey(total),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.navy),
              ),
            ),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(
          child: GradientButton(
            label: _method == 'cod' ? 'Place Order' : 'Pay Now',
            icon: _method == 'cod' ? Icons.check_rounded : Icons.lock_rounded,
            busy: _placing,
            onPressed: _quote == null || _loadingQuote ? null : _placeOrder,
          ),
        ),
      ]),
    );
  }
}

/// Upar ke 3 steps: Address → Payment → Confirm
class _Steps extends StatelessWidget {
  const _Steps({required this.addressDone, required this.paymentDone});
  final bool addressDone;
  final bool paymentDone;

  @override
  Widget build(BuildContext context) {
    Widget dot(int n, String label, bool done, bool active) {
      final on = done || active;
      return Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: on ? AppColors.offerGradient : null,
            color: on ? null : const Color(0xFFE9E6E0),
          ),
          alignment: Alignment.center,
          child: done
              ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
              : Text('$n',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: on ? Colors.white : AppColors.muted)),
        ),
        const SizedBox(height: 3),
        Text(label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: on ? AppColors.navy : AppColors.muted)),
      ]);
    }

    Widget line(bool on) => Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: 2.5,
            margin: const EdgeInsets.only(bottom: 16, left: 6, right: 6),
            decoration: BoxDecoration(
              color: on ? AppColors.coral : const Color(0xFFE9E6E0),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 0, 36, 8),
      child: Row(children: [
        dot(1, 'Address', addressDone, !addressDone),
        line(addressDone),
        dot(2, 'Payment', paymentDone, addressDone && !paymentDone),
        line(paymentDone),
        dot(3, 'Confirm', false, paymentDone),
      ]),
    );
  }
}
