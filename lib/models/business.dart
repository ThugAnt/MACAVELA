import 'product.dart';

class Business {
  const Business({
    required this.id,
    required this.name,
    required this.category,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.commissionLabel = '',
    this.commissionPercent,
    this.description = '',
    this.imageUrl = '',
    this.products = const <Product>[],
  });

  final String id;
  final String name;
  final String category;
  final String address;
  final double latitude;
  final double longitude;
  final String commissionLabel;

  /// Komissiya faizi (məsələn 12.5 -> "12.5%").
  final double? commissionPercent;

  /// Mağaza haqqında məlumat.
  final String description;

  /// Mağazanın əsas şəkli (onlayn ünvan).
  final String imageUrl;

  /// Məşhur / çox satan məhsullar.
  final List<Product> products;

  /// Ekranda göstərilən komissiya mətni.
  String get commissionText {
    final percent = commissionPercent;
    if (percent != null) {
      final text =
          percent == percent.roundToDouble() ? percent.toStringAsFixed(0) : percent.toStringAsFixed(1);
      return '$text%';
    }
    return commissionLabel;
  }

  factory Business.fromJson(Map<String, dynamic> j) => Business(
        id: j['id'].toString(),
        name: j['name'] as String,
        category: j['category'] as String? ?? '',
        address: j['address'] as String? ?? '',
        latitude: (j['latitude'] as num).toDouble(),
        longitude: (j['longitude'] as num).toDouble(),
        commissionLabel: j['commission_label'] as String? ?? '',
        commissionPercent: (j['commission_percent'] as num?)?.toDouble(),
        description: j['description'] as String? ?? '',
        imageUrl: j['image_url'] as String? ?? '',
        products: ((j['products'] as List<dynamic>?) ?? const <dynamic>[])
            .map((e) => Product.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
