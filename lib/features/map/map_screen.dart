import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/api_client.dart';
import '../../core/app_settings.dart';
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

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String _search = '';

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
    _searchFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Ad, kateqoriya və ya ünvana görə xəritədəki məkanlar.
  List<Business> get _searchResults {
    final query = _search.trim().toLowerCase();
    if (query.isEmpty) return const <Business>[];
    return _businesses
        .where(
          (b) =>
              b.name.toLowerCase().contains(query) ||
              b.category.toLowerCase().contains(query) ||
              b.address.toLowerCase().contains(query),
        )
        .take(6)
        .toList();
  }

  void _selectPlace(Business business) {
    _searchController.text = business.name;
    _searchFocus.unfocus();
    setState(() => _search = business.name);
    _map.move(LatLng(business.latitude, business.longitude), 16);
    _openBusiness(business);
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
        throw _LocationException(context.tr('map.locationServiceOff'));
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        throw _LocationException(context.tr('map.locationBlocked'));
      }
      if (permission == LocationPermission.denied) {
        throw _LocationException(context.tr('map.locationDenied'));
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
      _snack(context.tr('map.locationFailed'));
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
          _routeError = context.tr('map.needLocation');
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

  void _onMapLongPress(TapPosition tapPosition, LatLng point) {
    _buildRoute(point, context.tr('map.selectedPlace'));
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
      _snack(context.tr('map.storeAdded'));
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
              onLongPress: _onMapLongPress,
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
                  _searchBar(scheme),
                  const SizedBox(height: 8),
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

  Widget _searchBar(ColorScheme scheme) {
    final results = _searchResults;
    final showSuggestions =
        _searchFocus.hasFocus && _search.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _searchController,
          focusNode: _searchFocus,
          textInputAction: TextInputAction.search,
          onChanged: (value) => setState(() => _search = value),
          onSubmitted: (_) {
            final matches = _searchResults;
            if (matches.isNotEmpty) _selectPlace(matches.first);
          },
          decoration: InputDecoration(
            hintText: context.tr('map.searchHint'),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.trim().isEmpty
                ? null
                : IconButton(
                    tooltip: context.tr('map.searchClear'),
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _search = '');
                    },
                  ),
            filled: true,
            fillColor: Theme.of(context).colorScheme.surface,
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        if (showSuggestions)
          Card(
            margin: const EdgeInsets.only(top: 6),
            child: results.isEmpty
                ? ListTile(
                    dense: true,
                    leading: const Icon(Icons.search_off),
                    title: Text(context.tr('map.searchEmpty')),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final business in results)
                        ListTile(
                          dense: true,
                          leading: Icon(
                            Icons.storefront,
                            color: scheme.primary,
                          ),
                          title: Text(
                            business.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            [business.category, business.address]
                                .where((e) => e.isNotEmpty)
                                .join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => _selectPlace(business),
                        ),
                    ],
                  ),
          ),
      ],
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
            tooltip: context.tr('map.addStore'),
            onPressed: _addStore,
            child: const Icon(Icons.add_business_outlined),
          ),
        const SizedBox(height: 8),
        FloatingActionButton(
          heroTag: 'my-location',
          tooltip: context.tr('map.myLocation'),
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
      subtitle = context.tr('map.routeCalculating');
    } else if (_routeError != null) {
      subtitle = _routeError!;
    } else if (plan != null) {
      subtitle =
          '${context.tr(_walking ? 'map.walking' : 'map.driving')} • '
          '${plan.distanceText} • ${plan.durationText}';
    } else {
      subtitle = context.tr('map.chooseMode');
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
                        _destinationLabel ?? context.tr('map.selectedPlace'),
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
                  tooltip: context.tr('map.closeRoute'),
                  onPressed: _clearRoute,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment<bool>(
                  value: true,
                  icon: const Icon(Icons.directions_walk),
                  label: Text(context.tr('map.walking')),
                ),
                ButtonSegment<bool>(
                  value: false,
                  icon: const Icon(Icons.directions_car),
                  label: Text(context.tr('map.driving')),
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
                  context.tr('map.loadingStores'),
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
                  context.tr('map.loadFailed', {'error': _error ?? ''}),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              IconButton(
                tooltip: context.tr('map.refresh'),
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
                '${_businesses.isEmpty ? context.tr('map.onlineEmpty') : context.tr('map.storeCount', {'count': '${_businesses.length}'})} '
                '${context.tr('map.longPressHint')}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            IconButton(
              tooltip: context.tr('map.refresh'),
              onPressed: _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      ),
    );
  }
}
