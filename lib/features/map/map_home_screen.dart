import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';
import 'place_search.dart';
import 'purchase_sheet.dart';
import 'routing_service.dart';

const _baku = LatLng(40.3777, 49.8920);

class MapHomeScreen extends StatefulWidget {
  const MapHomeScreen({super.key, required this.readOnly, required this.me});

  final bool readOnly;
  final GuideInfo me;

  @override
  State<MapHomeScreen> createState() => _MapHomeScreenState();
}

class _MapHomeScreenState extends State<MapHomeScreen> {
  final MapController _map = MapController();
  final TextEditingController _search = TextEditingController();

  late Future<List<Biz>> _future = Api.businesses();
  List<Biz> _all = const [];
  String _category = 'all';
  Biz? _selected;
  LatLng? _myPosition;

  List<PlaceResult> _places = const [];
  bool _placesBusy = false;
  PlaceResult? _selectedPlace;

  RoutePlan? _route;
  bool _routeBusy = false;
  bool _walking = true;
  String? _routeError;
  Timer? _searchTimer;

  @override
  void dispose() {
    _searchTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _reload() => setState(() => _future = Api.businesses());

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _locate() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _snack('Məkan icazəsi verilmədi.');
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      final point = LatLng(pos.latitude, pos.longitude);
      if (!mounted) return;
      setState(() => _myPosition = point);
      _map.move(point, 15);
    } catch (_) {
      _snack('Məkan tapılmadı.');
    }
  }

  Future<void> _searchPlaces(String text) async {
    final query = text.trim();
    if (query.length < 2) {
      if (_places.isNotEmpty || _placesBusy) {
        setState(() {
          _places = const [];
          _placesBusy = false;
        });
      }
      return;
    }
    setState(() => _placesBusy = true);
    try {
      final list = await PlaceSearch.suggest(query);
      if (!mounted) return;
      setState(() {
        _places = list;
        _placesBusy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _places = const [];
        _placesBusy = false;
      });
    }
  }

  void _goToPlace(PlaceResult place) {
    final point = LatLng(place.latitude, place.longitude);
    setState(() {
      _selectedPlace = place;
      _selected = null;
      _places = const [];
      _route = null;
      _routeError = null;
    });
    FocusScope.of(context).unfocus();
    _map.move(point, 16);
  }

  Future<void> _buildRoute(Biz biz, {bool? walking}) async {
    final walk = walking ?? _walking;
    setState(() {
      _routeBusy = true;
      _routeError = null;
      _walking = walk;
    });
    try {
      var from = _myPosition;
      if (from == null) {
        await _locate();
        from = _myPosition;
      }
      if (from == null) {
        if (!mounted) return;
        setState(() {
          _routeBusy = false;
          _routeError = 'Məkan tapılmadı. Yerimi tap düyməsini basın.';
        });
        return;
      }
      final plan = await RoutingService.plan(
        from: from,
        to: LatLng(biz.latitude, biz.longitude),
        walking: walk,
      );
      if (!mounted) return;
      setState(() {
        _route = plan;
        _routeBusy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _routeBusy = false;
        _routeError = e is RoutingException ? e.message : 'Yol xətti alınmadı.';
      });
    }
  }

  List<Biz> get _visible {
    final q = _search.text.trim().toLowerCase();
    return _all.where((b) {
      if (_category != 'all' && b.category != _category) return false;
      if (q.isEmpty) return true;
      return b.name.toLowerCase().contains(q) ||
          b.address.toLowerCase().contains(q);
    }).toList();
  }

  static Color _color(String category) {
    switch (category) {
      case 'restaurant':
        return const Color(0xFFE8590C);
      case 'shop':
        return const Color(0xFF1C7ED6);
      case 'souvenir':
        return const Color(0xFF7048E8);
      case 'transport':
        return const Color(0xFF2F9E44);
      default:
        return const Color(0xFF495057);
    }
  }

  static IconData _icon(String category) {
    switch (category) {
      case 'restaurant':
        return Icons.restaurant;
      case 'shop':
        return Icons.storefront;
      case 'souvenir':
        return Icons.redeem;
      case 'transport':
        return Icons.directions_car;
      default:
        return Icons.place;
    }
  }

  Future<void> _openDetails(Biz biz) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _BizSheet(
        biz: biz,
        readOnly: widget.readOnly,
        onRoute: () {
          Navigator.of(context).pop();
          _buildRoute(biz);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Biz>>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasData) _all = snap.data!;
        final items = _visible;
        final bottomSpace = _route != null ? 110.0 : 220.0;

        return Stack(
          children: [
            FlutterMap(
              mapController: _map,
              options: const MapOptions(initialCenter: _baku, initialZoom: 13),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'az.macavela.app',
                ),
                MarkerLayer(
                  markers: [
                    if (_myPosition != null)
                      Marker(
                        point: _myPosition!,
                        width: 26,
                        height: 26,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.blue,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                        ),
                      ),
                    if (_selectedPlace != null)
                      Marker(
                        point: LatLng(
                          _selectedPlace!.latitude,
                          _selectedPlace!.longitude,
                        ),
                        width: 40,
                        height: 40,
                        child:
                            const Icon(Icons.flag, color: Colors.red, size: 36),
                      ),
                    for (final b in items)
                      Marker(
                        point: LatLng(b.latitude, b.longitude),
                        width: 42,
                        height: 42,
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _selected = b;
                            _selectedPlace = null;
                          }),
                          child: Container(
                            decoration: BoxDecoration(
                              color: _color(b.category),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: const [
                                BoxShadow(color: Colors.black26, blurRadius: 4)
                              ],
                            ),
                            child: Icon(_icon(b.category),
                                color: Colors.white, size: 20),
                          ),
                        ),
                      ),
                  ],
                ),
                if (_route != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _route!.points,
                        strokeWidth: 5,
                        color: _walking
                            ? const Color(0xFF2F9E44)
                            : const Color(0xFF1C7ED6),
                      ),
                    ],
                  ),
                const SimpleAttributionWidget(
                  source: Text('OpenStreetMap contributors'),
                ),
              ],
            ),
            _searchPanel(context),
            if (snap.connectionState == ConnectionState.waiting)
              const Center(child: CircularProgressIndicator()),
            if (snap.hasError)
              Center(
                child: Card(
                  margin: const EdgeInsets.all(24),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(Api.errorText(snap.error!),
                            textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                            onPressed: _reload,
                            child: const Text('Yenidən')),
                      ],
                    ),
                  ),
                ),
              ),
            if (snap.hasData && items.isEmpty)
              Align(
                alignment: const Alignment(0, 0.55),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_all.isEmpty
                        ? 'Hələ aktiv obyekt yoxdur.'
                        : 'Axtarışa uyğun obyekt tapılmadı.'),
                  ),
                ),
              ),
            Positioned(
              right: 14,
              bottom: _selected == null && _route == null ? 22 : bottomSpace,
              child: FloatingActionButton.small(
                heroTag: 'locate',
                onPressed: _locate,
                child: const Icon(Icons.my_location),
              ),
            ),
            if (_routeBusy)
              const Positioned.fill(
                child: IgnorePointer(
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
            if (_routeError != null && _route == null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 90,
                child: Card(
                  color: const Color(0xFFFFF3BF),
                  child: ListTile(
                    leading: const Icon(Icons.warning_amber,
                        color: Color(0xFF664D03)),
                    title: Text(_routeError!,
                        style: const TextStyle(color: Color(0xFF664D03))),
                    trailing: IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _routeError = null),
                    ),
                  ),
                ),
              ),
            if (_route != null) _routeBar(context),
            if (_selectedPlace != null && _selected == null && _route == null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: SafeArea(
                  top: false,
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.flag, color: Colors.red),
                      title: Text(_selectedPlace!.name),
                      subtitle: Text(_selectedPlace!.detail),
                      trailing: IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _selectedPlace = null),
                      ),
                    ),
                  ),
                ),
              ),
            if (_selected != null && _route == null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: SafeArea(
                  top: false,
                  child: _SelectedCard(
                    biz: _selected!,
                    onClose: () => setState(() => _selected = null),
                    onDetails: () => _openDetails(_selected!),
                    onRoute: () => _buildRoute(_selected!),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _searchPanel(BuildContext context) {
    return Positioned(
      top: 8,
      left: 12,
      right: 12,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Material(
              elevation: 3,
              borderRadius: BorderRadius.circular(14),
              child: TextField(
                controller: _search,
                onChanged: (value) {
                  setState(() {});
                  _searchTimer?.cancel();
                  _searchTimer = Timer(
                    const Duration(milliseconds: 450),
                    () => _searchPlaces(value),
                  );
                },
                decoration: InputDecoration(
                  hintText: 'Obyekt və ya məkan axtar',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _search.clear();
                            setState(() {
                              _places = const [];
                            });
                          },
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Theme.of(context).cardColor,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final cat in const [
                    ['all', 'Hamısı'],
                    ['restaurant', 'Restoran'],
                    ['shop', 'Mağaza'],
                    ['souvenir', 'Suvenir'],
                    ['transport', 'Nəqliyyat'],
                    ['other', 'Digər'],
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(cat[1]),
                        selected: _category == cat[0],
                        onSelected: (_) => setState(() => _category = cat[0]),
                      ),
                    ),
                ],
              ),
            ),
            if (widget.readOnly)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3BF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Hesabınız təsdiq gözləyir. Xəritəyə baxa bilərsiniz, '
                  'lakin alış qeydə ala bilməzsiniz.',
                  style: TextStyle(color: Color(0xFF664D03)),
                ),
              ),
            if (_placesBusy) const LinearProgressIndicator(),
            for (final place in _places.take(4))
              Material(
                elevation: 2,
                borderRadius: BorderRadius.circular(12),
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.place_outlined),
                  title: Text(place.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(place.detail,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => _goToPlace(place),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _routeBar(BuildContext context) {
    return Positioned(
      left: 12,
      right: 12,
      bottom: 12,
      child: SafeArea(
        top: false,
        child: Card(
          elevation: 6,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            child: Row(
              children: [
                Icon(_walking ? Icons.directions_walk : Icons.directions_car),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${_route!.distanceText} · ${_route!.durationText}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        _walking ? 'Piyada marşrut' : 'Avtomobil marşrutu',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    final target = _selected ?? _all.first;
                    _buildRoute(target, walking: !_walking);
                  },
                  child: Text(_walking ? 'Maşın' : 'Piyada'),
                ),
                IconButton(
                  tooltip: 'Marşrutu bağla',
                  onPressed: () => setState(() => _route = null),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectedCard extends StatelessWidget {
  const _SelectedCard({
    required this.biz,
    required this.onClose,
    required this.onDetails,
    required this.onRoute,
  });

  final Biz biz;
  final VoidCallback onClose;
  final VoidCallback onDetails;
  final VoidCallback onRoute;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(biz.name,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  onPressed: onClose,
                  icon: const Icon(Icons.close),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            Text('${biz.categoryLabel} · ${biz.address}',
                style: TextStyle(color: Theme.of(context).hintColor)),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.percent, size: 16),
                const SizedBox(width: 6),
                Text(biz.commissionLabel),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: onRoute,
                  icon: const Icon(Icons.directions, size: 18),
                  label: const Text('Yol göstər'),
                ),
                const SizedBox(width: 6),
                FilledButton.tonal(
                  onPressed: onDetails,
                  child: const Text('Ətraflı'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BizSheet extends StatelessWidget {
  const _BizSheet({
    required this.biz,
    required this.readOnly,
    required this.onRoute,
  });

  final Biz biz;
  final bool readOnly;
  final VoidCallback onRoute;

  Future<void> _recordPurchase(BuildContext context) async {
    final ok = await showPurchaseSheet(context, biz, readOnly: readOnly);
    if (ok != true || !context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Alış sorğusu göndərildi. Təsdiq gözləyir.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (biz.photoUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  biz.photoUrl,
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            if (biz.photoUrl.isNotEmpty) const SizedBox(height: 14),
            Text(biz.name,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(biz.categoryLabel,
                style: TextStyle(color: Theme.of(context).hintColor)),
            const SizedBox(height: 16),
            if (biz.address.isNotEmpty)
              _InfoRow(icon: Icons.place_outlined, text: biz.address),
            if (biz.workingHours.isNotEmpty)
              _InfoRow(icon: Icons.schedule_outlined, text: biz.workingHours),
            if (biz.phone.isNotEmpty)
              _InfoRow(icon: Icons.phone_outlined, text: biz.phone),
            _InfoRow(icon: Icons.percent, text: biz.commissionLabel),
            if (biz.description.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(biz.description),
            ],
            if (biz.products.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text('Məşhur məhsullar',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (final p in biz.products)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      if (p.imageUrl.isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            p.imageUrl,
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.shopping_bag_outlined),
                          ),
                        )
                      else
                        const Icon(Icons.shopping_bag_outlined),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            if (p.salesCount > 0)
                              Text('${p.salesCount} satış',
                                  style:
                                      Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                      Text(p.priceText,
                          style:
                              const TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onRoute,
                    icon: const Icon(Icons.directions),
                    label: const Text('Yol göstər'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: readOnly ? null : () => _recordPurchase(context),
                    icon: const Icon(Icons.add_shopping_cart),
                    label: Text(readOnly ? 'Təsdiq gözləyir' : 'Alış'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
