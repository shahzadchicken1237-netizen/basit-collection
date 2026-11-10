import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import '../widgets/shimmer.dart';

/// Category products, sale list and search (with infinite scroll + sorting).
class ProductListScreen extends StatefulWidget {
  final String title;
  final int? categoryId;
  final bool onSale;
  final bool searchMode;

  const ProductListScreen({
    super.key,
    required this.title,
    this.categoryId,
    this.onSale = false,
    this.searchMode = false,
  });

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  static const _recentKey = 'recent_searches';
  static const _popular = ['Kurta', 'Lawn', 'Shoes', 'Sneakers', 'Khussa', 'Kids', 'Rice'];

  final _scroll = ScrollController();
  final _search = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;

  final List<Product> _items = [];
  int _total = 0;
  int _page = 1;
  bool _loading = false;
  String? _error;
  String _sort = 'new';
  late bool _onSale = widget.onSale;
  List<String> _recent = [];

  static const _sorts = {
    'new': ('Newest', Icons.auto_awesome_rounded),
    'price_asc': ('Price: Low', Icons.arrow_upward_rounded),
    'price_desc': ('Price: High', Icons.arrow_downward_rounded),
    'name': ('A – Z', Icons.sort_by_alpha_rounded),
  };

  bool get _hasQuery => _search.text.trim().length >= 2;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _loadMore();
    });
    _search.addListener(() => setState(() {}));
    if (widget.searchMode) {
      _loadRecent();
    } else {
      _loading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    _focus.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  // ---------------- Recent searches ----------------

  Future<void> _loadRecent() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => _recent = prefs.getStringList(_recentKey) ?? []);
  }

  Future<void> _saveRecent(String q) async {
    q = q.trim();
    if (q.length < 2) return;
    _recent
      ..removeWhere((e) => e.toLowerCase() == q.toLowerCase())
      ..insert(0, q);
    if (_recent.length > 8) _recent = _recent.sublist(0, 8);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_recentKey, _recent);
  }

  Future<void> _clearRecent() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_recentKey);
    setState(() => _recent = []);
  }

  void _searchFor(String q) {
    _search.text = q;
    _search.selection = TextSelection.collapsed(offset: q.length);
    _focus.unfocus();
    _saveRecent(q);
    _reload();
  }

  // ---------------- Loading ----------------

  Future<void> _reload() async {
    _page = 1;
    _items.clear();
    _total = 0;
    await _fetch();
  }

  Future<void> _loadMore() async {
    if (_loading || _error != null || _items.length >= _total) return;
    _page++;
    await _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Api.instance.products(
        categoryId: widget.categoryId,
        onSale: _onSale,
        q: widget.searchMode ? _search.text.trim() : null,
        sort: _sort,
        page: _page,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(res.items);
        _total = res.total;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearchChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      if (v.trim().length >= 2) {
        _reload();
      } else {
        setState(() {
          _items.clear();
          _total = 0;
        });
      }
    });
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: widget.searchMode ? 0 : null,
        title: widget.searchMode ? _searchField() : Text(widget.title),
      ),
      body: Column(children: [
        if (!widget.searchMode || _hasQuery) _filters(),
        Expanded(child: _body()),
      ]),
    );
  }

  Widget _searchField() {
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 14, offset: Offset(0, 5))],
        ),
        child: TextField(
          controller: _search,
          focusNode: _focus,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _onSearchChanged,
          onSubmitted: (v) {
            _saveRecent(v);
            _reload();
          },
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Search products...',
            hintStyle: const TextStyle(color: Color(0xFFA0A7B1), fontSize: 13.5),
            prefixIcon: const Icon(Icons.search_rounded, color: AppColors.navy, size: 20),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.muted),
                    onPressed: () {
                      _search.clear();
                      _onSearchChanged('');
                      _focus.requestFocus();
                    },
                  ),
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ),
    );
  }

  /// Sort + Sale chips (horizontal scroll).
  Widget _filters() {
    Widget chip({required String label, IconData? icon, required bool on, required VoidCallback onTap, Color? color}) {
      final c = color ?? AppColors.navy;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: on ? c : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: on ? c : const Color(0xFFE6E3DD)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: on ? Colors.white : c),
                const SizedBox(width: 5),
              ],
              Text(label,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: on ? Colors.white : AppColors.text)),
            ]),
          ),
        ),
      );
    }

    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
        children: [
          chip(
            label: 'On Sale',
            icon: Icons.local_fire_department_rounded,
            on: _onSale,
            color: AppColors.coral,
            onTap: () {
              setState(() => _onSale = !_onSale);
              _reload();
            },
          ),
          for (final e in _sorts.entries)
            chip(
              label: e.value.$1,
              icon: e.value.$2,
              on: _sort == e.key,
              onTap: () {
                if (_sort == e.key) return;
                setState(() => _sort = e.key);
                _reload();
              },
            ),
        ],
      ),
    );
  }

  Widget _body() {
    if (widget.searchMode && !_hasQuery) return _searchHome();
    if (_error != null && _items.isEmpty) return ErrorRetry(message: _error!, onRetry: _reload);
    if (_loading && _items.isEmpty) return const ProductGridSkeleton();
    if (_items.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: 'No products found',
        subtitle: widget.searchMode ? 'Try a different word or check the spelling' : 'Nothing here yet — check back soon',
      );
    }
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
        child: Row(children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '$_total', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy)),
              TextSpan(text: _total == 1 ? ' product' : ' products'),
            ]),
            style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
          ),
          if (widget.searchMode) ...[
            const Text(' for ', style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
            Flexible(
              child: Text(
                '"${_search.text.trim()}"',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.coral, fontWeight: FontWeight.w600, fontSize: 12.5),
              ),
            ),
          ],
        ]),
      ),
      Expanded(
        child: RefreshIndicator(
          color: AppColors.coral,
          onRefresh: _reload,
          child: ProductGrid(products: _items, controller: _scroll),
        ),
      ),
      if (_loading) const LinearProgressIndicator(color: AppColors.coral, minHeight: 2),
    ]);
  }

  /// Search khulte hi (kuch likhne se pehle): recent + popular searches.
  Widget _searchHome() {
    Widget tag(String t, {IconData? icon}) => GestureDetector(
          onTap: () => _searchFor(t),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFEDEAE4)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 14, color: AppColors.muted), const SizedBox(width: 6)],
              Text(t, style: const TextStyle(fontSize: 12.5, color: AppColors.text, fontWeight: FontWeight.w500)),
            ]),
          ),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      children: [
        if (_recent.isNotEmpty) ...[
          Row(children: [
            const Text('Recent searches', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy, fontSize: 14.5)),
            const Spacer(),
            GestureDetector(
              onTap: _clearRecent,
              child: const Text('Clear', style: TextStyle(color: AppColors.coral, fontWeight: FontWeight.w600, fontSize: 12.5)),
            ),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: _recent.map((t) => tag(t, icon: Icons.history_rounded)).toList()),
          const SizedBox(height: 26),
        ],
        const Text('Popular searches', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy, fontSize: 14.5)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: _popular.map((t) => tag(t, icon: Icons.trending_up_rounded)).toList()),
        const SizedBox(height: 40),
        Center(
          child: Column(children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: const BoxDecoration(color: AppColors.navyLight, shape: BoxShape.circle),
              child: const Icon(Icons.manage_search_rounded, size: 42, color: AppColors.navy),
            ),
            const SizedBox(height: 14),
            const Text('What are you looking for?',
                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy, fontSize: 15)),
            const SizedBox(height: 4),
            const Text('Search clothing, shoes, grocery and more',
                style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
          ]),
        ),
      ],
    );
  }
}
