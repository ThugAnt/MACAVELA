import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Xəritədə mağaza üçün "stiker" görüntüsü.
///
/// Hər tip üçün bir ikon və rəng var. İkon Material ikonlarından çəkilir,
/// ona görə internet lazım deyil.
class MapPinStyle {
  const MapPinStyle({
    required this.key,
    required this.label,
    required this.icon,
    required this.color,
  });

  /// Serverdə `category` sütununda saxlanılan dəyər.
  final String key;
  final String label;
  final IconData icon;
  final Color color;
}

/// Admin mağaza əlavə edəndə seçə biləcəyi xəritə görüntüləri.
const List<MapPinStyle> kMapPinStyles = <MapPinStyle>[
  MapPinStyle(
    key: 'restaurant',
    label: 'Restoran',
    icon: Icons.restaurant,
    color: Color(0xFFE8590C),
  ),
  MapPinStyle(
    key: 'pub',
    label: 'Pub / bar',
    icon: Icons.sports_bar,
    color: Color(0xFFB8860B),
  ),
  MapPinStyle(
    key: 'cafe',
    label: 'Kafe',
    icon: Icons.local_cafe,
    color: Color(0xFF8D5524),
  ),
  MapPinStyle(
    key: 'shop',
    label: 'Mağaza',
    icon: Icons.storefront,
    color: Color(0xFF1C7ED6),
  ),
  MapPinStyle(
    key: 'souvenir',
    label: 'Suvenir',
    icon: Icons.card_giftcard,
    color: Color(0xFF9C36B5),
  ),
  MapPinStyle(
    key: 'transport',
    label: 'Nəqliyyat',
    icon: Icons.directions_car,
    color: Color(0xFF2F9E44),
  ),
  MapPinStyle(
    key: 'other',
    label: 'Digər',
    icon: Icons.place,
    color: Color(0xFF495057),
  ),
];

/// Kataloqda göstərmək üçün tipi tapır (naməlum olsa "Digər").
MapPinStyle mapPinStyleFor(String key) {
  final normalized = key.trim().toLowerCase();
  for (final style in kMapPinStyles) {
    if (style.key == normalized) return style;
  }
  // Köhnə mağazalarda kategoriya adı Azərbaycan dilində saxlanılıb.
  bool has(List<String> words) => words.any(normalized.contains);
  if (has(<String>['restoran', 'restaurant'])) return kMapPinStyles[0];
  if (has(<String>['pub', 'bar'])) return kMapPinStyles[1];
  if (has(<String>['kafe', 'cafe', 'coffee'])) return kMapPinStyles[2];
  if (has(<String>['suvenir', 'souvenir', 'gift'])) return kMapPinStyles[4];
  if (has(<String>['nəqliyyat', 'neqliyyat', 'transport'])) {
    return kMapPinStyles[5];
  }
  if (has(<String>['mağaza', 'magaza', 'shop', 'store'])) return kMapPinStyles[3];
  return kMapPinStyles[6];
}

/// İkonun rəngli hissəsinin sərhədlərini ölçür.
///
/// Material ikonlarının bəziləri (məsələn restoran və mağaza) şrift
/// sahəsini tam doldurmur, ona görə eyni ölçüdə kiçik görünür.
/// Hər ikonu eyni hədəf ölçüyə gətirmək üçün onun real sərhədini ölçürük.
Future<Rect?> _inkBounds(IconData icon, TextStyle textStyle) async {
  const double probeSize = 200;
  const Offset paintAt = Offset(60, 60);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final painter = TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: textStyle,
    ),
  )..layout();
  painter.paint(canvas, paintAt);

  final image = await recorder
      .endRecording()
      .toImage(probeSize.toInt(), probeSize.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  if (data == null) return null;

  final pixels = data.buffer.asUint8List();
  var left = probeSize.toInt();
  var top = probeSize.toInt();
  var right = 0;
  var bottom = 0;
  for (var y = 0; y < probeSize.toInt(); y++) {
    for (var x = 0; x < probeSize.toInt(); x++) {
      final alpha = pixels[(y * probeSize.toInt() + x) * 4 + 3];
      if (alpha < 24) continue;
      if (x < left) left = x;
      if (y < top) top = y;
      if (x > right) right = x;
      if (y > bottom) bottom = y;
    }
  }
  if (right <= left || bottom <= top) return null;
  return Rect.fromLTRB(
    left.toDouble(),
    top.toDouble(),
    right.toDouble(),
    bottom.toDouble(),
  );
}

/// Stikeri PNG şəklində çəkir. Nəticə bir dəfə yadda saxlanılır.
Future<Uint8List> renderMapPin(MapPinStyle style) async {
  const double size = 120;
  // İkonun sahəsi bu ölçüyə bərabər olur. Uzununa görə ölçəndə enli və
  // alçaq ikonlar (restoran, mağaza) kiçik görünürdü; sahəyə görə
  // ölçəndə hamısı eyni ağırlıqda görünür.
  const double iconTarget = 50;
  // Stiker dairənin içində qalsın deyə ən uzun tərəf bu həddən keçmir.
  const double iconMaxSide = 66;
  const double probeFontSize = 100;
  const Offset paintAt = Offset(60, 60);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const center = Offset(size / 2, size / 2);

  // Ağ dairə, rəngli haşiyə — Google xəritəsindəki kimi.
  canvas.drawCircle(
    center.translate(0, 3),
    44,
    Paint()
      ..color = const Color(0x33000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
  );
  canvas.drawCircle(center, 44, Paint()..color = Colors.white);
  canvas.drawCircle(
    center,
    44,
    Paint()
      ..color = style.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5,
  );

  final textStyle = TextStyle(
    fontFamily: style.icon.fontFamily ?? 'MaterialIcons',
    package: style.icon.fontPackage,
    fontSize: probeFontSize,
    color: style.color,
  );
  final painter = TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(
      text: String.fromCharCode(style.icon.codePoint),
      style: textStyle,
    ),
  )..layout();

  // İkonun real sərhədini ölçüb dairəyə bərabər ölçüdə yerləşdiririk.
  final bounds = await _inkBounds(style.icon, textStyle);
  if (bounds == null) {
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  } else {
    final area = bounds.width * bounds.height;
    final longest = bounds.width > bounds.height ? bounds.width : bounds.height;
    final areaScale = area <= 0 ? 0.0 : iconTarget / math.sqrt(area);
    final sideScale = iconMaxSide / longest;
    final scale =
        areaScale <= 0 ? sideScale : math.min(areaScale, sideScale);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    canvas.translate(-bounds.center.dx, -bounds.center.dy);
    painter.paint(canvas, paintAt);
    canvas.restore();
  }

  final image = await recorder
      .endRecording()
      .toImage(size.toInt(), size.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
