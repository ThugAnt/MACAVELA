import '../core/money.dart';

/// Mağazanın məhsulu. Qiymət qəpik (tam ədəd) kimi saxlanır.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.price,
    this.imageUrl = '',
    this.salesCount = 0,
    this.description = '',
  });

  final String id;
  final String name;
  final Money price;
  final String imageUrl;
  final int salesCount;
  final String description;

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: j['id'].toString(),
        name: j['name'] as String? ?? '',
        price: Money((j['price_qepik'] as num?)?.toInt() ?? 0),
        imageUrl: j['image_url'] as String? ?? '',
        salesCount: (j['sales_count'] as num?)?.toInt() ?? 0,
        description: j['description'] as String? ?? '',
      );
}
