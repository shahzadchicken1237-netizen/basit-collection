import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config.dart';
import '../theme.dart';

final _rs = NumberFormat('#,##0', 'en_US');
String rs(num v) => 'Rs ${_rs.format(v)}';

IconData categoryIcon(String? icon) {
  switch (icon) {
    case 'clothing':
      return Icons.checkroom_rounded;
    case 'shoes':
      return Icons.ice_skating_rounded;
    case 'store':
      return Icons.shopping_basket_rounded;
    case 'men':
      return Icons.man_rounded;
    case 'women':
      return Icons.woman_rounded;
    case 'kids':
      return Icons.child_care_rounded;
    case 'grocery':
      return Icons.local_grocery_store_rounded;
    case 'household':
      return Icons.cleaning_services_rounded;
    case 'accessories':
      return Icons.watch_rounded;
    case 'bags':
      return Icons.shopping_bag_rounded;
    default:
      return Icons.grid_view_rounded;
  }
}

/// Rang ke naam (Admin Panel mein likha hua, masalan "Sky Blue") se asal rang.
/// Na pehchana jaye to null (phir naam ka pehla harf dikhaya jata hai).
Color? swatchColor(String name) {
  const map = {
    'white': Color(0xFFFFFFFF),
    'off white': Color(0xFFF8F4EC),
    'cream': Color(0xFFF3E9D2),
    'beige': Color(0xFFE3D3B6),
    'black': Color(0xFF1E1E1E),
    'grey': Color(0xFF9AA0A6),
    'gray': Color(0xFF9AA0A6),
    'silver': Color(0xFFC0C4CA),
    'navy': Color(0xFF1F3A5F),
    'blue': Color(0xFF2F6FDB),
    'sky blue': Color(0xFF7EC8F0),
    'teal': Color(0xFF14808C),
    'green': Color(0xFF2E7D5B),
    'mint': Color(0xFFA8E6CF),
    'olive': Color(0xFF7A7F3A),
    'red': Color(0xFFD64545),
    'maroon': Color(0xFF7B1E2B),
    'pink': Color(0xFFF4A6C0),
    'peach': Color(0xFFFFC3A0),
    'orange': Color(0xFFF08A3C),
    'yellow': Color(0xFFF2C94C),
    'mustard': Color(0xFFD4A017),
    'gold': Color(0xFFD4AF37),
    'brown': Color(0xFF8B5A2B),
    'tan': Color(0xFFC8A27A),
    'purple': Color(0xFF7E57C2),
    'lavender': Color(0xFFC7B8EA),
  };
  return map[name.trim().toLowerCase()];
}

/// Network image with a soft branded placeholder when there is no picture.
class NetImage extends StatelessWidget {
  final String? path;
  final BoxFit fit;
  final IconData placeholderIcon;
  final double iconSize;

  const NetImage(this.path,
      {super.key, this.fit = BoxFit.cover, this.placeholderIcon = Icons.shopping_bag_outlined, this.iconSize = 40});

  @override
  Widget build(BuildContext context) {
    final url = Config.imageUrl(path);
    final placeholder = Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF1F4F9), Color(0xFFE6ECF4)],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(placeholderIcon, size: iconSize, color: const Color(0x401F3A5F)),
    );
    if (url.isEmpty) return placeholder;
    return Image.network(
      url,
      fit: fit,
      errorBuilder: (_, __, ___) => placeholder,
      loadingBuilder: (c, child, progress) => progress == null ? child : placeholder,
    );
  }
}

class PriceTag extends StatelessWidget {
  final double price;
  final double finalPrice;
  final bool onSale;
  final double fontSize;

  const PriceTag({super.key, required this.price, required this.finalPrice, required this.onSale, this.fontSize = 15});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 6,
      children: [
        Text(
          rs(finalPrice),
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            color: onSale ? AppColors.sale : AppColors.navy,
          ),
        ),
        if (onSale)
          Text(
            rs(price),
            style: TextStyle(
              fontSize: fontSize - 3,
              color: AppColors.muted,
              decoration: TextDecoration.lineThrough,
            ),
          ),
      ],
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;
  final Widget? leading;

  /// Title ke saath chhota rangeen tag (masalan "Up to 30% OFF").
  final String? tag;

  const SectionHeader(this.title, {super.key, this.onSeeAll, this.leading, this.tag});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 14, 10),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 8)],
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.navy),
            ),
          ),
          if (tag != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: AppColors.coralLight, borderRadius: BorderRadius.circular(20)),
              child: Text(tag!, style: const TextStyle(color: AppColors.coral, fontSize: 10.5, fontWeight: FontWeight.w700)),
            ),
          ],
          const Spacer(),
          if (onSeeAll != null)
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onSeeAll,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('See all', style: TextStyle(color: AppColors.coral, fontWeight: FontWeight.w600, fontSize: 13)),
                  SizedBox(width: 2),
                  Icon(Icons.chevron_right_rounded, color: AppColors.coral, size: 18),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

class ErrorRetry extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorRetry({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(26),
              decoration: const BoxDecoration(color: AppColors.navyLight, shape: BoxShape.circle),
              child: const Icon(Icons.wifi_off_rounded, size: 46, color: AppColors.navy),
            ),
            const SizedBox(height: 18),
            const Text('Oops!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.navy)),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 16),
            SizedBox(width: 160, child: OutlinedButton(onPressed: onRetry, child: const Text('Try again'))),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  const EmptyState({super.key, required this.icon, required this.title, this.subtitle, this.action});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.coralLight.withValues(alpha: 0.5), shape: BoxShape.circle),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: const BoxDecoration(color: AppColors.coralLight, shape: BoxShape.circle),
                child: Icon(icon, size: 46, color: AppColors.coral),
              ),
            ),
            const SizedBox(height: 20),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.navy)),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

void showMsg(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? AppColors.sale : AppColors.navyDark,
    ));
}

String statusLabel(String s) => const {
      'pending': 'Pending',
      'confirmed': 'Confirmed',
      'processing': 'Processing',
      'shipped': 'Shipped',
      'delivered': 'Delivered',
      'cancelled': 'Cancelled',
    }[s] ??
    s;

Color statusColor(String s) => switch (s) {
      'delivered' => AppColors.success,
      'cancelled' => AppColors.sale,
      'shipped' => const Color(0xFF3D5A80),
      'pending' => const Color(0xFFB7791F),
      _ => AppColors.navy,
    };

String paymentLabel(String m) => const {
      'cod': 'Cash on Delivery',
      'payfast': 'PayFast',
      'card': 'Debit / Credit Card',
    }[m] ??
    m;
