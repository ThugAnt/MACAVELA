import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'prefs.dart';

/// Xəritədəki mağaza stikerlərinin ölçüsü.
///
/// 0% = xəritənin öz ikonları ilə eyni ölçü (susmaya görə),
/// -100% = ən kiçik, +100% = ikiqat böyük. Seçim telefonda saxlanılır.
class MapPinSize {
  MapPinSize._() {
    final saved = int.tryParse(Prefs.getString(_key) ?? '');
    if (saved != null) _percent = saved.clamp(-100, 100);
    scale.value = _scaleFor(_percent);
    scale.addListener(_persist);
  }

  static final MapPinSize instance = MapPinSize._();

  static const String _key = 'settings_pin_percent';

  /// Xəritənin öz ikonlarının ölçüsünə uyğun əsas əmsal.
  static const double base = 2.0;

  /// Stikerin xəritənin öz ikonundan neçə dəfə böyük olduğu.
  final ValueNotifier<double> scale = ValueNotifier<double>(base);

  int _percent = 0;

  /// Xəritənin öz ikonlarına nisbətən faiz (-100–100).
  int get percent => _percent;

  set percent(int value) {
    _percent = value.clamp(-100, 100);
    scale.value = _scaleFor(_percent);
  }

  /// Faizi ölçü əmsalına çevirir. -100% sıfır ölçü olmasın deyə
  /// ən kiçik dəyər 10% saxlanılır.
  static double _scaleFor(int percent) =>
      base * math.max(0.1, 1 + percent / 100);

  void _persist() {
    Prefs.setString(_key, _percent.toString());
  }
}
