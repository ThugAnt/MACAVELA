import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../data/repository.dart';
import '../../models/business.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const LatLng _baku = LatLng(40.4093, 49.8671);

  List<Business> _businesses = const [];
  bool _loading = true;
  String? _error;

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
        _businesses = const [];
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _showCard(Business b) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(b.name, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            if (b.category.isNotEmpty) Text(b.category),
            const SizedBox(height: 12),
            if (b.address.isNotEmpty)
              Row(children: [
                const Icon(Icons.place_outlined, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(b.address)),
              ]),
            const SizedBox(height: 8),
            if (b.commissionLabel.isNotEmpty)
              Row(children: [
                const Icon(Icons.percent, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text('Komissiya: ${b.commissionLabel}')),
              ]),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.black12,
      body: Stack(
        children: [
          FlutterMap(
            options: const MapOptions(
              initialCenter: _baku,
              initialZoom: 12,
              minZoom: 3,
              maxZoom: 19,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'az.macavela.macavela',
                maxZoom: 19,
              ),
              MarkerLayer(
                markers: [
                  for (final b in _businesses)
                    Marker(
                      point: LatLng(b.latitude, b.longitude),
                      width: 44,
                      height: 44,
                      child: GestureDetector(
                        onTap: () => _showCard(b),
                        child: Icon(Icons.location_on,
                            color: scheme.primary, size: 40),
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
                ],
              ),
            ),
          ),
        ],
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
                  'Tərəfdaşlar yüklənir…',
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
                  'Tərəfdaşlar yüklənmədi: $_error',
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.map_outlined, color: scheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _businesses.isEmpty
                    ? 'Xəritə onlayn. Hələ tərəfdaş nişanı yoxdur.'
                    : '${_businesses.length} tərəfdaş xəritədə göstərilir.',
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
