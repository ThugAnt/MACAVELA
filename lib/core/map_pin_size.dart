import 'package:flutter/foundation.dart';

import 'prefs.dart';

/// Xəritədəki mağaza stikerlərinin ölçüsü.
///
/// 1.0 = xəritənin öz ikonları ilə eyni, 1.25 = 25% böyük,
/// 1.75 = 75% böyük. Seçim telefonda saxlanılır.
class MapPinSize {
  MapPinSize._() {
    final saved = int.tryParse(Prefs.getString(_key) ?? '');
    if (saved != null) scale.value = 1 + saved.clamp(0, 75) / 100;
    scale.addListener(_persist);
  }

  static final MapPinSize instance = MapPinSize._();

  static const String _key = 'settings_pin_scale';

  final ValueNotifier<double> scale = ValueNotifier<double>(1.25);

  /// Xəritənin öz ikonlarından artıq faiz (0–75).
  int get percent => ((scale.value - 1) * 100).round().clamp(0, 75);

  set percent(int value) => scale.value = 1 + value.clamp(0, 75) / 100;

  void _persist() {
    Prefs.setString(_key, percent.toString());
  }
}
