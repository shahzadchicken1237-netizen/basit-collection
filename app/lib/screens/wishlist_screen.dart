import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/wishlist_provider.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import 'shell.dart';

/// Pasandeeda (❤️) products ki list.
class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = context.watch<WishlistProvider>().items;
    return Scaffold(
      appBar: AppBar(title: Text(items.isEmpty ? 'My Wishlist' : 'My Wishlist (${items.length})')),
      body: items.isEmpty
          ? EmptyState(
              icon: Icons.favorite_border_rounded,
              title: 'Your wishlist is empty',
              subtitle: 'Tap the ♡ on any product to save it here',
              action: SizedBox(
                width: 200,
                child: ElevatedButton(
                  onPressed: () => Shell.goTo(context, 0),
                  child: const Text('Start shopping'),
                ),
              ),
            )
          : ProductGrid(products: items),
    );
  }
}
