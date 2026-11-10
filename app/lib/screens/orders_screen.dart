import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../models.dart';
import '../state/auth_provider.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/decor.dart';
import '../widgets/shimmer.dart';
import 'login_screen.dart';
import 'payment_screen.dart';
import 'shell.dart';

final _date = DateFormat('d MMM yyyy, h:mm a');
final _shortDate = DateFormat('d MMM, h:mm a');

const _activeStatuses = {'pending', 'confirmed', 'processing', 'shipped'};

/// Har status ka icon.
IconData _statusIcon(String s) => switch (s) {
      'pending' => Icons.receipt_long_rounded,
      'confirmed' => Icons.thumb_up_alt_rounded,
      'processing' => Icons.inventory_2_rounded,
      'shipped' => Icons.local_shipping_rounded,
      'delivered' => Icons.home_rounded,
      'cancelled' => Icons.cancel_rounded,
      _ => Icons.receipt_long_rounded,
    };

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => OrdersScreenState();
}

class OrdersScreenState extends State<OrdersScreen> {
  List<Order>? _orders;
  String? _error;
  bool _loading = false;
  int? _userId;
  int _tab = 0; // 0 Active, 1 Completed, 2 Cancelled

  Future<void> refresh() async {
    if (!context.read<AuthProvider>().isLoggedIn || _loading) return;
    _loading = true;
    try {
      final o = await Api.instance.orders();
      if (mounted) {
        setState(() {
          _orders = o;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      _loading = false;
    }
  }

  List<Order> _filtered() {
    final all = _orders ?? const <Order>[];
    return switch (_tab) {
      0 => all.where((o) => _activeStatuses.contains(o.status)).toList(),
      1 => all.where((o) => o.status == 'delivered').toList(),
      _ => all.where((o) => o.status == 'cancelled').toList(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final loggedIn = auth.isLoggedIn;
    if (auth.user?.id != _userId) {
      // user badal gaya (login/logout) - purane orders hata dein
      _userId = auth.user?.id;
      _orders = null;
      _error = null;
    }
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 20,
        title: const Text('My Orders'),
        bottom: loggedIn
            ? PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: _Tabs(
                  index: _tab,
                  counts: _orders == null
                      ? null
                      : [
                          _orders!.where((o) => _activeStatuses.contains(o.status)).length,
                          _orders!.where((o) => o.status == 'delivered').length,
                          _orders!.where((o) => o.status == 'cancelled').length,
                        ],
                  onChanged: (i) {
                    HapticFeedback.selectionClick();
                    setState(() => _tab = i);
                  },
                ),
              )
            : null,
      ),
      body: !loggedIn
          ? EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Please log in',
              subtitle: 'Log in to view and track your orders',
              action: SizedBox(
                width: 200,
                child: ElevatedButton(
                  onPressed: () async {
                    if (await ensureLoggedIn(context)) refresh();
                  },
                  child: const Text('Log In'),
                ),
              ),
            )
          : _list(),
    );
  }

  Widget _list() {
    if (_orders == null) {
      if (_error != null) return ErrorRetry(message: _error!, onRetry: refresh);
      WidgetsBinding.instance.addPostFrameCallback((_) => refresh());
      return Shimmer(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: List.generate(
            3,
            (_) => const Padding(padding: EdgeInsets.only(bottom: 14), child: SkeletonBox(height: 150, radius: 22)),
          ),
        ),
      );
    }
    final list = _filtered();
    if (list.isEmpty) {
      const titles = ['No active orders', 'No completed orders', 'No cancelled orders'];
      const subs = [
        'Orders you place will appear here',
        'Delivered orders will appear here',
        'Cancelled orders will appear here',
      ];
      return RefreshIndicator(
        color: AppColors.coral,
        onRefresh: refresh,
        child: ListView(children: [
          const SizedBox(height: 70),
          EmptyState(
            icon: Icons.receipt_long_outlined,
            title: titles[_tab],
            subtitle: subs[_tab],
            action: _tab == 0
                ? SizedBox(
                    width: 200,
                    child: ElevatedButton(onPressed: () => Shell.goTo(context, 0), child: const Text('Start shopping')),
                  )
                : null,
          ),
        ]),
      );
    }
    return RefreshIndicator(
      color: AppColors.coral,
      onRefresh: refresh,
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + MediaQuery.paddingOf(context).bottom),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) => _OrderCard(
          order: list[i],
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => OrderDetailScreen(order: list[i])));
            refresh();
          },
        ),
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.index, required this.counts, required this.onChanged});
  final int index;
  final List<int>? counts;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const labels = ['Active', 'Completed', 'Cancelled'];
    return Container(
      height: 44,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Stack(children: [
        AnimatedAlign(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          alignment: Alignment(-1 + index * 1.0, 0),
          child: FractionallySizedBox(
            widthFactor: 1 / 3,
            heightFactor: 1,
            child: Container(
              decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(11)),
            ),
          ),
        ),
        Row(
          children: List.generate(3, (i) {
            final active = i == index;
            final n = counts?[i];
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: Center(
                  child: Text(
                    n == null || n == 0 ? labels[i] : '${labels[i]} ($n)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: active ? Colors.white : AppColors.muted,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ]),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});
  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final steps = ['pending', 'confirmed', 'processing', 'shipped', 'delivered'];
    final idx = steps.indexOf(o.status);
    final count = o.items.fold<int>(0, (s, e) => s + e.quantity);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: statusColor(o.status).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_statusIcon(o.status), color: statusColor(o.status), size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('#${o.orderNumber}',
                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy, fontSize: 13.5)),
                  Text(_shortDate.format(o.createdAt), style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                ]),
              ),
              StatusChip(o.status),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              _Thumbs(items: o.items),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  o.items.map((e) => e.name).join(', '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.text, height: 1.35),
                ),
              ),
            ]),
            if (idx >= 0 && o.status != 'delivered') ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (idx + 1) / steps.length,
                  minHeight: 5,
                  backgroundColor: const Color(0xFFEDEFF3),
                  valueColor: AlwaysStoppedAnimation(statusColor(o.status)),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(children: [
              Text('$count ${count == 1 ? 'item' : 'items'}', style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
              const Text('  ·  ', style: TextStyle(color: AppColors.muted)),
              Text(rs(o.total), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.navy)),
              const Spacer(),
              if (o.canPay)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.sale.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
                  child: const Text('Payment pending',
                      style: TextStyle(color: AppColors.sale, fontWeight: FontWeight.w600, fontSize: 10.5)),
                )
              else
                const Row(children: [
                  Text('Details', style: TextStyle(color: AppColors.coral, fontWeight: FontWeight.w600, fontSize: 12)),
                  Icon(Icons.chevron_right_rounded, color: AppColors.coral, size: 18),
                ]),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Order ki pehli 3 tasveerein ek doosre par chadhi hui (+n).
class _Thumbs extends StatelessWidget {
  const _Thumbs({required this.items});
  final List<OrderItem> items;

  @override
  Widget build(BuildContext context) {
    final shown = items.take(3).toList();
    final extra = items.length - shown.length;
    const s = 40.0;
    return SizedBox(
      width: s + (shown.length - 1) * 24 + (extra > 0 ? 24 : 0),
      height: s,
      child: Stack(children: [
        for (var i = 0; i < shown.length; i++)
          Positioned(
            left: i * 24,
            child: Container(
              width: s,
              height: s,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Stack(fit: StackFit.expand, children: [
                  const ColoredBox(color: Color(0xFFF1F3F7)),
                  NetImage(shown[i].image, iconSize: 16),
                ]),
              ),
            ),
          ),
        if (extra > 0)
          Positioned(
            left: shown.length * 24,
            child: Container(
              width: s,
              height: s,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Text('+$extra', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
            ),
          ),
      ]),
    );
  }
}

/// Status ka rangeen chip (Orders aur Order detail dono mein).
class StatusChip extends StatelessWidget {
  final String status;

  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(statusLabel(status), style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 11)),
      ]),
    );
  }
}

