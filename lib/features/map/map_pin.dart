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

/// Stikeri PNG şəklində çəkir. Nəticə bir dəfə yadda saxlanılır.
Future<Uint8List> renderMapPin(MapPinStyle style) async {
  const double size = 120;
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

  final painter = TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(
      text: String.fromCharCode(style.icon.codePoint),
      style: TextStyle(
        fontFamily: style.icon.fontFamily ?? 'MaterialIcons',
        package: style.icon.fontPackage,
        fontSize: 52,
        color: style.color,
      ),
    ),
  )..layout();
  painter.paint(
    canvas,
    center - Offset(painter.width / 2, painter.height / 2),
  );

  final image = await recorder
      .endRecording()
      .toImage(size.toInt(), size.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
