class Business {
  const Business({
    required this.id,
    required this.name,
    required this.category,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.commissionLabel,
  });

  final String id;
  final String name;
  final String category;
  final String address;
  final double latitude;
  final double longitude;
  final String commissionLabel;

  factory Business.fromJson(Map<String, dynamic> j) => Business(
        id: j['id'].toString(),
        name: j['name'] as String,
        category: j['category'] as String? ?? '',
        address: j['address'] as String? ?? '',
        latitude: (j['latitude'] as num).toDouble(),
        longitude: (j['longitude'] as num).toDouble(),
        commissionLabel: j['commission_label'] as String? ?? '',
      );
}