// =====================================================================
// Order detail
// =====================================================================

class OrderDetailScreen extends StatefulWidget {
  final Order order;

  const OrderDetailScreen({super.key, required this.order});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late Order _o = widget.order;
  bool _busy = false;

  static const _steps = ['pending', 'confirmed', 'processing', 'shipped', 'delivered'];
  static const _stepTitles = ['Order placed', 'Confirmed', 'Packed', 'On the way', 'Delivered'];
  static const _stepSubs = [
    'We have received your order',
    'Your order has been confirmed',
    'Your items are being packed',
    'Your order is out for delivery',
    'Enjoy your purchase!',
  ];

  Future<void> _reload() async {
    try {
      final o = await Api.instance.order(_o.id);
      if (mounted) setState(() => _o = o);
    } catch (_) {}
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.cancel_outlined, color: AppColors.sale, size: 32),
        title: const Text('Cancel this order?', style: TextStyle(fontSize: 18)),
        content: const Text('This action cannot be undone.', textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep order', style: TextStyle(color: AppColors.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Yes, cancel', style: TextStyle(color: AppColors.sale)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final o = await Api.instance.cancelOrder(_o.id);
      if (mounted) {
        setState(() => _o = o);
        showMsg(context, 'Order cancelled');
      }
    } catch (e) {
      if (mounted) showMsg(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pay() async {
    setState(() => _busy = true);
    try {
      final url = await Api.instance.retryPayment(_o.id);
      if (url == null || !mounted) return;
      final paid = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => PaymentScreen(url: url)));
      await _reload();
      if (mounted) {
        showMsg(context, paid == true ? 'Payment successful ✓' : 'Payment failed', error: paid != true);
      }
    } catch (e) {
      if (mounted) showMsg(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    final cancelled = o.status == 'cancelled';
    final idx = _steps.indexOf(o.status);
    return Scaffold(
      appBar: AppBar(
        title: Text('#${o.orderNumber}'),
        actions: [
          IconButton(
            tooltip: 'Copy order number',
            icon: const Icon(Icons.copy_rounded, size: 19),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: o.orderNumber));
              showMsg(context, 'Order number copied');
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.coral,
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          children: [
            _hero(o, cancelled, idx),
            if (!cancelled) _box(title: 'Track Order', icon: Icons.route_rounded, child: _timeline(idx)),
            _box(
              title: 'Items',
              icon: Icons.shopping_bag_rounded,
              child: Column(children: [
                ...o.items.map((it) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: 50,
                            height: 50,
                            child: Stack(fit: StackFit.expand, children: [
                              const ColoredBox(color: Color(0xFFF1F3F7)),
                              NetImage(it.image, iconSize: 20),
                            ]),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(it.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            Text(
                              [if (it.size != null) 'Size ${it.size}', if (it.color != null) it.color!, 'Qty ${it.quantity}']
                                  .join(' · '),
                              style: const TextStyle(color: AppColors.muted, fontSize: 11),
                            ),
                          ]),
                        ),
                        Text(rs(it.unitPrice * it.quantity), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      ]),
                    )),
                const Divider(height: 16),
                _row('Subtotal', rs(o.subtotal)),
                if (o.discount > 0) _row('Discount (${o.promoCode})', '- ${rs(o.discount)}', color: AppColors.success),
                _row('Delivery', o.deliveryFee == 0 ? 'FREE' : rs(o.deliveryFee),
                    color: o.deliveryFee == 0 ? AppColors.success : null),
                const Divider(height: 16),
                _row('Total', rs(o.total), bold: true),
              ]),
            ),
            _box(
              title: 'Delivery Address',
              icon: Icons.location_on_rounded,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(o.customerName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                    const SizedBox(height: 2),
                    Text(o.customerPhone, style: const TextStyle(fontSize: 12.5, color: AppColors.text)),
                    const SizedBox(height: 2),
                    Text('${o.address}, ${o.city}', style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.4)),
                  ]),
                ),
              ]),
            ),
            _box(
              title: 'Payment',
              icon: Icons.account_balance_wallet_rounded,
              child: Column(children: [
                _row('Method', paymentLabel(o.paymentMethod)),
                _row(
                  'Status',
                  const {'paid': 'Paid ✓', 'pending': 'Pending', 'failed': 'Failed', 'refunded': 'Refunded'}[o.paymentStatus] ??
                      o.paymentStatus,
                  color: o.paymentStatus == 'paid'
                      ? AppColors.success
                      : (o.paymentStatus == 'failed' ? AppColors.sale : null),
                ),
                _row('Placed on', _date.format(o.createdAt)),
              ]),
            ),
            if (o.canPay) ...[
              GradientButton(label: 'Pay Now', icon: Icons.lock_rounded, busy: _busy, onPressed: _pay),
              const SizedBox(height: 10),
            ],
            if (o.canCancel)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.sale,
                  side: BorderSide(color: AppColors.sale.withValues(alpha: 0.5)),
                  backgroundColor: Colors.white,
                ),
                onPressed: _busy ? null : _cancel,
                icon: const Icon(Icons.close_rounded, size: 18),
                label: const Text('Cancel Order'),
              ),
          ],
        ),
      ),
    );
  }

  /// Upar ka bada rangeen card: abhi order kis haal mein hai.
  Widget _hero(Order o, bool cancelled, int idx) {
    final c = statusColor(o.status);
    final title = cancelled ? 'Order cancelled' : (idx >= 0 ? _stepTitles[idx] : statusLabel(o.status));
    final sub = cancelled ? 'This order has been cancelled' : (idx >= 0 ? _stepSubs[idx] : '');
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [c, Color.lerp(c, Colors.white, 0.3)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: c.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
          child: Icon(_statusIcon(o.status), color: Colors.white, size: 26),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)),
            const SizedBox(height: 2),
            Text(sub, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12)),
          ]),
        ),
      ]),
    );
  }

  Widget _timeline(int current) {
    return Column(
      children: List.generate(_steps.length, (i) {
        final done = i <= current;
        final isCurrent = i == current;
        final last = i == _steps.length - 1;
        return IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: 34,
              child: Column(children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: done ? AppColors.offerGradient : null,
                    color: done ? null : const Color(0xFFF1F3F7),
                    boxShadow: isCurrent
                        ? [BoxShadow(color: AppColors.coral.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, 3))]
                        : null,
                  ),
                  child: Icon(
                    done && !isCurrent ? Icons.check_rounded : _statusIcon(_steps[i]),
                    size: 15,
                    color: done ? Colors.white : const Color(0xFFB9BEC7),
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2.5,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      decoration: BoxDecoration(
                        color: i < current ? AppColors.coral : const Color(0xFFE9E6E0),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 4, bottom: last ? 0 : 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    _stepTitles[i],
                    style: TextStyle(
                      fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w600,
                      fontSize: 13,
                      color: done ? AppColors.navy : AppColors.muted,
                    ),
                  ),
                  Text(_stepSubs[i], style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                ]),
              ),
            ),
          ]),
        );
      }),
    );
  }

  Widget _box({required String title, required IconData icon, required Widget child}) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(color: AppColors.navyLight, borderRadius: BorderRadius.circular(11)),
              child: Icon(icon, color: AppColors.navy, size: 17),
            ),
            const SizedBox(width: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy, fontSize: 14.5)),
          ]),
          const SizedBox(height: 14),
          child,
        ]),
      );

  Widget _row(String l, String v, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text(l,
              style: TextStyle(
                color: bold ? AppColors.navy : AppColors.muted,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                fontSize: bold ? 14.5 : 13,
              )),
          const Spacer(),
          Text(v,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                fontSize: bold ? 16 : 13,
                color: color ?? (bold ? AppColors.navy : AppColors.text),
              )),
        ]),
      );
}
