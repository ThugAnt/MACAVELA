import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

/// Xəritənin görünüşü: rəngli binalar, yaşıl parklar və küçə adları.
const String kAppMapStyle = 'https://tiles.openfreemap.org/styles/bright';

/// Xəritədə göstərilən işarə (nöqtə və ad).
class AppMapMarker {
  const AppMapMarker({
    required this.position,
    this.label = '',
    this.color = const Color(0xFF1C7ED6),
    this.radius = 7,
    this.tag,
  });

  final ll.LatLng position;
  final String label;
  final Color color;
  final double radius;

  /// İşarəyə toxunanda qaytarılan obyekt.
  final Object? tag;
}

/// Xəritəyə əmr vermək üçün sadə nəzarətçi.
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

class _AppMapState extends State<AppMap> {
  ml.MapLibreMapController? _map;
  bool _styleReady = false;
  bool _busy = false;
  bool _again = false;
  String _applied = '';

  String get _signature {
    final buffer = StringBuffer();
    for (final marker in widget.markers) {
      buffer
        ..write(marker.position.latitude.toStringAsFixed(6))
        ..write(',')
        ..write(marker.position.longitude.toStringAsFixed(6))
        ..write(',')
        ..write(_hex(marker.color))
        ..write(',')
        ..write(marker.radius)
        ..write(',')
        ..write(marker.label)
        ..write('|');
    }
    buffer.write('#');
    for (final point in widget.route) {
      buffer
        ..write(point.latitude.toStringAsFixed(6))
        ..write(',')
        ..write(point.longitude.toStringAsFixed(6))
        ..write(';');
    }
    buffer.write(_hex(widget.routeColor));
    return buffer.toString();
  }

  @override
  void didUpdateWidget(AppMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  Future<void> _sync() async {
    final map = _map;
    if (map == null || !_styleReady) return;
    if (_busy) {
      _again = true;
      return;
    }
    final signature = _signature;
    if (signature == _applied) return;

    _busy = true;
    try {
      await map.clearCircles();
      await map.clearSymbols();
      await map.clearLines();

      for (final marker in widget.markers) {
        await map.addCircle(
          ml.CircleOptions(
            geometry: _toMl(marker.position),
            circleRadius: marker.radius,
            circleColor: _hex(marker.color),
            circleStrokeColor: '#FFFFFF',
            circleStrokeWidth: 2,
          ),
          marker.tag == null ? null : <String, dynamic>{'tag': marker.tag},
        );
        if (marker.label.isEmpty) continue;
        await map.addSymbol(
          ml.SymbolOptions(
            geometry: _toMl(marker.position),
            textField: marker.label,
            fontNames: const <String>['Noto Sans Regular'],
            textSize: 10.5,
            textColor: '#202124',
            textHaloColor: '#FFFFFF',
            textHaloWidth: 1.4,
            textOffset: const Offset(0, 1.3),
            textMaxWidth: 9,
          ),
          marker.tag == null ? null : <String, dynamic>{'tag': marker.tag},
        );
      }

      if (widget.route.isNotEmpty) {
        await map.addLine(
          ml.LineOptions(
            geometry: widget.route.map(_toMl).toList(),
            lineColor: _hex(widget.routeColor),
            lineWidth: 5,
            lineJoin: 'round',
          ),
        );
      }
      _applied = signature;
    } catch (_) {
      // Xəritə hələ tam hazır deyilsə, növbəti yeniləmədə təkrar cəhd edilir.
      _applied = '';
    } finally {
      _busy = false;
      if (_again) {
        _again = false;
        _sync();
      }
    }
  }

  /// Toxunulan yerin yaxınlığındakı işarəni tapır.
  Object? _markerAt(ll.LatLng point) {
    final zoom = _map?.cameraPosition?.zoom ?? widget.zoom;
    final world = 256 * math.pow(2, zoom).toDouble();

    double x(double longitude) => (longitude + 180) / 360 * world;
    double y(double latitude) {
      final sin = math.sin(latitude * math.pi / 180).clamp(-0.9999, 0.9999);
      return (0.5 - math.log((1 + sin) / (1 - sin)) / (4 * math.pi)) * world;
    }

    final tapX = x(point.longitude);
    final tapY = y(point.latitude);
    Object? nearest;
    var nearestDistance = 40.0;
    for (final marker in widget.markers) {
      if (marker.tag == null) continue;
      final dx = x(marker.position.longitude) - tapX;
      final dy = y(marker.position.latitude) - tapY;
      final distance = math.sqrt(dx * dx + dy * dy);
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearest = marker.tag;
      }
    }
    return nearest;
  }

  @override
  Widget build(BuildContext context) {
    return ml.MapLibreMap(
      styleString: kAppMapStyle,
      initialCameraPosition: ml.CameraPosition(
        target: _toMl(widget.center),
        zoom: widget.zoom,
      ),
      minMaxZoomPreference: ml.MinMaxZoomPreference(widget.minZoom, widget.maxZoom),
      trackCameraPosition: true,
      compassEnabled: false,
      logoEnabled: false,
      attributionButtonPosition: ml.AttributionButtonPosition.bottomLeft,
      onMapCreated: (map) {
        _map = map;
        widget.controller?._attach(map);
        map.onCircleTapped.add((circle) {
          final tag = circle.data?['tag'];
          if (tag != null) widget.onMarkerTap?.call(tag);
        });
        map.onSymbolTapped.add((symbol) {
          final tag = symbol.data?['tag'];
          if (tag != null) widget.onMarkerTap?.call(tag);
        });
        _sync();
      },
      onStyleLoadedCallback: () {
        _styleReady = true;
        _applied = '';
        _sync();
      },
      onCameraIdle: () => widget.onCameraIdle?.call(),
      onMapLongClick: (_, coordinates) => widget.onLongPress
          ?.call(ll.LatLng(coordinates.latitude, coordinates.longitude)),
      onMapClick: (_, coordinates) {
        final point = ll.LatLng(coordinates.latitude, coordinates.longitude);
        final tag = _markerAt(point);
        if (tag != null) {
          widget.onMarkerTap?.call(tag);
        } else {
          widget.onMapTap?.call(point);
        }
      },
    );
  }
}
