import 'package:basit_collection/models.dart';
import 'package:basit_collection/widgets/common.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('price format', () {
    expect(rs(2799), 'Rs 2,799');
  });

  test('product discount', () {
    final p = Product.fromJson({
      'id': 1,
      'category_id': 1,
      'name': 'Kurta',
      'price': 1000,
      'sale_price': 750,
      'final_price': 750,
      'on_sale': true,
      'stock': 3,
      'sizes': ['M'],
      'colors': [],
      'images': [],
    });
    expect(p.discountPercent, 25);
    expect(p.inStock, true);
  });
}
