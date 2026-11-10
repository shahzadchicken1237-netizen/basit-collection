double _d(dynamic v) => v == null ? 0 : (v as num).toDouble();
List<String> _strings(dynamic v) => v == null ? <String>[] : List<String>.from((v as List).map((e) => e.toString()));

class Category {
  final int id;
  final String name;
  final String? imageUrl;
  final String? icon;
  final int? parentId;
  final List<Category> children;

  Category({
    required this.id,
    required this.name,
    this.imageUrl,
    this.icon,
    this.parentId,
    this.children = const [],
  });

  factory Category.fromJson(Map<String, dynamic> j) => Category(
        id: j['id'],
        name: j['name'],
        imageUrl: j['image_url'],
        icon: j['icon'],
        parentId: j['parent_id'],
        children: ((j['children'] ?? []) as List).map((e) => Category.fromJson(e)).toList(),
      );
}

class Product {
  final int id;
  final int categoryId;
  final String name;
  final String? description;
  final String? brand;
  final double price;
  final double? salePrice;
  final double finalPrice;
  final bool onSale;
  final int stock;
  final List<String> sizes;
  final List<String> colors;
  final List<String> images;

  Product({
    required this.id,
    required this.categoryId,
    required this.name,
    this.description,
    this.brand,
    required this.price,
    this.salePrice,
    required this.finalPrice,
    required this.onSale,
    required this.stock,
    required this.sizes,
    required this.colors,
    required this.images,
  });

  String? get image => images.isNotEmpty ? images.first : null;
  bool get inStock => stock > 0;
  int get discountPercent => onSale && price > 0 ? (((price - finalPrice) / price) * 100).round() : 0;

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: j['id'],
        categoryId: j['category_id'] ?? 0,
        name: j['name'],
        description: j['description'],
        brand: j['brand'],
        price: _d(j['price']),
        salePrice: j['sale_price'] == null ? null : _d(j['sale_price']),
        finalPrice: _d(j['final_price'] ?? j['price']),
        onSale: j['on_sale'] ?? false,
        stock: j['stock'] ?? 0,
        sizes: _strings(j['sizes']),
        colors: _strings(j['colors']),
        images: _strings(j['images']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'category_id': categoryId,
        'name': name,
        'description': description,
        'brand': brand,
        'price': price,
        'sale_price': salePrice,
        'final_price': finalPrice,
        'on_sale': onSale,
        'stock': stock,
        'sizes': sizes,
        'colors': colors,
        'images': images,
      };
}

class BannerItem {
  final int id;
  final String title;
  final String? subtitle;
  final String? imageUrl;
  final int? categoryId;
  final int? productId;
  final String? promoCode;

  BannerItem({
    required this.id,
    required this.title,
    this.subtitle,
    this.imageUrl,
    this.categoryId,
    this.productId,
    this.promoCode,
  });

  factory BannerItem.fromJson(Map<String, dynamic> j) => BannerItem(
        id: j['id'],
        title: j['title'],
        subtitle: j['subtitle'],
        imageUrl: j['image_url'],
        categoryId: j['category_id'],
        productId: j['product_id'],
        promoCode: j['promo_code'],
      );
}

class StoreInfo {
  final double deliveryFee;
  final double? freeDeliveryAbove;
  final List<String> paymentMethods;
  final String? supportPhone;
  final String? supportWhatsapp;
  final String? announcement;

  StoreInfo({
    required this.deliveryFee,
    this.freeDeliveryAbove,
    required this.paymentMethods,
    this.supportPhone,
    this.supportWhatsapp,
    this.announcement,
  });

  factory StoreInfo.fromJson(Map<String, dynamic> j) => StoreInfo(
        deliveryFee: _d(j['delivery_fee']),
        freeDeliveryAbove: j['free_delivery_above'] == null ? null : _d(j['free_delivery_above']),
        paymentMethods: _strings(j['payment_methods']),
        supportPhone: j['support_phone'],
        supportWhatsapp: j['support_whatsapp'],
        announcement: j['announcement'],
      );
}

