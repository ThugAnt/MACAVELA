import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import '../../core/map_pin_size.dart';
import 'map_pin.dart';

/// Xəritənin görünüşü: rəngli binalar, yaşıl parklar və küçə adları.
const String kAppMapStyle = 'https://tiles.openfreemap.org/styles/bright';

/// Stiker xəritənin öz ikonlarından nə qədər böyükdür.
/// Dəyər ayarlardan gəlir: 1.0 = eyni, 2.0 = ikiqat böyük,
/// 0.5 = iki dəfə kiçik.
double get _pinBoost => MapPinSize.instance.scale.value;

/// 1:25000 miqyasına uyğun zoom həddi (Bakı enliyi üçün).
/// Bu həddən yaxın olanda mağaza adları göstərilir.
const double _labelsMinZoom = 14.26;

/// Stiker ölçüsü xəritənin öz ikonları ilə eyni başlayır (100%),
/// zoom etdikcə böyüyür (PNG 120 pikseldir).
double _pinScale(double zoom) {
  final base = zoom <= 9
      ? 0.15
      : zoom >= 19
          ? 0.30
          : zoom <= 14
              ? 0.15 + (zoom - 9) / 5 * 0.05
              : 0.20 + (zoom - 14) / 5 * 0.10;
  return base * _pinBoost;
}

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

  /// Stiker şəkilləri hər açar üçün bir dəfə yüklənir.
  final Map<String, Uint8List> _pinBytes = <String, Uint8List>{};

  /// Şəkillərin hazırkı üsluba əlavə olunduğu açarlar.
  final Set<String> _pinsAdded = <String>{};

  /// Son çəkilən stiker ölçüsünün hesablandığı zoom.
  double? _drawnZoom;

  /// Son çəkilən stiker ölçüsünün hesablandığı əlavə faiz.
  double _appliedBoost = 0;

  @override
  void initState() {
    super.initState();
    MapPinSize.instance.scale.addListener(_onPinScaleChanged);
  }

  @override
  void dispose() {
    MapPinSize.instance.scale.removeListener(_onPinScaleChanged);
    super.dispose();
  }

  /// Ayarlarda ölçü dəyişəndə stikerləri yenidən çəkir.
  void _onPinScaleChanged() {
    _applied = '';
    _appliedBoost = 0;
    _sync();
  }

  /// İşarələrin üst-üstə düşməsinə icazə verilibmi.
  bool _overlapSet = false;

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

  /// Xəritənin öz obyekt (POI) ikonlarını 0.5 dəfə kiçildir.
  Future<void> _shrinkNativeIcons() async {
    final map = _map;
    if (map == null) return;
    const layers = <String, double>{
      'poi_r20': 0.5,
      'poi_r7': 0.5,
      'poi_r1': 0.5,
      'poi_transit': 0.35,
      'airport': 0.5,
    };
    for (final entry in layers.entries) {
      try {
        await map.setLayerProperties(
          entry.key,
          ml.SymbolLayerProperties(iconSize: entry.value),
        );
      } catch (_) {
        // Layer yoxdursa və ya üslub hazır deyilsə, keçirik.
      }
    }
  }

  Future<void> _sync() async {
    final map = _map;
    if (map == null || !_styleReady) return;
    if (_busy) {
      _again = true;
      return;
    }
    final signature = _signature;
    final boost = _pinBoost;
    if (signature == _applied && boost == _appliedBoost) return;

    _busy = true;
    try {
      final zoom = map.cameraPosition?.zoom ?? widget.zoom;
      final scale = _pinScale(zoom);
      // Ad stikerin altından başlayır. Stiker 120 piksel PNG-dir; ekranda
      // cihazın piksel sıxlığına bölünür, ona görə adı da həmin ölçüyə
      // görə yaxınlaşdırırıq (əvvəl adlar ikondan çox aşağıda idi).
      final dpr = MediaQuery.maybeOf(context)?.devicePixelRatio ?? 1.0;
      final labelOffset = Offset(0, (44 * scale / dpr + 2) / 11.5);
      // 1:25000 miqyasından uzaqda (zoom < _labelsMinZoom) mağaza adları
      // gizlənir, yalnız ikonlar görünür; yaxın (zoom >= _labelsMinZoom)
      // adlar da göstərilir.
      final showLabels = zoom >= _labelsMinZoom;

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

      for (var i = 0; i < widget.markers.length; i++) {
        final marker = widget.markers[i];
        final data = marker.tag == null ? null : <String, dynamic>{'tag': i};
        final pin = marker.pin;

        // Stikerli mağaza: şəkil və ad bir işarədə.
        if (pin != null) {
          await map.addSymbol(
            ml.SymbolOptions(
              geometry: _toMl(marker.position),
              iconImage: pin,
              iconSize: scale,
              textField: showLabels ? marker.label : null,
              fontNames: const <String>['Noto Sans Regular'],
              textSize: 11.5,
              textColor: '#202124',
              textHaloColor: '#FFFFFF',
              textHaloWidth: 1.4,
              textAnchor: 'top',
              textOffset: labelOffset,
              textMaxWidth: 9,
            ),
            data,
          );
          continue;
        }

        await map.addCircle(
          ml.CircleOptions(
            geometry: _toMl(marker.position),
            circleRadius: marker.radius,
            circleColor: _hex(marker.color),
            circleStrokeColor: '#FFFFFF',
            circleStrokeWidth: 2,
          ),
          data,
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
          data,
        );
      }

      // Yaxın mağazalar bir-birini gizlətməsin.
      final symbols = map.symbolManager;
      if (!_overlapSet && symbols != null) {
        _overlapSet = true;
        await symbols.setIconAllowOverlap(true);
        await symbols.setIconIgnorePlacement(true);
        await symbols.setTextAllowOverlap(true);
        await symbols.setTextIgnorePlacement(true);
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
      _drawnZoom = zoom;
      _applied = signature;
      _appliedBoost = boost;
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

  /// Zoom dəyişəndə stikerlərin ölçüsünü yeniləyir.
  void _onCameraIdle() {
    final zoom = _map?.cameraPosition?.zoom;
    final drawn = _drawnZoom;
    if (zoom != null && drawn != null &&
        ((zoom - drawn).abs() >= 0.5 ||
            (drawn < _labelsMinZoom) != (zoom < _labelsMinZoom))) {
      _applied = '';
      _sync();
    }
    widget.onCameraIdle?.call();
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
            _sync();
          },
          onStyleLoadedCallback: () {
            _styleReady = true;
            _applied = '';
            // Yeni üslubda şəkillər yenidən yüklənməlidir.
            _pinsAdded.clear();
            _overlapSet = false;
            // Xəritənin öz obyekt ikonlarını 0.5 dəfə kiçilt.
            _shrinkNativeIcons();
            _sync();
          },
          onCameraIdle: _onCameraIdle,
          onMapLongClick: (_, coordinates) => widget.onLongPress
              ?.call(ll.LatLng(coordinates.latitude, coordinates.longitude)),
          onMapClick: (_, coordinates) => widget.onMapTap
              ?.call(ll.LatLng(coordinates.latitude, coordinates.longitude)),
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
