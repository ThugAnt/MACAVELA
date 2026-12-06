import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/api_client.dart';
import '../../data/admin_store_store.dart';
import '../../data/repository.dart';
import '../../models/business.dart';
import 'add_store_screen.dart';
import 'business_sheet.dart';
import 'routing_service.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _LocationException implements Exception {
  const _LocationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _MapScreenState extends State<MapScreen> {
  static const LatLng _baku = LatLng(40.4093, 49.8671);

  final MapController _map = MapController();

  List<Business> _businesses = const <Business>[];
  bool _loading = true;
  String? _error;

  LatLng? _me;
  bool _locating = false;

  LatLng? _destination;
  String? _destinationLabel;
  bool _walking = false;
  bool _routeLoading = false;
  String? _routeError;
  RoutePlan? _route;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await Repository.businesses();
      if (!mounted) return;
      setState(() {
        _businesses = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _businesses = AdminStores.added.value;
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  /// Cihazın mövcud yerini tapır və xəritəni ora aparır.
  Future<void> _locate({bool centerMap = true}) async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final serviceOn = await Geolocator.isLocationServiceEnabled();
      if (!serviceOn) {
        throw const _LocationException('Cihazda məkan xidməti söndürülüb.');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        throw const _LocationException(
            'Məkan icazəsi bloklanıb. Tətbiq tənzimləmələrindən icazə verin.');
      }
      if (permission == LocationPermission.denied) {
        throw const _LocationException('Məkan icazəsi verilmədi.');
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;

      final here = LatLng(position.latitude, position.longitude);
      setState(() {
        _me = here;
        _locating = false;
      });
      if (centerMap) _map.move(here, 15);

      final destination = _destination;
      if (destination != null) {
        await _buildRoute(destination, _destinationLabel);
      }
    } on _LocationException catch (e) {
      if (!mounted) return;
      setState(() => _locating = false);
      _snack(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _locating = false);
      _snack('Mövcud məkanı almaq alınmadı. Yenidən cəhd edin.');
    }
  }

  /// Seçilmiş məkan üçün piyada və ya maşın yol xəttini çəkir.
  Future<void> _buildRoute(LatLng to, String? label, {bool? walking}) async {
    final mode = walking ?? _walking;
    setState(() {
      _destination = to;
      _destinationLabel = label;
      _walking = mode;
      _routeError = null;
    });

    if (_me == null) {
      await _locate(centerMap: false);
      if (!mounted) return;
      if (_me == null) {
        setState(() {
          _route = null;
          _routeError =
              'Yol xəttini çəkmək üçün əvvəlcə "yerimi tap" ilə məkanınızı təyin edin.';
        });
        return;
      }
    }

    final start = _me!;
    setState(() {
      _routeLoading = true;
      _routeError = null;
    });

    try {
      final plan = await RoutingService.plan(from: start, to: to, walking: mode);
      if (!mounted) return;
      setState(() {
        _route = plan;
        _routeLoading = false;
      });
      _map.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(<LatLng>[start, to]),
          padding: const EdgeInsets.fromLTRB(40, 130, 40, 220),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _route = null;
        _routeLoading = false;
        _routeError = e.toString();
      });
    }
  }

  void _clearRoute() {
    setState(() {
      _destination = null;
      _destinationLabel = null;
      _route = null;
      _routeError = null;
      _routeLoading = false;
    });
  }

  void _onMapTap(TapPosition tapPosition, LatLng point) {
    _buildRoute(point, 'Seçilmiş məkan');
  }

  void _openBusiness(Business business) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        minChildSize: 0.32,
        maxChildSize: 0.92,
        builder: (context, scrollController) => BusinessSheet(
          business: business,
          scrollController: scrollController,
          onRoute: (walking) {
            Navigator.of(sheetContext).pop();
            _buildRoute(
              LatLng(business.latitude, business.longitude),
              business.name,
              walking: walking,
            );
          },
        ),
      ),
    );
  }

  Future<void> _addStore() async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AddStoreScreen(initialCenter: _map.camera.center),
      ),
    );
    if (added == true) {
      await _load();
      _snack('Mağaza əlavə edildi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFFE8EDF2),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _baku,
              initialZoom: 12,
              minZoom: 3,
              maxZoom: 19,
              onTap: _onMapTap,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'az.macavela.macavela',
                maxZoom: 19,
              ),
              if (_route != null)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _route!.points,
                      strokeWidth: 6,
                      color: scheme.primary,
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  for (final business in _businesses)
                    Marker(
                      point: LatLng(business.latitude, business.longitude),
                      width: 44,
                      height: 44,
                      child: GestureDetector(
                        onTap: () => _openBusiness(business),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.storefront,
                            color: scheme.primary,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  if (_destination != null)
                    Marker(
                      point: _destination!,
                      width: 44,
                      height: 44,
                      child: Icon(
                        Icons.flag,
                        color: scheme.error,
                        size: 36,
                      ),
                    ),
                  if (_me != null)
                    Marker(
                      point: _me!,
                      width: 28,
                      height: 28,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const RichAttributionWidget(
                attributions: [
                  TextSourceAttribution('© OpenStreetMap contributors'),
                ],
              ),
            ],
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _statusBanner(scheme),
                  const Spacer(),
                  Align(alignment: Alignment.centerRight, child: _controls(scheme)),
                  if (_destination != null) ...[
                    const SizedBox(height: 12),
                    _routeCard(scheme),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _controls(ColorScheme scheme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (ApiClient.instance.isAdmin)
          FloatingActionButton.small(
            heroTag: 'add-store',
            tooltip: 'Mağaza əlavə et (admin)',
            onPressed: _addStore,
            child: const Icon(Icons.add_business_outlined),
          ),
        const SizedBox(height: 8),
        FloatingActionButton(
          heroTag: 'my-location',
          tooltip: 'Yerimi tap',
          onPressed: _locating ? null : () => _locate(),
          child: _locating
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.my_location),
        ),
      ],
    );
  }

  Widget _routeCard(ColorScheme scheme) {
    final plan = _route;
    final String subtitle;
    if (_routeLoading) {
      subtitle = 'Yol xətti hesablanır…';
    } else if (_routeError != null) {
      subtitle = _routeError!;
    } else if (plan != null) {
      subtitle = '${_walking ? 'Piyada' : 'Maşınla'} • ${plan.distanceText} • '
          '${plan.durationText}';
    } else {
      subtitle = 'Rejim seçin: piyada və ya maşınla.';
    }

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.route, color: scheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _destinationLabel ?? 'Seçilmiş məkan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color:
                                  _routeError != null ? scheme.error : null,
                            ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Yolu bağla',
                  onPressed: _clearRoute,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment<bool>(
                  value: true,
                  icon: Icon(Icons.directions_walk),
                  label: Text('Piyada'),
                ),
                ButtonSegment<bool>(
                  value: false,
                  icon: Icon(Icons.directions_car),
                  label: Text('Maşınla'),
                ),
              ],
              selected: <bool>{_walking},
              onSelectionChanged: (selection) {
                final destination = _destination;
                if (destination == null) return;
                _buildRoute(destination, _destinationLabel,
                    walking: selection.first);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusBanner(ColorScheme scheme) {
    if (_loading) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              const SizedBox(
                height: 16,
                width: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Mağazalar yüklənir…',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_error != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(Icons.cloud_off, color: scheme.error),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Mağazalar yüklənmədi: $_error',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              IconButton(
                tooltip: 'Yenidən yoxla',
                onPressed: _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(Icons.map_outlined, color: scheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _businesses.isEmpty
                    ? 'Xəritə onlayn. Hələ mağaza yoxdur.'
                    : '${_businesses.length} mağaza xəritədə göstərilir.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            IconButton(
              tooltip: 'Yenilə',
              onPressed: _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      ),
    );
  }
}
