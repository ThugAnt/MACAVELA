import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import 'map_pin.dart';

/// Xəritənin görünüşü: rəngli binalar, yaşıl parklar və küçə adları.
const String kAppMapStyle = 'https://tiles.openfreemap.org/styles/bright';

/// Stiker xəritənin öz ikonlarından 1.25 dəfə (25%) böyükdür.
const double _pinBoost = 1.25;

/// Stiker ölçüsü xəritənin öz mağaza ikonları ilə eyni başlayır və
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