class HomeData {
  final List<BannerItem> banners;
  final List<Category> categories;
  final List<Product> sale;
  final List<Product> featured;
  final List<Product> newArrivals;
  final StoreInfo store;

  HomeData({
    required this.banners,
    required this.categories,
    required this.sale,
    required this.featured,
    required this.newArrivals,
    required this.store,
  });

  factory HomeData.fromJson(Map<String, dynamic> j) {
    List<Product> ps(String k) => (j[k] as List).map((e) => Product.fromJson(e)).toList();
    return HomeData(
      banners: (j['banners'] as List).map((e) => BannerItem.fromJson(e)).toList(),
      categories: (j['categories'] as List).map((e) => Category.fromJson(e)).toList(),
      sale: ps('sale'),
      featured: ps('featured'),
      newArrivals: ps('new_arrivals'),
      store: StoreInfo.fromJson(j['store']),
    );
  }
}

class AppUser {
  final int id;
  final String name;
  final String? phone;
  final String? email;

  AppUser({required this.id, required this.name, this.phone, this.email});

  factory AppUser.fromJson(Map<String, dynamic> j) =>
      AppUser(id: j['id'], name: j['name'], phone: j['phone'], email: j['email']);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'phone': phone, 'email': email};
}

class Quote {
  final double subtotal;
  final double discount;
  final double deliveryFee;
  final double total;
  final String? promoCode;
  final String? promoMessage;

  Quote({
    required this.subtotal,
    required this.discount,
    required this.deliveryFee,
    required this.total,
    this.promoCode,
    this.promoMessage,
  });

  factory Quote.fromJson(Map<String, dynamic> j) => Quote(
        subtotal: _d(j['subtotal']),
        discount: _d(j['discount']),
        deliveryFee: _d(j['delivery_fee']),
        total: _d(j['total']),
        promoCode: j['promo_code'],
        promoMessage: j['promo_message'],
      );
}

class OrderItem {
  final int? productId;
  final String name;
  final String? image;
  final double unitPrice;
  final int quantity;
  final String? size;
  final String? color;

  OrderItem({
    this.productId,
    required this.name,
    this.image,
    required this.unitPrice,
    required this.quantity,
    this.size,
    this.color,
  });

  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
        productId: j['product_id'],
        name: j['product_name'],
        image: j['image'],
        unitPrice: _d(j['unit_price']),
        quantity: j['quantity'],
        size: j['size'],
        color: j['color'],
      );
}

class Order {
  final int id;
  final String orderNumber;
  final String status;
  final String paymentMethod;
  final String paymentStatus;
  final double subtotal;
  final double discount;
  final double deliveryFee;
  final double total;
  final String? promoCode;
  final String customerName;
  final String customerPhone;
  final String address;
  final String city;
  final DateTime createdAt;
  final List<OrderItem> items;

  Order({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.subtotal,
    required this.discount,
    required this.deliveryFee,
    required this.total,
    this.promoCode,
    required this.customerName,
    required this.customerPhone,
    required this.address,
    required this.city,
    required this.createdAt,
    required this.items,
  });

  bool get canCancel => (status == 'pending' || status == 'confirmed') && paymentStatus != 'paid';
  bool get canPay => paymentMethod != 'cod' && paymentStatus != 'paid' && status != 'cancelled';

  factory Order.fromJson(Map<String, dynamic> j) => Order(
        id: j['id'],
        orderNumber: j['order_number'],
        status: j['status'],
        paymentMethod: j['payment_method'],
        paymentStatus: j['payment_status'],
        subtotal: _d(j['subtotal']),
        discount: _d(j['discount']),
        deliveryFee: _d(j['delivery_fee']),
        total: _d(j['total']),
        promoCode: j['promo_code'],
        customerName: j['customer_name'],
        customerPhone: j['customer_phone'],
        address: j['address'],
        city: j['city'],
        createdAt: DateTime.parse(j['created_at']).toLocal(),
        items: (j['items'] as List).map((e) => OrderItem.fromJson(e)).toList(),
      );
}

class ProductPage {
  final List<Product> items;
  final int total;

  ProductPage(this.items, this.total);
}
