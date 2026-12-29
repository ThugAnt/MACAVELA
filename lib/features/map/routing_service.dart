import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../core/app_settings.dart';

String _t(String key, [Map<String, String>? values]) =>
    AppStrings.lookup(AppSettings.instance.language.value, key, values);

/// Hesablanmış marşrut.
class RoutePlan {
  const RoutePlan({
    required this.points,
    required this.distanceMeters,
    required this.duration,
  });

  final List<LatLng> points;
  final double distanceMeters;
  final Duration duration;

  String get distanceText => distanceMeters >= 1000
      ? '${(distanceMeters / 1000).toStringAsFixed(1)} km'
      : '${distanceMeters.round()} m';

  String get durationText {
    final minutes = duration.inMinutes;
    if (minutes < 60) return _t('route.minutes', {'n': '$minutes'});
    return _t('route.hoursMinutes',
        {'h': '${minutes ~/ 60}', 'm': '${minutes % 60}'});
  }
}

class RoutingException implements Exception {
  RoutingException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Piyada və maşın üçün yol xətti OpenStreetMap marşrut serverlərindən alınır.
class RoutingService {
  static const String _carBase =
      'https://router.project-osrm.org/route/v1/driving';
  static const String _footBase =
      'https://routing.openstreetmap.de/routed-foot/route/v1/foot';

  static Future<RoutePlan> plan({
    required LatLng from,
    required LatLng to,
    required bool walking,
  }) async {
    final base = walking ? _footBase : _carBase;
    final coords = '${from.longitude.toStringAsFixed(6)},'
        '${from.latitude.toStringAsFixed(6)};'
        '${to.longitude.toStringAsFixed(6)},'
        '${to.latitude.toStringAsFixed(6)}';
    final uri = Uri.parse('$base/$coords?overview=full&geometries=geojson');

    final http.Response res;
    try {
      res = await http
          .get(uri, headers: const {'User-Agent': 'MACAVELA/0.1'})
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw RoutingException(_t('route.noServer'));
    }

    if (res.statusCode != 200) {
      throw RoutingException(
          _t('route.failed', {'code': '${res.statusCode}'}));
    }

    final Map<String, dynamic> data;
    try {
      data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw RoutingException(_t('route.badResponse'));
    }

    final routes = data['routes'] as List<dynamic>?;
    if (routes == null || routes.isEmpty) {
      throw RoutingException(_t('route.notFound'));
    }

    final first = routes.first as Map<String, dynamic>;
    final geometry = first['geometry'] as Map<String, dynamic>?;
    final coordinates = geometry?['coordinates'] as List<dynamic>?;
    if (coordinates == null || coordinates.isEmpty) {
      throw RoutingException(_t('route.notFound'));
    }

    final points = <LatLng>[];
    for (final item in coordinates) {
      final pair = item as List<dynamic>;
      points.add(LatLng(
        (pair[1] as num).toDouble(),
        (pair[0] as num).toDouble(),
      ));
    }

    return RoutePlan(
      points: points,
      distanceMeters: (first['distance'] as num?)?.toDouble() ?? 0,
      duration: Duration(
        seconds: ((first['duration'] as num?)?.toDouble() ?? 0).round(),
      ),
    );
  }
}
