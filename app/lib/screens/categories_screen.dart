import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/shimmer.dart';
import 'product_list_screen.dart';

/// Har category ka apna rang (hero card aur icons ke liye).
const _palettes = [
  (bg: AppColors.navyLight, fg: AppColors.navy, grad: [AppColors.navyDark, AppColors.navy2]),
  (bg: AppColors.coralLight, fg: AppColors.coral, grad: [AppColors.coral, AppColors.coral2]),
  (bg: Color(0xFFDDF1E6), fg: AppColors.success, grad: [Color(0xFF2E7D5B), Color(0xFF5BB58A)]),
  (bg: Color(0xFFEDE3F8), fg: Color(0xFF7E57C2), grad: [Color(0xFF6A43B0), Color(0xFF9C7BD8)]),
  (bg: Color(0xFFFFF1D1), fg: Color(0xFFD99A1E), grad: [Color(0xFFC98712), Color(0xFFF2C14E)]),
];

/// Left rail with main categories, right side subcategories.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  List<Category>? _cats;
  String? _error;
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await Api.instance.categories();
      if (mounted) {
        setState(() {
          _cats = c;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  void _open(String title, int id) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProductListScreen(title: title, categoryId: id)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 20,
        title: const Text('Categories'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: 'Search',
                icon: const Icon(Icons.search_rounded, color: AppColors.navy, size: 21),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProductListScreen(title: 'Search', searchMode: true)),
                ),
              ),
            ),
          ),
        ],
      ),
      body: _cats == null
          ? (_error != null
              ? ErrorRetry(message: _error!, onRetry: _load)
              : Shimmer(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 0, 0),
                      child: Column(
                        children: List.generate(
                          4,
                          (_) => const Padding(
                            padding: EdgeInsets.only(bottom: 10),
                            child: SkeletonBox(width: 80, height: 80, radius: 18),
                          ),
                        ),
                      ),
                    ),
                    const Expanded(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(12, 8, 16, 0),
                        child: Column(children: [
                          SkeletonBox(height: 130, radius: 22),
                          SizedBox(height: 14),
                          Row(children: [
                            Expanded(child: SkeletonBox(height: 120, radius: 18)),
                            SizedBox(width: 12),
                            Expanded(child: SkeletonBox(height: 120, radius: 18)),
                          ]),
                        ]),
                      ),
                    ),
                  ]),
                ))
          : _cats!.isEmpty
              ? const EmptyState(icon: Icons.category_outlined, title: 'No categories yet')
              : _body(),
    );
  }

  Widget _body() {
    final cats = _cats!;
    final sel = _selected.clamp(0, cats.length - 1);
    final current = cats[sel];
    final pal = _palettes[sel % _palettes.length];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ---------- Bayen taraf ki categories ----------
        SizedBox(
          width: 92,
          child: ListView.separated(
            padding: EdgeInsets.fromLTRB(12, 8, 0, 16 + MediaQuery.paddingOf(context).bottom),
            itemCount: cats.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final active = i == sel;
              final p = _palettes[i % _palettes.length];
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selected = i);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                  decoration: BoxDecoration(
                    color: active ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: active ? const [BoxShadow(color: AppColors.shadow, blurRadius: 16, offset: Offset(0, 6))] : null,
                  ),
                  child: Column(children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: active ? LinearGradient(colors: p.grad) : null,
                        color: active ? null : p.bg,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(categoryIcon(cats[i].icon), size: 21, color: active ? Colors.white : p.fg),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      cats[i].name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.2,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active ? AppColors.navy : AppColors.muted,
                      ),
                    ),
                  ]),
                ),
              );
            },
          ),
        ),
        // ---------- Dayen taraf: hero + sub-categories ----------
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (c, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(position: Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(a), child: c),
            ),
            child: ListView(
              key: ValueKey(current.id),
              padding: EdgeInsets.fromLTRB(12, 8, 16, 20 + MediaQuery.paddingOf(context).bottom),
              children: [
                GestureDetector(
                  onTap: () => _open(current.name, current.id),
                  child: Container(
                    height: 130,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: pal.grad, begin: Alignment.topLeft, end: Alignment.bottomRight),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [BoxShadow(color: pal.grad.first.withValues(alpha: 0.3), blurRadius: 18, offset: const Offset(0, 8))],
                    ),
                    child: Stack(children: [
                      Positioned(
                        right: -30,
                        top: -30,
                        child: Container(
                          width: 130,
                          height: 130,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.1)),
                        ),
                      ),
                      Positioned(
                        right: 14,
                        bottom: 10,
                        child: Icon(categoryIcon(current.icon), size: 70, color: Colors.white.withValues(alpha: 0.25)),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              current.name,
                              style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.fromLTRB(12, 5, 8, 5),
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Text('Shop all', style: TextStyle(color: pal.grad.first, fontWeight: FontWeight.w600, fontSize: 11.5)),
                                const SizedBox(width: 2),
                                Icon(Icons.arrow_forward_rounded, size: 14, color: pal.grad.first),
                              ]),
                            ),
                          ],
                        ),
                      ),
                    ]),
                  ),
                ),
                if (current.children.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.fromLTRB(4, 20, 0, 12),
                    child: Text('Shop by type', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.navy, fontSize: 14.5)),
                  ),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: current.children.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.92,
                    ),
                    itemBuilder: (_, i) {
                      final sub = current.children[i];
                      final hasImage = (sub.imageUrl ?? '').isNotEmpty;
                      return Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _open(sub.name, sub.id),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: hasImage
                                      ? NetImage(sub.imageUrl, placeholderIcon: categoryIcon(current.icon), iconSize: 30)
                                      : Container(
                                          width: double.infinity,
                                          color: pal.bg,
                                          child: Icon(
                                            categoryIcon(sub.icon ?? sub.name.toLowerCase().split(' ').first),
                                            size: 34,
                                            color: pal.fg,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(children: [
                                Expanded(
                                  child: Text(
                                    sub.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: AppColors.text),
                                  ),
                                ),
                                const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.muted),
                              ]),
                            ]),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
