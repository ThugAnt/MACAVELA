import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import 'map_pin.dart';

/// Xəritənin görünüşü: rəngli binalar, yaşıl parklar və küçə adları.
const String kAppMapStyle = 'https://tiles.openfreemap.org/styles/bright';

/// Xəritədə göstərilən işarə (nöqtə və ad).
class AppMapMarker {
  const AppMapMarker({
    required this.position,
    this.label = '',
    this.color = const Color(0xFF1C7ED6),
    this.radius = 7,
    this.pin,
    this.tag,
  });

  final ll.LatLng position;
  final String label;
  final Color color;
  final double radius;

  /// Stiker görüntüsünün açarı (məsələn `restaurant`).
  /// Boş olsa, adi rəngli dairə çəkilir.
  final String? pin;

  /// İşarəyə toxunanda qaytarılan obyekt.
  final Object? tag;
}

/// Xəritəni verilən üçün sadə nəzarətçi.
class AppMapController {
  ml.MapLibreMapController? _map;

  bool get isReady => _map != null;

  void _attach(ml.MapLibreMapController map) => _map = map;

  /// Xəritənin hazırkı mərkəzi.
  ll.LatLng? get center {
    final target = _map?.cameraPosition?.target;
    return target == null ? null : ll.LatLng(target.latitude, target.longitude);
  }

  /// Xəritəni verilən nöqtəyə aparır.
  Future<void> move(ll.LatLng point, double zoom) async {
    await _map?.animateCamera(
      ml.CameraUpdate.newLatLngZoom(_toMl(point), zoom),
    );
  }

  /// Bütün nöqtələri ekrana sığdırır.
  Future<void> fit(
    List<ll.LatLng> points, {
    EdgeInsets padding = const EdgeInsets.all(48),
  }) async {
    if (points.isEmpty) return;
    var minLat = points.first.latitude;
    var maxLat = points.first.latitude;
    var minLng = points.first.longitude;
    var maxLng = points.first.longitude;
    for (final point in points) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLng = math.min(minLng, point.longitude);
      maxLng = math.max(maxLng, point.longitude);
    }
    await _map?.animateCamera(
      ml.CameraUpdate.newLatLngBounds(
        ml.LatLngBounds(
          southwest: ml.LatLng(minLat, minLng),
          northeast: ml.LatLng(maxLat, maxLng),
        ),
        left: padding.left,
        top: padding.top,
        right: padding.right,
        bottom: padding.bottom,
      ),
    );
  }
}

ml.LatLng _toMl(ll.LatLng point) => ml.LatLng(point.latitude, point.longitude);

String _hex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Google xəritəsinə bənzər vektor xəritə.
class AppMap extends StatefulWidget {
  const AppMap({
    super.key,
    required this.center,
    this.zoom = 13,
    this.controller,
    this.markers = const <AppMapMarker>[],
    this.route = const <ll.LatLng>[],
    this.routeColor = const Color(0xFF1C7ED6),
    this.onMarkerTap,
    this.onMapTap,
    this.onLongPress,
    this.onCameraIdle,
    this.minZoom = 3,
    this.maxZoom = 20,
  });

  final ll.LatLng center;
  final double zoom;
  final AppMapController? controller;
  final List<AppMapMarker> markers;
  final List<ll.LatLng> route;
  final Color routeColor;
  final void Function(Object tag)? onMarkerTap;
  final void Function(ll.LatLng point)? onMapTap;
  final void Function(ll.LatLng point)? onLongPress;
  final VoidCallback? onCameraIdle;
  final double minZoom;
  final double maxZoom;

  @override
  State<AppMap> createState() => _AppMapState();
}
