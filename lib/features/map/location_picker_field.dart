import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'app_map.dart';

/// Xəritədə yeri seçmək üçün sahə. Mərkəzdəki pin seçilmiş nöqtədir.
/// Xəritə toxunuşu səhifənin sürüşməsini saxlayır: [onLockChanged] bunu bildirir.
class LocationPickerField extends StatefulWidget {
  const LocationPickerField({
    super.key,
    required this.initialCenter,
    required this.onChanged,
    this.height = 220,
    this.onLockChanged,
  });

  final LatLng initialCenter;
  final ValueChanged<LatLng> onChanged;
  final double height;

  /// `true` — barmaq xəritədədir, səhifə sürüşməsin.
  final ValueChanged<bool>? onLockChanged;

  @override
  State<LocationPickerField> createState() => _LocationPickerFieldState();
}

class _LocationPickerFieldState extends State<LocationPickerField> {
  final AppMapController _controller = AppMapController();
  bool _locked = false;

  void _setLocked(bool value) {
    if (_locked == value) return;
    setState(() => _locked = value);
    widget.onLockChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Listener(
        onPointerDown: (_) => _setLocked(true),
        onPointerUp: (_) => _setLocked(false),
        onPointerCancel: (_) => _setLocked(false),
        child: SizedBox(
          height: widget.height,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AppMap(
                controller: _controller,
                center: widget.initialCenter,
                zoom: 15,
                minZoom: 3,
                maxZoom: 19,
                onCameraIdle: () {
                  final center = _controller.center;
                  if (center != null) widget.onChanged(center);
                },
              ),
              IgnorePointer(
                child: Icon(
                  Icons.location_pin,
                  size: 44,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Seçilmiş nöqtənin koordinatlarını göstərən kiçik mətn.
class PickedPointText extends StatelessWidget {
  const PickedPointText({super.key, required this.point});

  final LatLng point;

  @override
  Widget build(BuildContext context) {
    return Text(
      'Seçilmiş yer: ${point.latitude.toStringAsFixed(5)}, '
      '${point.longitude.toStringAsFixed(5)}',
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}
