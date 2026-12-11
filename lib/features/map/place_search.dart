import 'dart:convert';

import 'package:http/http.dart' as http;

/// Xəritədə axtarılan məkan (küçə, bina, park, muzey və s.).
class PlaceResult {
  const PlaceResult({
    required this.name,
    required this.detail,
    required this.latitude,
    required this.longitude,
    this.category = '',
  });

  final String name;
  final String detail;
  final double latitude;
  final double longitude;

  /// OpenStreetMap obyekt növü (məsələn `restaurant`, `street`).
  final String category;

  static PlaceResult? fromJson(Map<String, dynamic> j) {
    final latitude = double.tryParse('${j['lat'] ?? ''}');
    final longitude = double.tryParse('${j['lon'] ?? ''}');
    if (latitude == null || longitude == null) return null;

    final parts = (j['display_name'] as String? ?? '')
        .split(',')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return null;

    return PlaceResult(
      name: parts.first,
      detail: parts.skip(1).take(4).join(', '),
      latitude: latitude,
      longitude: longitude,
      category: j['type'] as String? ?? '',
    );
  }
}

/// Onlayn məkan axtarışı: mağaza olmayan yerləri də tapır.
class PlaceSearch {
  PlaceSearch._();

  static const String _endpoint =
      'https://nominatim.openstreetmap.org/search';

  /// Axtarış yalnız Azərbaycanda olur. Bakı ətrafı üstün tutulur ki,
  /// şəhərin yerləri siyahının əvvəlində görünsün.
  static const String _countryCode = 'az';

  /// Bakı ətrafı: sol, yuxarı, sağ, aşağı (lon, lat).
  static const String _bakuViewbox = '49.70,40.50,50.02,40.28';

  static Future<List<PlaceResult>> suggest(
    String query, {
    String language = 'az',
  }) async {
    final text = query.trim();
    if (text.length < 2) return const <PlaceResult>[];

    final uri = Uri.parse(_endpoint).replace(
      queryParameters: <String, String>{
        'format': 'jsonv2',
        'q': text,
        'limit': '6',
        'addressdetails': '1',
        'accept-language': language,
        'countrycodes': _countryCode,
        'viewbox': _bakuViewbox,
        'bounded': '0',
      },
    );

    final response = await http.get(
      uri,
      headers: const <String, String>{
        'User-Agent': 'MACAVELA/0.1 (macavela.az)',
        'Accept': 'application/json',
      },
    ).timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception('HTTP ${response.statusCode}');
    }

    final data = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    final results = <PlaceResult>[];
    for (final item in data) {
      if (item is! Map<String, dynamic>) continue;
      final place = PlaceResult.fromJson(item);
      if (place != null) results.add(place);
    }
    return results;
  }
}
