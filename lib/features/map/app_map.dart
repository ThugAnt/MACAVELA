import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import 'map_pin.dart';

/// Xəritənin görünüşü: rəngli binalar, yaşıl parklar və küçə adları.
const String kAppMapStyle = 'https://tiles.openfreemap.org/styles/bright';

/// Mağaza stikerlərinin saxlandığı xəritə qatı.
const String _pinsSourceId = 'app_store_pins';
const String _pinsLayerId = 'app_store_pins_layer';

/// Stiker ölçüsü xəritənin öz mağaza ikonları ilə eyni başlayır və
/// zoom etdikcə böyüyür (PNG 120 pikseldir).
const List<dynamic> _pinIconSize = <dynamic>[
  'interpolate',
  <dynamic>['linear'],
  <dynamic>['zoom'],
  9,
  0.15,
  14,
  0.20,
  19,
  0.30,
];

/// Adın stikerin altına düşməsi üçün məsafə.
const List<dynamic> _pinTextOffset = <dynamic>[
  'interpolate',
  <dynamic>['linear'],
  <dynamic>['zoom'],
  9,
  1.0,
  14,
  1.6,
  19,
  2.4,
];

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

class _AppMapState extends State<AppMap> {
  ml.MapLibreMapController? _map;
  bool _styleReady = false;
  bool _busy = false;
  bool _again = false;
  String _applied = '';

  /// Xəritəyə əlavə edilmiş stiker şəkilləri.
  final Map<String, Uint8List> _pinBytes = <String, Uint8List>{};
  final Set<String> _pinsAdded = <String>{};
  bool _pinsLayerAdded = false;

  /// Eyni mağazanın iki dəfə açılmaması üçün son toxunuş.
  Object? _lastTapTag;
  DateTime _lastTapAt = DateTime.fromMillisecondsSinceEpoch(0);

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
        ..write(marker.pin ?? '')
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

      // Stiker şəkilləri hər açar üçün bir dəfə xəritəyə yüklənir.
      for (final marker in widget.markers) {
        final pin = marker.pin;
        if (pin == null || _pinsAdded.contains(pin)) continue;
        final bytes = _pinBytes[pin] ??=
            await renderMapPin(mapPinStyleFor(pin));
        try {
          await map.addImage(pin, bytes);
        } catch (_) {
          // Şəkil artıq varsa, yenidən əlavə etmirik.
        }
        _pinsAdded.add(pin);
      }

      // Mağaza stikerləri ayrı qatda saxlanılır: ölçü zoom ilə dəyişir.
      final features = <Map<String, dynamic>>[];
      for (final marker in widget.markers) {
        final pin = marker.pin;
        if (pin == null) continue;
        features.add(<String, dynamic>{
          'type': 'Feature',
          'geometry': <String, dynamic>{
            'type': 'Point',
            'coordinates': <double>[
              marker.position.longitude,
              marker.position.latitude,
            ],
          },
          'properties': <String, dynamic>{
            'pin': pin,
            'label': marker.label,
          },
        });
      }
      final data = <String, dynamic>{
        'type': 'FeatureCollection',
        'features': features,
      };
      var sourceUpdated = false;
      try {
        await map.setGeoJsonSource(_pinsSourceId, data);
        sourceUpdated = true;
      } catch (_) {
        // Mənbə hələ yoxdur.
      }
      if (!sourceUpdated) {
        try {
          await map.addGeoJsonSource(_pinsSourceId, data);
        } catch (_) {
          // Mənbə artıq varsa, yenidən əlavə etmirik.
        }
      }
      // Qat hər yeniləmədə əlavə etməyə cəhd edirik: stil tam yüklənməyibsə
      // platform false qaytarır, amma xəta atmır, ona görə bayraq tutmaq
      // etibarsızdır. Qat artıq varsa, xəta tutulur və davam edir.
      try {
        await map.addSymbolLayer(
          _pinsSourceId,
          _pinsLayerId,
          const ml.SymbolLayerProperties(
            iconImage: <dynamic>['get', 'pin'],
            iconSize: _pinIconSize,
            iconAllowOverlap: true,
            iconIgnorePlacement: true,
            // Stiker altında ad: xəritənin öz adları kimi.
            textField: <dynamic>['get', 'label'],
            textFont: const <String>['Noto Sans Regular'],
            textSize: 11.5,
            textColor: '#202124',
            textHaloColor: '#FFFFFF',
            textHaloWidth: 1.4,
            textAnchor: 'top',
            textOffset: _pinTextOffset,
            textMaxWidth: 9,
            textAllowOverlap: true,
            textIgnorePlacement: true,
          ),
          enableInteraction: true,
        );
      } catch (_) {
        // Qat artıq var və ya stil hələ hazır deyil: növbəti yeniləmə təkrar cəhd edir.
      }

      // İşarə obyektləri platformaya ötürülmür: yalnız sıra nömrəsi gedir.
      for (var i = 0; i < widget.markers.length; i++) {
        final marker = widget.markers[i];
        // Stikerli mağazalar yuxarıdakı qatda çəkilir.
        if (marker.pin != null) continue;
        await map.addCircle(
          ml.CircleOptions(
            geometry: _toMl(marker.position),
            circleRadius: marker.radius,
            circleColor: _hex(marker.color),
            circleStrokeColor: '#FFFFFF',
            circleStrokeWidth: 2,
          ),
          marker.tag == null ? null : <String, dynamic>{'tag': i},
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
          marker.tag == null ? null : <String, dynamic>{'tag': i},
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
      // Xəritə hələ tam hazır deyilsə, növbəti yeniləmə təkrar cəhd edir.
      _applied = '';
    } finally {
      _busy = false;
      if (_again) {
        _again = false;
        _sync();
      }
    }
  }

  /// Stiker qatına toxunuşu işarəyə çevirir.
  void _tapPin(ml.LatLng coordinates) {
    final tag = _markerAt(ll.LatLng(coordinates.latitude, coordinates.longitude));
    if (tag == null) return;
    // Həm qat, həm də xəritə toxunuşu gələ bilər: birini buraxırıq.
    final now = DateTime.now();
    if (identical(tag, _lastTapTag) &&
        now.difference(_lastTapAt) < const Duration(milliseconds: 600)) {
      return;
    }
    _lastTapTag = tag;
    _lastTapAt = now;
    widget.onMarkerTap?.call(tag);
  }

  /// Platformadan gələn sıra nömrəsini işarəyə çevirir.
  void _tapTag(Object? data) {
    if (data is! Map) return;
    final index = data['tag'];
    if (index is! num) return;
    final position = index.toInt();
    if (position < 0 || position >= widget.markers.length) return;
    final tag = widget.markers[position].tag;
    if (tag != null) widget.onMarkerTap?.call(tag);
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
    return Stack(
      fit: StackFit.expand,
      children: [
        ml.MapLibreMap(
          styleString: kAppMapStyle,
          initialCameraPosition: ml.CameraPosition(
            target: _toMl(widget.center),
            zoom: widget.zoom,
          ),
          minMaxZoomPreference: ml.MinMaxZoomPreference(
            widget.minZoom,
            widget.maxZoom,
          ),
          trackCameraPosition: true,
          compassEnabled: false,
          logoEnabled: false,
          // Mavi (i) düyməsi bağlanır; əvəzinə mətn şəklində mənbə göstərilir.
          attributionEnabled: false,
          onMapCreated: (map) {
            _map = map;
            widget.controller?._attach(map);
            map.onCircleTapped.add((circle) => _tapTag(circle.data));
            map.onSymbolTapped.add((symbol) => _tapTag(symbol.data));
            map.onFeatureTapped.add((point, coordinates, id, layerId, _) {
              if (layerId == _pinsLayerId) _tapPin(coordinates);
            });
            _sync();
          },
          onStyleLoadedCallback: () {
            _styleReady = true;
            _applied = '';
            // Yeni üslubda şəkillər yenidən yüklənməlidir.
            _pinsAdded.clear();
            _pinsLayerAdded = false;
            _sync();
          },
          onCameraIdle: () => widget.onCameraIdle?.call(),
          onMapLongClick: (_, coordinates) => widget.onLongPress
              ?.call(ll.LatLng(coordinates.latitude, coordinates.longitude)),
          onMapClick: (_, coordinates) {
            final point =
                ll.LatLng(coordinates.latitude, coordinates.longitude);
            final tag = _markerAt(point);
            if (tag != null) {
              _tapPin(coordinates);
            } else {
              widget.onMapTap?.call(point);
            }
          },
        ),
        // Mənbə mətni: kart məlumatı OpenStreetMap-dən gəlir.
        const Positioned(
          left: 6,
          bottom: 4,
          child: IgnorePointer(
            child: Text(
              '© OpenStreetMap',
              style: TextStyle(
                fontSize: 9.5,
                color: Color(0xAA202124),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
